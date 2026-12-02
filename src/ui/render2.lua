-- render2.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/ui/render2.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 战斗界面的第二渲染层。负责单位描边/换色/箔面着色器、年级调色、
--           DPS 统计窗与协同(side)窗的绘制/命中测试、各种战斗特效(地震/陨石/
--           吸血/时停等)的添加与绘制、字体缓存与资源释放。

if jit then
	jit.off(true, true)
end

local assets = require("src.data.assets")
local constants = require("src.data.constants")
local language = require("src.data.language")
local faction = require("src.data.faction")
local fontResolver = require("src.data.font_resolver")
local progressBar = require("src.ui.widgets").progress_bar
local shrinkImprint = require("src.game.unit_abilities").shrink_imprint

-- 导出表: 内部函数也通过它互相调用(原字节码里多处捕获该表), 末尾填充并返回
local M = {}

-- 前向声明: 定义在导出段、但被前面的内部函数调用的函数
local getUnitScalePoofBounds
local applyTimeStopWaveUniforms
local drawWindowMessageFitted

-- 羁绊阵营图标缓存(按阵营 id)
local synergyIconCache = {}

-- DPS 列表离屏画布及其 quad(跨帧复用)
local dpsListCanvas = nil
local dpsListQuad = nil

-- [?] DPS 行悬停描边图 getter(参数为描边半径), 确切实现待后续转写核对。
local function hoverOutlineImage(radiusPx)
	return nil
end

local function clamp(value, lo, hi)
	if value < lo then
		return lo
	end

	if hi < value then
		return hi
	end

	return value
end

local function smoothstep(value)
	value = clamp(value, 0, 1)

	return value * value * (3 - 2 * value)
end

-- 给 shader 发送 uniform(存在才发送), 返回是否发送成功
local function sendUniform(shader, name, value)
	if shader and shader.hasUniform(shader, name) then
		shader.send(shader, name, value)

		return true
	end

	return false
end

local dpsSlotMaskCache = {}
local portraitImageCache = {}
local fc = { sline = nil, slineKey = nil, name = nil, nameKey = nil }
local sc = {}
local effectListA = {}
local effectListB = {}
local slotWinEffects = {}

local function isBloodAssassinUnit(unit)
	return unit and ((unit.bloodScentDmgMul or 0) > 0 or tostring(unit.kind or ""):find("Blood Assassin", 1, true) or tostring(unit.skin or ""):find("Blood Assassin", 1, true))
end

-- 在候选里挑目标: 当前 HP 最低者优先, 其次 HP 比例最低, 其次距离最近
local function pickWeakestTarget(selfUnit, candidates)
	local best, bestHp, bestFrac, bestDist2 = nil

	for _, cand in ipairs(candidates or {}) do
		if cand and cand.alive and not cand.dying and not cand.isUndyingSoul then
			local hp = math.max(0, tonumber(cand.hp or 0) or 0)
			local frac = hp / math.max(1, tonumber(cand.maxhp or cand.hp or 1) or 1)
			local dx = (cand.x or 0) - (selfUnit.x or 0)
			local dy = (cand.y or 0) - (selfUnit.y or 0)
			local dist2 = dx * dx + dy * dy

			if not best or hp < bestHp or hp == bestHp and frac < (bestFrac or math.huge) or hp == bestHp and frac == bestFrac and dist2 < (bestDist2 or math.huge) then
				bestHp = hp
				bestFrac = frac
				bestDist2 = dist2
				best = cand
			end
		end
	end

	return best
end

local function currentLang(ui)
	return _G.currentGameLang or ui and ui.menuSettings and ui.menuSettings.language or "ko"
end

-- 从文件加载字体: ttf/otf 走带字号的 newFont, 其余走无参 newFont;
-- 中文环境下注册阴影字体/SLine 特效/拉丁兜底字体
local function loadFontFile(path, size, shadowKey, latinKey, slineKey)
	if type(path) ~= "string" or path == "" then
		return nil
	end

	local okInfo, info = pcall(love.filesystem.getInfo, path)

	if not okInfo or not info then
		return nil
	end

	local okFont, font = nil
	local lower = path:lower()

	if not lower:match("%.ttf$") and not lower:match("%.otf$") then
		okFont, font = pcall(love.graphics.newFont, path)
	else
		okFont, font = pcall(love.graphics.newFont, path, size or 10, "normal")
	end

	if okFont and font then
		font.setFilter(font, "nearest", "nearest")
		fontResolver.attachFallbacks(font, path)

		if fontResolver.isChinese() and _G.registerChineseShadowFont then
			_G.registerChineseShadowFont(font, shadowKey)
		end

		if _G.maybeRegisterSLineTtfTextEffect then
			_G.maybeRegisterSLineTtfTextEffect(font, latinKey, path, slineKey)
		end

		if fontResolver.isChinese() and _G.registerChineseLatinFallbackFont and latinKey then
			local okLatin, latinFont = nil
			local latinPath = _G.resolveChineseLatinFallbackPath and _G.resolveChineseLatinFallbackPath(latinKey) or latinKey

			if love.filesystem.getInfo(latinPath) then
				local latinLower = tostring(latinPath):lower()

				if not latinLower:match("%.ttf$") and not latinLower:match("%.otf$") then
					okLatin, latinFont = pcall(love.graphics.newFont, latinPath)
				else
					okLatin, latinFont = pcall(love.graphics.newFont, latinPath, size or 10, "normal")
				end
			end

			if okLatin and latinFont then
				latinFont.setFilter(latinFont, "nearest", "nearest")
				_G.registerChineseLatinFallbackFont(font, latinFont)
			end
		end

		return font
	end

	return nil
end

-- 解析字体路径: 返回 (解析后路径, 当前语言)
local function resolveFontPath(path, ui)
	local lang = currentLang(ui)
	local resolved = fontResolver.resolve(path, lang)

	if type(resolved) ~= "string" or resolved == "" then
		resolved = path
	end

	return resolved, lang
end

local function getSLineFont(ui)
	local resolved, lang = resolveFontPath("src/data/font/Galmuri9WSLine.fnt", ui)
	local key = tostring(lang) .. "|" .. tostring(resolved)

	if fc.slineKey == key then
		if fc.sline then
			return fc.sline
		end

		return ui and ui.font or love.graphics.getFont()
	end

	fc.sline = loadFontFile(resolved, 10, nil, "src/data/font/Galmuri9WSLine.fnt", lang) or false
	fc.slineKey = key

	if fc.sline then
		return fc.sline
	end

	return ui and ui.font or love.graphics.getFont()
end

local function getNameFont(ui)
	if fontResolver.isChinese() then
		local ok, imprint = pcall(require, "src.ui.imprint")

		if ok and imprint then
			local imprintNameFont = imprint.getNameFont and imprint.getNameFont()

			if imprintNameFont then
				return imprintNameFont
			end
		end
	end

	local resolved, lang = resolveFontPath("src/data/font/Galmuri9WS.fnt", ui)
	local key = tostring(lang) .. "|" .. tostring(resolved)

	if fc.nameKey == key then
		if fc.name then
			return fc.name
		end

		return ui and ui.font or love.graphics.getFont()
	end

	fc.name = loadFontFile(resolved, 10, nil, "src/data/font/Galmuri9WS.fnt", lang) or false
	fc.nameKey = key

	if fc.name then
		return fc.name
	end

	return ui and ui.font or love.graphics.getFont()
end

-- 特效文本用的字体/缩放/颜色: 优先 itemShop 布局, 其次两种信息浮层, 最后 ui.font
local function getEffectFontInfo(ui)
	local itemText = ui and ui.itemInfoOverlay and ui.itemInfoOverlay.text
	local infoText = ui and ui.infoOverlay and ui.infoOverlay.text
	local itemLayout = ui and ui.itemShop and ui.itemShop.itemLayout

	return itemLayout and itemLayout.effectFont or itemText and (itemText.bodyFont or itemText.font) or infoText and (infoText.bodyFont or infoText.font) or ui and ui.font or love.graphics.getFont(), tonumber(itemLayout and itemLayout.effectScale or itemText and itemText.bodyScale or infoText and infoText.bodyScale or 1) or 1, itemLayout and itemLayout.effectColor or itemText and itemText.bodyColor or infoText and infoText.bodyColor or {
		0.82,
		0.84,
		0.86,
		1
	}
end

-- 在 battlefield.units 里反查单位的键(优先 unitsMeta.used 非空的那个)
local function findUnitKey(battlefield, unit)
	if not battlefield or not battlefield.units or not unit then
		return nil
	end

	local found = nil

	for key, candidate in pairs(battlefield.units) do
		if candidate == unit then
			local meta = battlefield.unitsMeta and battlefield.unitsMeta[key]

			if meta and type(meta.used) == "string" and meta.used ~= "" then
				return key
			end

			found = found or key
		end
	end

	return found
end

local function getOutlineShader()
	if sc.outlineShaderCache then
		return sc.outlineShaderCache
	end

	sc.outlineShaderCache = love.graphics.newShader([[
        extern vec2 texelStep;
        extern vec4 outlineColor;
        extern float threshold;
        extern float radiusPx;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            float a0 = Texel(tex, tc).a;
            if (a0 > threshold) {
                return vec4(0.0);
            }
            float found = 0.0;
            for (int radiusIndex = 1; radiusIndex <= 6; radiusIndex++) {
                float r = float(radiusIndex);
                if (r > radiusPx) { break; }
                vec2 s = texelStep * r;
                float a1 = Texel(tex, tc + vec2( s.x, 0.0)).a;
                float a2 = Texel(tex, tc + vec2(-s.x, 0.0)).a;
                float a3 = Texel(tex, tc + vec2(0.0,  s.y)).a;
                float a4 = Texel(tex, tc + vec2(0.0, -s.y)).a;
                float a5 = Texel(tex, tc + vec2( s.x,  s.y)).a;
                float a6 = Texel(tex, tc + vec2(-s.x, -s.y)).a;
                float a7 = Texel(tex, tc + vec2( s.x, -s.y)).a;
                float a8 = Texel(tex, tc + vec2(-s.x,  s.y)).a;
                float neighbor = max(max(max(a1, a2), max(a3, a4)), max(max(a5, a6), max(a7, a8)));
                if (neighbor > threshold) {
                    found = 1.0;
                    break;
                }
            }
            if (found <= 0.0) {
                return vec4(0.0);
            }
            return outlineColor;
        }
    ]])

	return sc.outlineShaderCache
end

-- DPS 槽位遮罩: 对 dpsslot.png 做边界洪泛, 生成"贴近不透明像素"的白色遮罩图
local function getDpsSlotMask(radius)
	local idx = math.max(1, math.min(6, math.floor((tonumber(radius) or 1) + 0.5)))

	if dpsSlotMaskCache[idx] then
		return dpsSlotMaskCache[idx]
	end

	local ok, data = pcall(love.image.newImageData, "src/sprites/background/mainbackground/dpsslot.png")

	if not ok or not data then
		return nil
	end

	local w, h = data.getDimensions(data)
	local alpha = {}
	local outside = {}
	local queueX = {}
	local queueY = {}
	local qHead = 1
	local qTail = 0

	local function pixelIndex(x, y)
		return y * w + x + 1
	end

	local function isOpaque(x, y)
		if x < 0 or y < 0 or w <= x or h <= y then
			return false
		end

		return alpha[pixelIndex(x, y)] == true
	end

	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local _, _, _, a = data:getPixel(x, y)

			alpha[pixelIndex(x, y)] = (a or 0) > 0.01
		end
	end

	local function flood(x, y)
		if x < 0 or y < 0 or w <= x or h <= y then
			return
		end

		if outside[pixelIndex(x, y)] or alpha[pixelIndex(x, y)] then
			return
		end

		outside[pixelIndex(x, y)] = true
		qTail = qTail + 1
		queueY[qTail] = y
		queueX[qTail] = x
	end

	for x = 0, w - 1 do
		flood(x, 0)
		flood(x, h - 1)
	end

	for y = 0, h - 1 do
		flood(0, y)
		flood(w - 1, y)
	end

	while qHead <= qTail do
		local cx = queueX[qHead]
		local cy = queueY[qHead]

		qHead = qHead + 1

		flood(cx + 1, cy)
		flood(cx - 1, cy)
		flood(cx, cy + 1)
		flood(cx, cy - 1)
	end

	local outData = love.image.newImageData(w, h)

	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local near = false

			if outside[pixelIndex(x, y)] then
				for dy = -idx, idx do
					for dx = -idx, idx do
						if dx * dx + dy * dy <= idx * idx and isOpaque(x + dx, y + dy) then
							near = true

							break
						end
					end

					if near then
						break
					end
				end
			end

			outData:setPixel(x, y, 1, 1, 1, near and 1 or 0)
		end
	end

	local image = love.graphics.newImage(outData)

	image:setFilter("nearest", "nearest")

	dpsSlotMaskCache[idx] = image

	return image
end

local function getUnitColorSwapShader()
	if sc.colorSwapShaderCache then
		return sc.colorSwapShaderCache
	end

	if sc.colorSwapShaderFailed then
		return nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern vec3 sourceA;
        extern vec3 targetA;
        extern vec3 sourceB;
        extern vec3 targetB;
        extern vec3 sourceC;
        extern vec3 targetC;
        extern float threshold;

        vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
            vec4 texel = Texel(tex, texture_coords);
            if (texel.a > 0.001) {
                if (distance(texel.rgb, sourceA) <= threshold) {
                    texel.rgb = targetA;
                } else if (distance(texel.rgb, sourceB) <= threshold) {
                    texel.rgb = targetB;
                } else if (distance(texel.rgb, sourceC) <= threshold) {
                    texel.rgb = targetC;
                }
            }
            return texel * color;
        }
    ]])

	if ok and shader then
		sc.colorSwapShaderCache = shader

		return sc.colorSwapShaderCache
	end

	sc.colorSwapShaderFailed = true

	return nil
end

local function getPrismFoilShader()
	if sc.prismFoilShaderCache then
		return sc.prismFoilShaderCache
	end

	if sc.prismFoilShaderFailed then
		return nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
      extern number u_time;
      extern vec3   u_uiBase;
      extern vec2   u_dir;
      extern number u_cycle;
      extern number u_scale;
      extern number u_grainScale;
      extern number u_grainAmp;
      extern number u_filmFreq;
      extern number u_filmAmp;
      extern number u_specular;
      extern number u_fresnelPow;
      extern number u_colorGain;
      extern number u_saturation;
      extern number u_mixBP;

      vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
        return a + b * cos(6.28318 * (c * x + d));
      }
      float hash(vec2 p){
        return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
      }
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
        vec4 base = Texel(tex, tc);
        if (base.a <= 0.001) return vec4(0.0);

        vec2 dir = u_dir;
        if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
        else dir = normalize(dir);
        vec2 ortho = vec2(-dir.y, dir.x);

        float u = dot(tc, dir) * u_scale + (u_time / max(u_cycle, 0.001));
        float v = dot(tc, ortho) * u_scale;

        float grainLine = abs(sin(dot(tc, ortho) * u_grainScale));
        float grainNoise = hash(tc * 97.0);
        float grain = mix(grainLine, grainNoise, 0.25);

        float film = u_filmAmp * (0.5 + 0.5 * sin(6.28318 * (u * u_filmFreq + grainNoise * 0.15)));
        float x = u + film;

        vec3 colBP = palette(x, vec3(0.75, 0.70, 0.78), vec3(0.25, 0.20, 0.28), vec3(1.00, 1.00, 1.00), vec3(0.10, 0.43, 0.78));
        vec3 colWide = palette(u, vec3(0.72), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66));
        vec3 foil = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));

        float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
        float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
        float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.15;

        float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
        vec3 outRGB = foil * grainMul + spec;

        outRGB = mix(u_uiBase, outRGB, 0.82);

        float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
        outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));

        float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
        outRGB *= (luma * u_colorGain * 1.5);

        return vec4(outRGB, base.a) * color;
      }
    ]])

	if ok and shader then
		sc.prismFoilShaderCache = shader

		return sc.prismFoilShaderCache
	end

	sc.prismFoilShaderFailed = true

	return nil
end

-- 取三元色: 优先 color[i], 逐分量 tonumber 兜底 fallback[i]
local function normalizeColor3(color, fallback)
	if type(color) ~= "table" then
		return fallback
	end

	return {
		tonumber(color[1] or fallback[1]) or fallback[1],
		tonumber(color[2] or fallback[2]) or fallback[2],
		tonumber(color[3] or fallback[3]) or fallback[3]
	}
end

-- 把年级字符串规范化成 normal/advanced/rare/legendary/prism 之一
local function normalizeGradeKey(grade)
	local key = tostring(grade or ""):lower()

	if key == "" then
		return "normal"
	end

	if key == "common" then
		return "normal"
	end

	if key == "legend" or key == "l" then
		return "legendary"
	end

	if key == "r" then
		return "rare"
	end

	if key == "p" then
		return "prism"
	end

	local gradeDefs = constants and constants.unitGrades or {}

	if ((gradeDefs or {}).colors or {})[key] then
		return key
	end

	local labels = gradeDefs.labels or {}

	for labelKey, label in pairs(labels) do
		if key == tostring(label or ""):lower() then
			return normalizeGradeKey(labelKey)
		end
	end

	return "normal"
end

local function gradeKeyOf(entry)
	if not entry then
		return "normal"
	end

	if entry.specialJackpot5th == true or entry.unit and (entry.unit.jackpot5th == true or entry.unit.specialJackpot5th == true) or entry.battleUnit and (entry.battleUnit.jackpot5th == true or entry.battleUnit.specialJackpot5th == true) then
		return "prism"
	end

	return normalizeGradeKey(entry.grade or entry.rarity or entry.unit and (entry.unit.grade or entry.unit.rarity) or entry.battleUnit and (entry.battleUnit.grade or entry.battleUnit.rarity))
end

-- [?] 草稿里 fallback 是一串 (key ~= "x" or {色值}) 的 and 链再接 normalizeColor3
--     的结果, 按草稿原样保留; 其确切求值形态待清单核对。
local function gradeColor(gradeKey, palette, override)
	return normalizeColor3(override and (override.color or override.borderColor) or palette and palette.colors and palette.colors[gradeKey], (gradeKey ~= "advanced" or {
		0.6,
		0.85,
		0.65
	}) and (gradeKey ~= "rare" or {
		0.6,
		0.75,
		1
	}) and (gradeKey ~= "legendary" or {
		0.9215686274509803,
		0.5725490196078431,
		0.16862745098039217
	}) and (gradeKey ~= "prism" or {
		0.8,
		0.4,
		1
	}) and normalizeColor3((constants and constants.unitGrades and constants.unitGrades.colors or {})[gradeKey], {
		1,
		1,
		1
	}))
end

-- 应用棱彩箔面 shader: 把 foil 参数逐项 send 后 setShader, 返回 shader
local function applyPrismFoil(owner, foilSource)
	if not getPrismFoilShader() then
		return nil
	end

	local shader = getPrismFoilShader()
	local foil = type(foilSource and foilSource.foil) == "table" and foilSource.foil or type(owner and owner.prismFoil) == "table" and owner.prismFoil or {}

	local function send(name, value)
		if shader.hasUniform and not shader:hasUniform(name) then
			return
		end

		pcall(function ()
			shader:send(name, value)
		end)
	end

	send("u_time", (love.timer and love.timer.getTime and love.timer.getTime() or 0) % 10000)
	send("u_uiBase", normalizeColor3(foil.uiBase, {
		0.24313725490196078,
		0.20784313725490197,
		0.27450980392156865
	}))
	send("u_dir", foil.dir or {
		1,
		0.4
	})
	send("u_cycle", tonumber(foil.cycle or foil.cycleSec or 4) or 4)
	send("u_scale", tonumber(foil.scale or 2) or 2)
	send("u_grainScale", tonumber(foil.grainScale or 3) or 3)
	send("u_grainAmp", tonumber(foil.grainAmp or 0.2) or 0.2)
	send("u_filmFreq", tonumber(foil.filmFreq or 2) or 2)
	send("u_filmAmp", tonumber(foil.filmAmp or 0.25) or 0.25)
	send("u_specular", tonumber(foil.specular or 0.5) or 0.5)
	send("u_fresnelPow", tonumber(foil.fresnelPow or 2.5) or 2.5)
	send("u_colorGain", tonumber(foil.colorGain or 1.8) or 1.8)
	send("u_saturation", tonumber(foil.saturation or 1.5) or 1.5)
	send("u_mixBP", tonumber(foil.mixBP or 0.32) or 0.32)
	love.graphics.setShader(shader)

	return shader
end

-- 应用年级换色调色板: prism 走箔面, 其余走三色替换 shader
local function applyGradePalette(ui, gradeKeyRaw)
	local gradeKey = normalizeGradeKey(gradeKeyRaw)

	if (ui and ui.dpsWindow and ui.dpsWindow.slotList or {}).gradePalette == false then
		return nil
	end

	local palette = ui and ui.dpsWindow and ui.dpsWindow.slotList and ui.dpsWindow.slotList.gradePalette

	if type(palette) ~= "table" then
		palette = {}
	end

	if palette == false or palette.enabled == false then
		return nil
	end

	local entry = type(palette[gradeKey]) == "table" and palette[gradeKey] or {}

	if entry.enabled == false then
		return nil
	end

	if gradeKey == "normal" and entry.enabled ~= true then
		return nil
	end

	if gradeKey == "prism" and entry.foil ~= false and palette.prismFoil ~= false then
		return applyPrismFoil(palette, entry)
	end

	local shader = getUnitColorSwapShader()

	if not shader then
		return nil
	end

	local swaps = entry.swaps or {}
	local swap1 = swaps[1] or {}
	local swap2 = swaps[2] or {}
	local swap3 = swaps[3] or {}
	local source = entry.source or palette.source or {}
	local baseColor = gradeColor(gradeKey, palette, entry)
	local shadowMul = tonumber(entry.shadowMul or palette.shadowMul or palette.darkMul or 0.48) or 0.48
	local midMul = tonumber(entry.midMul or palette.midMul or 0.64) or 0.64

	shader:send("sourceA", normalizeColor3(swap1.from or source[1], {
		0.3843137254901961,
		0.3333333333333333,
		0.396078431372549
	}))
	shader:send("targetA", normalizeColor3(swap1.to, baseColor))
	shader:send("sourceB", normalizeColor3(swap2.from or source[2], {
		0.1803921568627451,
		0.13333333333333333,
		0.1843137254901961
	}))
	shader:send("targetB", normalizeColor3(swap2.to or entry.shadowColor, {
		clamp((baseColor[1] or 1) * shadowMul, 0, 1),
		clamp((baseColor[2] or 1) * shadowMul, 0, 1),
		clamp((baseColor[3] or 1) * shadowMul, 0, 1)
	}))
	shader:send("sourceC", normalizeColor3(swap3.from or source[3], {
		0.24313725490196078,
		0.20784313725490197,
		0.27450980392156865
	}))
	shader:send("targetC", normalizeColor3(swap3.to or entry.midColor, {
		clamp((baseColor[1] or 1) * midMul, 0, 1),
		clamp((baseColor[2] or 1) * midMul, 0, 1),
		clamp((baseColor[3] or 1) * midMul, 0, 1)
	}))
	shader:send("threshold", tonumber(entry.threshold or palette.threshold or 0.012) or 0.012)
	love.graphics.setShader(shader)

	return shader
end

-- 单位(或其 unit)是否带有指定 id 的印记
local function unitHasImprint(unit, imprintId)
	if not unit then
		return false
	end

	local imprints = unit.imprints or unit.imps or unit.unit and (unit.unit.imprints or unit.unit.imps)

	if not imprints then
		return false
	end

	for _, imp in pairs(imprints) do
		if imp and imp.id == imprintId then
			return true
		end
	end

	return false
end


local function getTintShader()
	if sc.tintShaderCache then
		return sc.tintShaderCache
	end

	sc.tintShaderCache = love.graphics.newShader([[
        extern vec3 u_tint;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            // We want to multiply the background by the tint where the sprite is.
            // Areas with alpha 0 should return white (1,1,1) so the multiplication is neutral.
            vec3 res = mix(vec3(1.0, 1.0, 1.0), u_tint, texel.a);
            return vec4(res, 1.0);
        }
    ]])

	return sc.tintShaderCache
end

-- 年级辉光调色板(hi/lo/glow 三色)
-- [?] 草稿首个分支用 slot0、其余分支用 slot1, 疑为同一参数, 待清单核对。
local function gradeGlowPalette(gradeKey)
	if gradeKey == "advanced" then
		return {
			hi = {
				0.32,
				0.68,
				0.42
			},
			lo = {
				0.14,
				0.31,
				0.19
			},
			glow = {
				0.43,
				0.92,
				0.57
			}
		}
	elseif gradeKey == "special" then
		return {
			hi = {
				0.9411764705882353,
				0.30980392156862746,
				0.8470588235294118
			},
			lo = {
				0.42,
				0.1,
				0.36
			},
			glow = {
				1,
				0.48,
				0.91
			}
		}
	elseif gradeKey == "rare" or gradeKey == "r" then
		return {
			hi = {
				0.24,
				0.48,
				0.76
			},
			lo = {
				0.11,
				0.22,
				0.34
			},
			glow = {
				0.31,
				0.62,
				0.99
			}
		}
	elseif gradeKey == "legendary" or gradeKey == "legend" or gradeKey == "l" then
		return {
			hi = {
				0.79,
				0.6,
				0.12
			},
			lo = {
				0.36,
				0.27,
				0.05
			},
			glow = {
				0.99,
				0.75,
				0.15
			}
		}
	elseif gradeKey == "normal" or not gradeKey or gradeKey == "" then
		return {
			hi = {
				0.5450980392156862,
				0.5450980392156862,
				0.5450980392156862
			},
			lo = {
				0.49019607843137253,
				0.49019607843137253,
				0.49019607843137253
			},
			glow = {
				0.7215686274509804,
				0.7215686274509804,
				0.7215686274509804
			}
		}
	elseif gradeKey == "prism" then
		return {
			hi = {
				0.8156862745098039,
				0.6588235294117647,
				1
			},
			lo = {
				0.4470588235294118,
				0.2196078431372549,
				0.7686274509803922
			},
			glow = {
				1,
				0.96,
				1
			}
		}
	end

	return {
		hi = {
			0.6666666666666666,
			0.3803921568627451,
			0.7764705882352941
		},
		lo = {
			0.592156862745098,
			0.23137254901960785,
			0.7294117647058823
		},
		glow = {
			0.9098039215686274,
			0.8156862745098039,
			0.9882352941176471
		}
	}
end


local function getPrismGlowShader()
	if sc.prismGlowShaderCache then
		return sc.prismGlowShaderCache
	end

	if sc.prismGlowShaderFailed then
		return nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern float u_time;
        extern float baseAlpha;
        extern float pulse;
        vec3 rainbow(float x){
            return 0.62 + 0.38 * cos(6.28318 * (x + vec3(0.00, 0.33, 0.67)));
        }
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
            float fade = Texel(tex, tc).a;
            float edgeBand = min(min(tc.x, 1.0 - tc.x), min(tc.y, 1.0 - tc.y));
            float phase = tc.x * 0.90 + tc.y * 0.65 - edgeBand * 4.0 + u_time * 0.16;
            vec3 rgb = mix(rainbow(phase), vec3(1.0), 0.08);
            return vec4(rgb, fade * baseAlpha * pulse) * color;
        }
    ]])

	if not ok or not shader then
		sc.prismGlowShaderFailed = true
	else
		sc.prismGlowShaderCache = shader
	end

	return sc.prismGlowShaderCache
end


local function getSilhouetteShader()
	if sc.silhouetteShaderCache then
		return sc.silhouetteShaderCache
	end

	sc.silhouetteShaderCache = love.graphics.newShader([[
        extern vec2 texelStep;
        extern vec4 outlineColor;
        extern float threshold;
        extern float radiusPx;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            float a0 = Texel(tex, tc).a;
            if (a0 <= threshold) {
                vec2 s = texelStep;
                float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
                float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
                float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
                float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;

                if (max(max(aL, aR), max(aU, aD)) > threshold) {
                    return outlineColor;
                }

                if (radiusPx > 1.0) {
                    float extra = radiusPx - 1.0;
                    vec2 pos = tc / texelStep;
                    vec2 f = fract(pos);
                    float aLL = Texel(tex, tc + vec2(-s.x * 2.0, 0.0)).a;
                    if (aLL > threshold && f.x < extra) return outlineColor;
                    float aRR = Texel(tex, tc + vec2( s.x * 2.0, 0.0)).a;
                    if (aRR > threshold && f.x > (1.0 - extra)) return outlineColor;
                    float aUU = Texel(tex, tc + vec2(0.0, -s.y * 2.0)).a;
                    if (aUU > threshold && f.y < extra) return outlineColor;
                    float aDD = Texel(tex, tc + vec2(0.0,  s.y * 2.0)).a;
                    if (aDD > threshold && f.y > (1.0 - extra)) return outlineColor;
                }
            }
            return vec4(0.0);
        }
    ]])

	return sc.silhouetteShaderCache
end

-- 边框/圆环遮罩图缓存(半径基准初值 2, 与失败键一起按尺寸缓存)
local bc = { maskRadius = 2, img = nil, failedKey = nil, w = 0, h = 0, radius = 0 }
local rc = { img = nil, failedKey = nil, w = 0, h = 0, p2 = 0, p3 = 0 }

-- 生成一张只有边框为白色的 w*h 图(按尺寸+半径缓存)
local function getBorderFrameImage(w, h)
	if not w or not h or w <= 0 or h <= 0 then
		w, h = love.graphics.getDimensions()
	end

	local key = table.concat({
		math.floor(w + 0.5),
		math.floor(h + 0.5),
		bc.maskRadius
	}, ":")

	if bc.img and bc.w == w and bc.h == h and bc.radius == bc.maskRadius then
		return bc.img
	end

	if bc.failedKey == key then
		return nil
	end

	local ok, image = pcall(function ()
		local data = love.image.newImageData(w, h)
		local inset = math.min(w, h) < 3 and 0 or 1
		local x0 = inset
		local x1 = w - 1 - inset
		local y0 = inset
		local y1 = h - 1 - inset

		if inset <= w - 1 - inset and y0 <= y1 then
			for x = x0, x1 do
				data.setPixel(data, x, y0, 1, 1, 1, 1)

				if y1 ~= y0 then
					data.setPixel(data, x, y1, 1, 1, 1, 1)
				end
			end

			for y = y0 + 1, y1 - 1 do
				data.setPixel(data, x0, y, 1, 1, 1, 1)

				if x1 ~= x0 then
					data.setPixel(data, x1, y, 1, 1, 1, 1)
				end
			end
		end

		local img = love.graphics.newImage(data)

		img:setFilter("nearest", "nearest")

		if data.release then
			pcall(data.release, data)
		end

		return img
	end)

	if not ok or not image then
		bc.failedKey = key

		return nil
	end

	if bc.img then
		pcall(bc.img.release, bc.img)
	end

	bc.img = image
	bc.h = h
	bc.w = w
	bc.radius = bc.maskRadius
	bc.failedKey = nil

	return bc.img
end

-- [?] 草稿里 slot3/slot5 未赋值先用, 疑为被吞掉的局部量, 待清单核对。
local function ringFalloff(ring, depth, exponent)
	local divisor = math.max(0.5, tonumber(depth) or 0.5)

	if math.max(0, math.floor(tonumber(ring) or 0)) == 1 then
		return 0
	end

	if math.abs(ring - 1) < 1 or divisor < ring then
		return 0
	end

	return math.pow(1 - clamp((ring - 1) / divisor, 0, 1), math.max(0.001, tonumber(exponent) or 1))
end

-- 生成同心圆环渐隐图(按尺寸+参数缓存)
local function getRingFadeImage(w, h, depth, exponent)
	local key = table.concat({
		math.max(1, math.floor((tonumber(w) or 1) + 0.5)),
		math.max(1, math.floor((tonumber(h) or 1) + 0.5)),
		math.max(0.5, tonumber(depth) or 0.5),
		math.max(0.001, tonumber(exponent) or 1)
	}, ":")

	if rc.img and rc.w == w and rc.h == h and rc.p2 == depth and rc.p3 == exponent then
		return rc.img
	end

	if rc.failedKey == key then
		return nil
	end

	local ok, image = pcall(function ()
		local data = love.image.newImageData(w, h)
		local maxRing = (math.min(w, h) - 1) * 0.5

		for ring = 0, math.min(math.floor(maxRing), math.floor(depth) + 1) do
			local alpha = ringFalloff(ring, depth, exponent)

			if alpha > 0 then
				local x0 = ring
				local x1 = w - 1 - ring
				local y0 = ring
				local y1 = h - 1 - ring

				if ring <= w - 1 - ring and y0 <= y1 then
					for x = x0, x1 do
						data.setPixel(data, x, y0, 1, 1, 1, alpha)

						if y1 ~= y0 then
							data.setPixel(data, x, y1, 1, 1, 1, alpha)
						end
					end

					for y = y0 + 1, y1 - 1 do
						data.setPixel(data, x0, y, 1, 1, 1, alpha)

						if x1 ~= x0 then
							data.setPixel(data, x1, y, 1, 1, 1, alpha)
						end
					end
				end
			end
		end

		local img = love.graphics.newImage(data)

		img:setFilter("nearest", "nearest")

		if data.release then
			pcall(data.release, data)
		end

		return img
	end)

	if not ok or not image then
		rc.failedKey = key

		return nil
	end

	if rc.img then
		pcall(rc.img.release, rc.img)
	end

	rc.img = image
	rc.h = h
	rc.w = w
	rc.p3 = exponent
	rc.p2 = depth
	rc.failedKey = nil

	return rc.img
end


local function getTimeStopShadeShader()
	if sc.timeStopShadeShaderCache then
		return sc.timeStopShadeShaderCache
	end

	sc.timeStopShadeShaderCache = love.graphics.newShader([[
        extern float u_strength;
        extern bool u_ts_active;
        extern vec2 u_ts_center;
        extern float u_ts_radius;
        extern float u_ts_softness;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            // standard luminance weights
            float gray = dot(texel.rgb, vec3(0.299, 0.587, 0.114));
            float mask = 1.0;
            if (u_ts_active) {
                float dist = distance(sc, u_ts_center);
                float edge = smoothstep(u_ts_radius, u_ts_radius + u_ts_softness, dist);
                mask = 1.0 - edge;
            }
            vec3 res = mix(texel.rgb, vec3(gray), u_strength * mask);
            return vec4(res * color.rgb, texel.a * color.a);
        }
    ]])

	return sc.timeStopShadeShaderCache
end


local function getSlowShader()
	if sc.slowShaderCache then
		return sc.slowShaderCache
	end

	sc.slowShaderCache = love.graphics.newShader([[
        extern number u_time;
        extern number u_slowStrength;
        extern vec3 u_slowColor;
        extern vec3 u_slowEdgeColor;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.01) return vec4(0.0);

            vec3 slowColor = u_slowColor;

            // Pulse the background intensity for breathing effect
            float pulse = 0.5 + 0.5 * sin(u_time * 2.5);

            // A slow-moving horizontal heavy gravity wave scrolling down the unit (friction)
            float wave = sin(tc.y * 12.0 + u_time * 2.2);
            wave = smoothstep(-0.4, 0.4, wave); // high-contrast sluggish bands

            // Mix rich bronze fatigue tint into the unit's color (45% mix for good visibility)
            vec3 tinted = mix(texel.rgb, slowColor, 0.45 * u_slowStrength * (0.65 + 0.35 * pulse));

            // Heavy dark sluggish bands (darkening/shadowing effect)
            tinted = mix(tinted, tinted * 0.30, u_slowStrength * 0.60 * wave);

            // Add a subtle glowing friction highlight along the scrolling edge (perfect middle ground!)
            float edge = sin(tc.y * 12.0 + u_time * 2.2 - 0.22);
            edge = smoothstep(0.85, 1.0, edge); // thin elegant glow line
            tinted += u_slowEdgeColor * edge * 0.35 * u_slowStrength;

            return vec4(tinted, texel.a) * color;
        }
    ]])

	return sc.slowShaderCache
end


local function getBindShader()
	if sc.bindShaderCache then
		return sc.bindShaderCache
	end

	sc.bindShaderCache = love.graphics.newShader([[
        extern number u_time;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.01) return vec4(0.0);

            vec3 bindCore = vec3(0.78, 0.34, 1.00);
            vec3 bindViolet = vec3(0.48, 0.16, 0.92);
            vec3 bindLight = vec3(0.96, 0.70, 1.00);
            float pulse = 0.72 + 0.28 * sin(u_time * 6.0);

            float band1 = 1.0 - smoothstep(0.028, 0.070, abs(sin((tc.y + tc.x * 0.22) * 18.0 - u_time * 3.0)));
            float band2 = 1.0 - smoothstep(0.030, 0.074, abs(sin((tc.y - tc.x * 0.24) * 15.0 + u_time * 2.4)));
            float cross = max(band1, band2 * 0.75);

            float lock = smoothstep(0.50, 0.92, cross);
            vec3 tint = mix(texel.rgb, bindViolet, 0.30 * pulse);
            tint = mix(tint, bindCore, lock * 0.82);

            float edgeLine = smoothstep(0.70, 1.0, cross);
            tint += bindCore * edgeLine * 0.62 * pulse;
            tint += bindLight * edgeLine * 0.30;

            return vec4(tint, texel.a) * color;
        }
    ]])

	return sc.bindShaderCache
end


local function getBlinkShader()
	if sc.blinkShaderCache then
		return sc.blinkShaderCache
	end

	sc.blinkShaderCache = love.graphics.newShader([[
        extern number u_time;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.05) {
                discard;
            }

            float blink = step(0.46, fract(u_time * 14.0));
            float pulse = 0.26 + blink * 0.54;
            return vec4(1.0, 1.0, 1.0, texel.a * pulse) * color;
        }
    ]])

	return sc.blinkShaderCache
end


local function getSolarShader()
	if sc.solarShaderCache ~= nil then
		return sc.solarShaderCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern number u_time;
        extern number u_strength;
        extern number u_flash;
        extern vec4 u_quadRect;
        extern vec2 u_frameSize;

        float hash(vec2 p) {
            vec3 p3  = fract(vec3(p.xyx) * 0.1031);
            p3 += dot(p3, p3.yzx + 33.33);
            return fract((p3.x + p3.y) * p3.z);
        }

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.01) {
                discard;
            }

            vec2 safeQuadSize = max(u_quadRect.zw, vec2(0.000001));
            vec2 safeFrameSize = max(u_frameSize, vec2(1.0));
            vec2 localUV = clamp((tc - u_quadRect.xy) / safeQuadSize, vec2(0.0), vec2(0.999999));
            vec2 pixel = floor(localUV * safeFrameSize);
            vec2 onePixel = safeQuadSize / safeFrameSize;
            vec2 sampleMin = u_quadRect.xy + onePixel * 0.5;
            vec2 sampleMax = u_quadRect.xy + safeQuadSize - onePixel * 0.5;

            // Detect exact 1-pixel inner silhouette edge
            float neighborAlpha = 1.0;
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc + vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc - vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc + vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc - vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            float isEdge = step(0.15, texel.a - neighborAlpha);

            vec3 orig = texel.rgb * color.rgb;
            float luma = dot(orig, vec3(0.299, 0.587, 0.114));

            // Authentic Pixel Color Palette (Golden Yellow & Warm Amber)
            vec3 darkBronze   = vec3(0.16, 0.09, 0.02);
            vec3 richAmber    = vec3(0.55, 0.30, 0.05);
            vec3 goldYellow   = vec3(0.96, 0.70, 0.12);
            vec3 brightSolar  = vec3(1.00, 0.94, 0.40);
            vec3 pixelWhite   = vec3(1.00, 1.00, 0.90);

            // 1. 2x2 Bayer Dithering Matrix
            vec2 ditherPos = mod(pixel, vec2(2.0));
            float ditherThreshold = 0.50;
            if (ditherPos.x < 1.0 && ditherPos.y < 1.0) ditherThreshold = 0.25;
            else if (ditherPos.x >= 1.0 && ditherPos.y < 1.0) ditherThreshold = 0.75;
            else if (ditherPos.x < 1.0 && ditherPos.y >= 1.0) ditherThreshold = 1.00;
            else ditherThreshold = 0.50;

            // 2. Discrete 2-Row Pixel Wave Scrolling Downward
            float stepY = floor(localUV.y * safeFrameSize.y);
            float waveStep = mod(stepY - floor(u_time * 8.0), 10.0);
            float isWaveRow = step(waveStep, 1.5);

            // Tone mapping with pixel dithering
            vec3 ditherColor = (ditherThreshold < (0.60 * u_strength)) ? goldYellow : richAmber;
            vec3 res = mix(orig, ditherColor, u_strength * 0.45);

            // Wave highlight row
            res = mix(res, brightSolar, isWaveRow * u_strength * 0.45);

            // 3. Crisp 1px Silhouette Golden Rim
            float rimBlink = step(0.35, fract(u_time * 3.5 + pixel.y * 0.15));
            vec3 rimCol = mix(goldYellow, brightSolar, rimBlink);
            res = mix(res, rimCol, isEdge * u_strength * 0.95);

            // 4. Chunky 1-Pixel Micro Sparkles
            float starRnd = hash(pixel + vec2(43.17, 89.61));
            if (starRnd > 0.94) {
                float starBlink = step(0.40, fract(u_time * 6.0 + starRnd * 10.0));
                res = mix(res, pixelWhite, starBlink * u_strength * 0.80);
            }

            // 5. Singularity Impact Flash (u_flash)
            if (u_flash > 0.001) {
                vec3 flashCol = mix(brightSolar, pixelWhite, 0.70);
                res = mix(res, flashCol, u_flash * 0.95);
            }

            return vec4(clamp(res, 0.0, 1.0), texel.a * color.a);
        }
    ]])

	sc.solarShaderCache = ok and shader or false

	return sc.solarShaderCache or nil
end


local function getShieldHeatShader()
	if sc.shieldHeatShaderCache ~= nil then
		return sc.shieldHeatShaderCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern number u_time;
        extern number u_heat;
        extern number u_flash;
        extern number u_dir;
        extern vec4 u_quadRect;
        extern vec2 u_frameSize;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.01) {
                discard;
            }

            vec2 safeQuadSize = max(u_quadRect.zw, vec2(0.000001));
            vec2 safeFrameSize = max(u_frameSize, vec2(1.0));
            vec2 localUV = clamp((tc - u_quadRect.xy) / safeQuadSize,
                vec2(0.0), vec2(0.999999));
            vec2 onePixel = safeQuadSize / safeFrameSize;
            vec2 sampleMin = u_quadRect.xy + onePixel * 0.5;
            vec2 sampleMax = u_quadRect.xy + safeQuadSize - onePixel * 0.5;

            // Exact 1-pixel inner silhouette edge
            float neighborAlpha = 1.0;
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc + vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc - vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc + vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha, Texel(tex, clamp(tc - vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            float isEdge = step(0.15, texel.a - neighborAlpha);

            vec3 orig = texel.rgb * color.rgb;

            // Shield face edge takes glowing cyan / golden kinetic rim
            // In texture UVs, localUV.x < 0.3 is the shield area
            float shieldFactor = smoothstep(0.40, 0.05, localUV.x);
            vec3 shieldEnergyCol = mix(vec3(0.22, 0.74, 0.97), vec3(1.00, 0.95, 0.60), shieldFactor);

            vec3 res = orig;
            if (isEdge > 0.5) {
                res = mix(res, shieldEnergyCol, u_heat * 0.95);
            }

            // Contact impact whiteout flash
            if (u_flash > 0.001) {
                vec3 flashCol = vec3(1.00, 0.98, 0.90);
                res = mix(res, flashCol, u_flash * 0.95);
            }

            return vec4(clamp(res, 0.0, 1.0), texel.a * color.a);
        }
    ]])

	sc.shieldHeatShaderCache = ok and shader or false

	return sc.shieldHeatShaderCache or nil
end


local function getStoneShader()
	if sc.stoneShaderCache then
		return sc.stoneShaderCache
	end

	sc.stoneShaderCache = love.graphics.newShader([[
        extern number u_progress;
        extern number u_facing;
        extern vec4 u_quadRect;
        extern vec2 u_frameSize;
        extern vec3 u_brightStone;
        extern vec3 u_darkStone;
        extern vec2 u_verticalBounds;

        float stoneHash(vec2 p) {
            return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
        }
        float spriteAlpha(Image tex, vec2 uv) {
            if (uv.x < u_quadRect.x || uv.y < u_quadRect.y ||
                uv.x >= u_quadRect.x + u_quadRect.z || uv.y >= u_quadRect.y + u_quadRect.w) return 0.0;
            return Texel(tex, uv).a;
        }
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a <= 0.0) {
                discard;
            }

            vec2 safeQuadSize = max(u_quadRect.zw, vec2(0.000001));
            vec2 localUV = clamp((tc - u_quadRect.xy) / safeQuadSize, vec2(0.0), vec2(0.999999));
            vec2 pixel = floor(localUV * max(u_frameSize, vec2(1.0)));

            // Stone spreads upward in small irregular patches, attached to
            // sprite pixels. The finished mineral surface never crawls/flickers.
            float progress = clamp(u_progress, 0.0, 1.0);
            float jitter = (stoneHash(vec2(floor(pixel.x / 3.0), 5.0)) - 0.5) * 2.5;
            float front = mix(u_verticalBounds.y, u_verticalBounds.x, progress)
                + jitter * 4.0 * progress * (1.0 - progress);
            float stoneMask = smoothstep(front - 0.6, front + 0.6, pixel.y + 0.5);
            if (progress <= 0.0) stoneMask = 0.0;
            if (progress >= 0.999) stoneMask = 1.0;
            vec4 original = texel * color;
            if (stoneMask <= 0.001) return original;

            // Keep faces, clothing folds and equipment readable as carved
            // relief, instead of replacing the whole figure with two flat tones.
            float luma = dot(texel.rgb, vec3(0.299, 0.587, 0.114));
            vec2 texelStep = safeQuadSize / max(u_frameSize, vec2(1.0));
            float litEdge = 1.0 - spriteAlpha(tex, tc - vec2(texelStep.x * u_facing, 0.0));
            float topEdge = 1.0 - spriteAlpha(tex, tc - vec2(0.0, texelStep.y));
            float darkEdge = 1.0 - spriteAlpha(tex, tc + vec2(texelStep.x * u_facing, 0.0));
            float facet = (stoneHash(floor(pixel / 4.0)) - 0.5) * 0.065;
            float grain = (stoneHash(pixel) - 0.5) * 0.025;
            float tone = clamp(0.10 + luma * 0.86 + facet + grain
                + litEdge * 0.12 + topEdge * 0.10 - darkEdge * 0.08, 0.0, 1.0);
            vec3 stone = mix(u_darkStone, u_brightStone, tone);

            // Sparse hairline fractures with a faint raised lip. Avoid masking
            // the darkest authored details (eyes, outlines, armor seams).
            float vein = mod(pixel.x + floor(pixel.y * 0.5) + floor(pixel.y / 7.0), 17.0);
            float fractureArea = step(0.46, stoneHash(vec2(floor(pixel.y / 5.0), 9.0)))
                * smoothstep(0.12, 0.35, luma);
            stone *= 1.0 - (1.0 - step(1.0, vein)) * fractureArea * 0.23;
            stone += vec3(0.045, 0.044, 0.037) * (step(1.0, vein) - step(2.0, vein)) * fractureArea;
            // A muted chalk edge briefly marks the advancing crust, then settles.
            float settling = (1.0 - smoothstep(0.0, 2.0, abs(pixel.y + 0.5 - front)))
                * step(0.001, progress) * (1.0 - step(0.999, progress));
            stone += vec3(0.075, 0.071, 0.055) * settling;
            // Preserve the source sprite alpha exactly; only RGB is replaced.
            return vec4(mix(original.rgb, stone, stoneMask), texel.a * color.a);
        }
    ]])

	return sc.stoneShaderCache
end


local function getCurseShader()
	if sc.curseShaderCache ~= nil then
		return sc.curseShaderCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern number u_time;
        extern vec4 u_quadRect;
        extern vec2 u_frameSize;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a <= 0.0) {
                discard;
            }

            vec2 safeQuadSize = max(u_quadRect.zw, vec2(0.000001));
            vec2 safeFrameSize = max(u_frameSize, vec2(1.0));
            vec2 localUV = clamp(
                (tc - u_quadRect.xy) / safeQuadSize,
                vec2(0.0), vec2(0.999999));
            vec2 pixel = floor(localUV * safeFrameSize);
            vec2 onePixel = safeQuadSize / safeFrameSize;
            vec2 sampleMin = u_quadRect.xy + onePixel * 0.5;
            vec2 sampleMax = u_quadRect.xy + safeQuadSize - onePixel * 0.5;

            float neighborAlpha = 1.0;
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc + vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc - vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc + vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc - vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);

            vec3 original = texel.rgb * color.rgb;
            float luminance = dot(original, vec3(0.299, 0.587, 0.114));
            vec3 deepCurse = vec3(0.10, 0.015, 0.16);
            vec3 curseMid = vec3(0.64, 0.07, 0.48);
            vec3 curseHighlight = vec3(1.00, 0.62, 0.16);
            vec3 cursed = mix(deepCurse, curseMid,
                smoothstep(0.03, 0.52, luminance));
            cursed = mix(cursed, curseHighlight,
                smoothstep(0.52, 0.95, luminance));

            // Preserve the source shading underneath a strong hostile palette,
            // then place a crisp gold rim inside the original opaque pixels.
            cursed = mix(cursed, original, 0.10);
            float innerEdge = smoothstep(0.04, 0.72,
                max(0.0, texel.a - neighborAlpha));
            cursed = mix(cursed, curseHighlight, innerEdge * 0.78);

            // A restrained moving curse band changes RGB only. Alpha remains
            // exactly the source sprite alpha, so silhouettes never blur/fade.
            float band = 0.5 + 0.5 * sin(
                u_time * 5.0 + pixel.x * 0.42 - pixel.y * 0.31);
            cursed += vec3(0.10, 0.015, 0.09) * band;
            return vec4(clamp(cursed, 0.0, 1.0), texel.a * color.a);
        }
    ]])

	sc.curseShaderCache = ok and shader or false

	return sc.curseShaderCache or nil
end


local function getTemptShader()
	if sc.temptShaderCache ~= nil then
		return sc.temptShaderCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
        extern number u_time;
        extern vec4 u_quadRect;
        extern vec2 u_frameSize;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a <= 0.0) {
                discard;
            }

            vec2 safeQuadSize = max(u_quadRect.zw, vec2(0.000001));
            vec2 safeFrameSize = max(u_frameSize, vec2(1.0));
            vec2 localUV = clamp(
                (tc - u_quadRect.xy) / safeQuadSize,
                vec2(0.0), vec2(0.999999));
            vec2 pixel = floor(localUV * safeFrameSize);
            vec2 onePixel = safeQuadSize / safeFrameSize;
            vec2 sampleMin = u_quadRect.xy + onePixel * 0.5;
            vec2 sampleMax = u_quadRect.xy + safeQuadSize - onePixel * 0.5;

            float neighborAlpha = 1.0;
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc + vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc - vec2(onePixel.x, 0.0), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc + vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);
            neighborAlpha = min(neighborAlpha,
                Texel(tex, clamp(tc - vec2(0.0, onePixel.y), sampleMin, sampleMax)).a);

            vec3 original = texel.rgb * color.rgb;
            vec3 heartPink = vec3(1.00, 0.10, 0.42);
            vec3 blush = vec3(1.00, 0.82, 0.89);

            // Keep the source palette. Two quick blush pulses cover only the
            // source sprite's opaque pixels; there is no frame-positioned mask
            // that could flicker on an isolated head/weapon pixel.
            float cycle = mod(u_time, 0.72) / 0.72;
            float firstBeat = 1.0 - smoothstep(0.0, 0.075,
                abs(cycle - 0.14));
            float secondBeat = 1.0 - smoothstep(0.0, 0.065,
                abs(cycle - 0.30));
            float heartbeat = max(firstBeat, secondBeat * 0.72);
            vec3 tempted = mix(original, heartPink,
                0.07 + heartbeat * 0.28);
            tempted = mix(tempted, blush, heartbeat * 0.14);

            float innerEdge = smoothstep(0.04, 0.72,
                max(0.0, texel.a - neighborAlpha));
            tempted = mix(tempted, blush,
                innerEdge * (0.48 + heartbeat * 0.34));
            return vec4(clamp(tempted, 0.0, 1.0), texel.a * color.a);
        }
    ]])

	sc.temptShaderCache = ok and shader or false

	return sc.temptShaderCache or nil
end


local function getBlueFireShader()
	if sc.blueFireShaderCache then
		return sc.blueFireShaderCache
	end

	sc.blueFireShaderCache = love.graphics.newShader([[
        extern float u_grayscale;
        extern bool u_ts_active;
        extern vec2 u_ts_center;
        extern float u_ts_radius;
        extern float u_ts_softness;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            // Shift red-heavy palette to a natural blue-cyan fire palette
            float luma = (texel.r + texel.g + texel.b) / 3.0;
            vec3 blueFire = vec3(texel.g * 0.4, texel.g * 0.8 + texel.r * 0.2, texel.r * 1.0 + texel.b);
            vec3 res = blueFire * color.rgb;
            float mask = 1.0;
            if (u_ts_active) {
                float dist = distance(sc, u_ts_center);
                float edge = smoothstep(u_ts_radius, u_ts_radius + u_ts_softness, dist);
                mask = 1.0 - edge;
            }
            float grayAmt = u_grayscale * mask;
            if (grayAmt > 0.001) {
                float gray = dot(res, vec3(0.299, 0.587, 0.114));
                res = mix(res, vec3(gray), grayAmt);
            }
            return vec4(res, texel.a * color.a);
        }
    ]])

	return sc.blueFireShaderCache
end

-- 年级服装调色(供换色 shader 取色)
local gradeClothesPalettes = {
	normal = {
		clothesH = {
			0.718,
			0.604,
			0.51
		},
		clothes = {
			0.545,
			0.416,
			0.31
		},
		shadow = {
			0.373,
			0.275,
			0.2
		}
	},
	advanced = {
		clothesH = {
			0.588,
			0.89,
			0.639
		},
		clothes = {
			0.373,
			0.682,
			0.424
		},
		shadow = {
			0.247,
			0.49,
			0.298
		}
	},
	rare = {
		clothesH = {
			0.596,
			0.847,
			0.973
		},
		clothes = {
			0.376,
			0.596,
			0.91
		},
		shadow = {
			0.251,
			0.345,
			0.753
		}
	},
	legendary = {
		clothesH = {
			0.49,
			0.459,
			0.427
		},
		clothes = {
			0.227,
			0.227,
			0.251
		},
		shadow = {
			0.137,
			0.137,
			0.165
		},
		cloakH = {
			0.416,
			0.31,
			0.451
		},
		cloak = {
			0.275,
			0.192,
			0.302
		},
		ironHighlight = {
			1,
			0.945,
			0.702
		},
		ironColor = {
			0.886,
			0.784,
			0.435
		},
		ironShadow = {
			0.624,
			0.494,
			0.184
		}
	},
	prism = {
		clothesH = {
			1,
			1,
			1
		},
		clothes = {
			0.918,
			0.902,
			0.855
		},
		shadow = {
			0.812,
			0.784,
			0.722
		},
		cloakH = {
			0.902,
			0.878,
			0.949
		},
		cloak = {
			0.722,
			0.69,
			0.839
		},
		ironHighlight = {
			1,
			0.945,
			0.702
		},
		ironColor = {
			0.886,
			0.784,
			0.435
		},
		ironShadow = {
			0.624,
			0.494,
			0.184
		}
	}
}

local auxImages = {}

-- quad 在整图中的归一化矩形 {x, y, w, h}
local function quadRectOf(image, quad)
	if not image or not quad then
		return {
			0,
			0,
			0,
			0
		}
	end

	local w = image:getWidth()
	local h = image:getHeight()
	local vx, vy, vw, vh = quad:getViewport()

	return {
		w > 0 and vx / w or 0,
		h > 0 and vy / h or 0,
		w > 0 and vw / w or 0,
		h > 0 and vh / h or 0
	}
end

local sunSpriteFailed = false

-- 128x128 径向阳光辉光图(程序生成, 按角度摆动 + 径向衰减)
local function getSunSprite()
	if sc.sunSprite then
		return sc.sunSprite
	end

	if sunSpriteFailed then
		return nil
	end

	if not love or not love.image or not love.image.newImageData or not love.graphics then
		return nil
	end

	local ok, image = pcall(function ()
		local size = 128
		local data = love.image.newImageData(size, size)

		local function smooth01(x0, x1, x)
			local t = math.max(0, math.min(1, (x - x0) / (x1 - x0)))

			return t * t * (3 - 2 * t)
		end

		for py = 0, size - 1 do
			for px = 0, size - 1 do
				local nx = ((px + 0.5) / size - 0.5) * 2 * 0.9
				local ny = ((py + 0.5) / size - 0.5) * 2 * 0.9 * 1.6

				data:setPixel(px, py, 1, 0.9, 0.4, math.max(0, math.min(1, smooth01(0.2, 0.85, 0.5 + 0.5 * math.sin((math.atan2 and math.atan2(ny, nx) or math.atan(ny, nx)) * 7)) * math.exp(-(nx * nx + ny * ny) * 1.8) * (1 - smooth01(0.7, 0.995, math.sqrt(nx * nx + ny * ny))))))
			end
		end

		local img = love.graphics.newImage(data)

		if data.release then
			pcall(data.release, data)
		end

		img.setFilter(img, "linear", "linear")

		return img
	end)

	if not ok or not image then
		sunSpriteFailed = true

		return nil
	end

	sc.sunSprite = image

	return sc.sunSprite
end

-- 时停波前状态
local ts = { a = 0, b = 0, center = nil, phase = "idle", elapsed = 0, inDur = 1, outDur = 1, softness = 18, c = 0, d = 0 }

-- 当前时停波前信息(中心/半径/柔边), 未激活时返回 nil
-- [?] 草稿里 radius 先取 maxDist, 波前表达式只参与 <0 时清零的判断, 按草稿保留。
local function timeStopWaveInfo(rect, ui)
	if not (ui and (ui.timeStopT or 0) > 0 or ts.phase and ts.phase ~= "idle") then
		return nil
	end

	local cx, cy = nil

	if ts.center then
		cx = ts.center[1]
		cy = ts.center[2]
	elseif ui and ui.timeStopSource then
		cy = ui.timeStopSource.y or 0
		cx = ui.timeStopSource.x or 0
	elseif rect then
		cy = rect.y + rect.h * 0.5
		cx = rect.x + rect.w * 0.5
	else
		local w, h = love.graphics.getDimensions()

		cy = h * 0.5
		cx = w * 0.5
	end

	local maxDist = nil

	if not rect then
		local w, h = love.graphics.getDimensions()
		local dx = math.max(cx, w - cx)
		local dy = math.max(cy, h - cy)

		maxDist = math.sqrt(dx * dx + dy * dy)
	else
		local dx = math.max(math.abs(cx - rect.x), math.abs(cx - (rect.x + rect.w)))
		local dy = math.max(math.abs(cy - rect.y), math.abs(cy - (rect.y + rect.h)))

		maxDist = math.sqrt(dx * dx + dy * dy)
	end

	local radius = ts.phase == "in" and maxDist * smoothstep(ts.inDur > 0 and ts.elapsed / ts.inDur or 1) or ts.phase == "out" and maxDist * (1 - smoothstep(ts.outDur > 0 and ts.elapsed / ts.outDur or 1)) or maxDist

	if radius < 0 then
		radius = 0
	end

	local scale = 1

	if ui and ui.ui and ui.ui.scale then
		scale = ui.ui.scale
	end

	return {
		active = true,
		cx = cx,
		cy = cy,
		radius = radius,
		softness = ts.softness * scale
	}
end

local byImageOwner = nil
local byImageCache = nil

-- 在 owner 表里按 .image 反查条目(弱键缓存, 换 owner 时重建)
local function findEntryByImage(owner, image)
	if byImageOwner ~= owner then
		byImageCache = setmetatable({}, {
			__mode = "k"
		})
		byImageOwner = owner
	end

	local found = byImageCache[image]

	if found == nil then
		found = false

		for _, entry in pairs(owner) do
			if entry.image == image then
				found = entry

				break
			end
		end

		byImageCache[image] = found
	end

	return found
end

-- 当前战斗的时停上下文表(由外部设置; 带 timeStopT 字段)。多个导出函数都读它。
local tsContext = nil

-- 单位应受时停灰度影响时返回 1, 否则 0(清单核对: 单参数, 读 tsContext.timeStopT;
-- 无单位时返回 1, 带 "timeless" 印记者返回 0)
local function timeStopGrayAmount(unit)
	if not tsContext then
		return 0
	end

	if (tsContext.timeStopT or 0) <= 0 then
		return 0
	end

	if not unit then
		return 1
	end

	if unitHasImprint(unit, "timeless") then
		return 0
	end

	return 1
end

-- 按单位的 skin/符号/阶级/子类解析它应使用的 assets.units 条目
local function resolveUnitAsset(unit, image)
	if not unit then
		return nil
	end

	local units = assets.units
	local skin = unit.skin or unit.unit and unit.unit.skin

	if skin and units and units[skin] then
		return units[skin]
	end

	if image and units then
		local entry = findEntryByImage(units, image)

		if entry then
			return entry
		end
	end

	if (unit.symbol or unit.sym) and units then
		local rank = tonumber(unit.rank or 1) or 1
		local subclass = unit.subclassKey or unit.subclassName or unit.subclass
		local symbol = unit.symbol or unit.sym

		if symbol == "Joker" or symbol == "J" then
			if subclass and units[subclass] then
				return units[subclass]
			end

			if rank >= 3 and units.Illusionist then
				return units.Illusionist
			end

			if rank >= 2 and units.Trickster then
				return units.Trickster
			end

			return units.Jester or units.Joker or units.J
		elseif symbol == "W" then
			if subclass and units[subclass] then
				return units[subclass]
			end

			if rank <= 1 and (unit.grade == "prism" or unit.jackpot5th == true) and units["슬레이어"] then
				return units["슬레이어"]
			end

			if rank >= 3 then
				return units.MiniSwordMan03 or units.MiniSwordMan
			elseif rank >= 2 then
				return units.MiniSwordMan02 or units.MiniSwordMan
			else
				return units.MiniSwordMan
			end
		elseif symbol == "A" then
			if subclass and units[subclass] then
				return units[subclass]
			end

			if rank <= 1 and (unit.grade == "prism" or unit.jackpot5th == true) and units["명궁"] then
				return units["명궁"]
			end

			if rank >= 3 then
				return units.MiniArcherMan03 or units.MiniArcherMan
			elseif rank >= 2 then
				return units.MiniArcherMan02 or units.MiniArcherMan
			else
				return units.MiniArcherMan
			end
		elseif symbol == "S" then
			if (subclass == "랜서" or subclass == "Lancer" or subclass == "랜서 (Lancer)") and units[subclass] then
				return units[subclass]
			end

			if rank <= 1 and (unit.grade == "prism" or unit.jackpot5th == true) and units["랜서"] then
				return units["랜서"]
			end

			if rank >= 3 then
				if subclass == "우드워든" or subclass == "WoodWarden" then
					return units["우드워든"] or units.MiniSpearMan03 or units.MiniSpearMan
				end

				return units.MiniSpearMan03 or units.MiniSpearMan
			elseif rank >= 2 then
				return units.MiniSpearMan02 or units.MiniSpearMan
			else
				return units.MiniSpearMan
			end
		elseif symbol == "M" then
			if rank <= 1 and (unit.grade == "prism" or unit.jackpot5th == true) and units["금단술사"] then
				return units["금단술사"]
			end

			if rank == 2 and (subclass == "리치" or subclass == "Lich" or subclass == "리치 (Lich)") and units["리치"] then
				return units["리치"]
			end

			if rank == 2 and (unit.grade == "prism" or unit.jackpot5th == true) and units["예지술사"] then
				return units["예지술사"]
			end

			if rank == 3 and (subclass == "리치로드" or subclass == "Lich Lord" or subclass == "리치로드 (Lich Lord)") and units["리치로드"] then
				return units["리치로드"]
			end

			if rank == 3 and (unit.grade == "prism" or unit.jackpot5th == true) and units["예언자"] then
				return units["예언자"]
			end

			if rank >= 3 then
				if subclass == "본메이지" or subclass == "BoneMage" then
					return units["본메이지"] or units["현자 엘프"] or units.MiniMage
				elseif subclass == "엘프 현자" then
					return units["엘프 현자"] or units["현자 엘프"] or units.MiniMage
				elseif subclass == "원시법사" then
					return units["원시법사"] or units["현자 엘프"] or units.MiniMage
				end

				return units["현자 엘프"] or units.MiniMage
			elseif rank >= 2 then
				if subclass == "엘프법사" and units["엘프법사"] then
					return units["엘프법사"]
				end

				if subclass == "야생법사" and units["야생법사"] then
					return units["야생법사"]
				end

				return units["주술사"] or units.MiniMage
			else
				if subclass == "마도사" and units["마도사"] then
					return units["마도사"]
				end

				local grade = unit.grade and tostring(unit.grade):lower() or "normal"

				if grade == "l" or grade == "legend" then
					grade = "legendary"
				end

				if grade == "advanced" and units["마도사"] then
					return units["마도사"]
				end

				return units.MiniMage
			end
		elseif symbol == "H" then
			local rankH = tonumber(unit.rank or 1) or 1
			local gradeH = unit.grade and tostring(unit.grade):lower() or "normal"

			if gradeH == "l" or gradeH == "legend" then
				gradeH = "legendary"
			end

			if subclass == "크로노워커" or subclass == "Chrono Walker" or subclass == "크로노워커 (Chrono Walker)" then
				return units[subclass] or units["크로노워커"]
			end

			if subclass == "페이즈" or subclass == "Phase" or subclass == "페이즈 (Phase)" then
				return units[subclass] or units["페이즈"]
			end

			if subclass == "숲의 심장" or subclass == "Wildheart" or subclass == "숲의 심장 (Wildheart)" then
				return units[subclass] or units["숲의 심장"]
			end

			if rankH == 3 and (gradeH == "prism" or unit.jackpot5th == true) and units["숲의 심장"] then
				return units["숲의 심장"]
			end

			if subclass == "실반" or subclass == "Sylvan" or subclass == "실반 (Sylvan)" then
				return units[subclass] or units["실반"]
			end

			if rankH == 2 and (gradeH == "prism" or unit.jackpot5th == true) and units["실반"] then
				return units["실반"]
			end

			if subclass == "나이트메어" or subclass == "Nightmare" or subclass == "나이트메어 (Nightmare)" then
				return units[subclass] or units["나이트메어"]
			end

			if subclass == "월광사제" or subclass == "Moon Priestess" or subclass == "월광사제 (Moon Priestess)" then
				return units[subclass] or units["월광사제"]
			end

			if subclass == "초승달 여왕" or subclass == "Crescent Queen" or subclass == "초승달 여왕 (Crescent Queen)" then
				return units[subclass] or units["초승달 여왕"]
			end

			if subclass == "아포칼립스" or subclass == "Apocalypse" or subclass == "아포칼립스 (Apocalypse)" then
				return units[subclass] or units["아포칼립스"]
			end

			if rankH <= 1 and (gradeH == "prism" or unit.jackpot5th == true) and units["환수기병"] then
				return units["환수기병"]
			end

			if rankH <= 1 and gradeH == "legendary" and units["사령기병"] then
				return units["사령기병"]
			end

			if rankH <= 1 and gradeH == "advanced" and units["철기병"] then
				return units["철기병"]
			end

			if rankH >= 3 then
				if subclass == "엘프기병" then
					return units.MiniHorseMan03_hp03 or units.MiniHorseMan03
				elseif subclass == "성기병" then
					return units.MiniHorseMan03_hp02 or units.MiniHorseMan03
				end

				return units.MiniHorseMan03 or units["기병"]
			elseif rankH >= 2 then
				return units["돌격병"] or units["기병"]
			else
				return units["기병"]
			end
		elseif symbol == "D" then
			if subclass == "CrownRevenant" or subclass == "타이탄" or subclass == "Titan" or subclass == "타이탄 (Titan)" or subclass == "레버넌트" or subclass == "Revenant" or subclass == "레버넌트 (Revenant)" then
				return units.CrownRevenant
			end

			if subclass == "LegendarySpecter" or subclass == "스펙터" or subclass == "Specter" or subclass == "스펙터 (Specter)" then
				return units.LegendarySpecter
			end

			if subclass == "리퍼" or subclass == "Reaper" or subclass == "리퍼 (Reaper)" then
				return units["리퍼"]
			end

			if subclass == "소울리퍼" or subclass == "Soul Reaper" or subclass == "소울리퍼 (Soul Reaper)" then
				return units["소울리퍼"]
			end

			if subclass == "파멸의 천사" or subclass == "Angel of Ruin" or subclass == "파멸의 천사 (Angel of Ruin)" then
				return units[subclass] or units["파멸의 천사"]
			end

			if subclass == "도미니온" or subclass == "Dominion" or subclass == "도미니온 (Dominion)" then
				return units[subclass] or units["도미니온"]
			end

			if subclass == "대천사" or subclass == "Archangel" or subclass == "대천사 (Archangel)" then
				return units[subclass] or units["대천사"]
			end

			if subclass == "타락천사" or subclass == "Fallen Angel" or subclass == "타락천사 (Fallen Angel)" then
				return units[subclass] or units["타락천사"]
			end

			if subclass == "천사" or subclass == "Angel" or subclass == "천사 (Angel)" then
				return units[subclass] or units["천사"]
			end

			if subclass == "셰이드" or subclass == "Shade" or subclass == "셰이드 (Shade)" then
				return units[subclass] or units["셰이드"]
			end

			if subclass == "심판관" or subclass == "Arbiter" or subclass == "심판관 (Arbiter)" then
				return units["심판관"]
			end

			if subclass == "빙결여제" or subclass == "Frost Empress" or subclass == "빙결여제 (Frost Empress)" then
				return units["빙결여제"]
			end

			if subclass == "서리칼날" or subclass == "Frostblade" or subclass == "서리칼날 (Frostblade)" then
				return units["서리칼날"]
			end

			if subclass == "RarePaladin" or subclass == "Paladin" or subclass == "팔라딘 (Paladin)" then
				return units.RarePaladin
			end

			if subclass == "드루이드" and units["드루이드"] then
				return units["드루이드"]
			end

			if subclass == "엔트" and units["엔트"] then
				return units["엔트"]
			end

			if subclass == "빅터" and units["빅터"] then
				return units["빅터"]
			end

			if subclass == "엔트로드" and units["엔트로드"] then
				return units["엔트로드"]
			end

			if subclass == "프랑켄슈타인" and units["프랑켄슈타인"] then
				return units["프랑켄슈타인"]
			end

			if subclass == "검황" then
				return units["검황"]
			elseif subclass == "암흑장군" then
				return units["암흑장군"]
			end

			local gradeD = unit.grade and tostring(unit.grade):lower() or "normal"

			if gradeD == "l" or gradeD == "legend" then
				gradeD = "legendary"
			end

			if rank <= 1 and (gradeD == "prism" or unit.jackpot5th == true) and units["천사"] then
				return units["천사"]
			elseif rank <= 1 and gradeD == "legendary" and units["셰이드"] then
				return units["셰이드"]
			elseif rank <= 1 and gradeD == "rare" and units["수호자"] then
				return units["수호자"]
			elseif rank <= 1 and gradeD == "advanced" and units["드루이드"] then
				return units["드루이드"]
			end

			if rank >= 3 then
				return units.MiniDuelist03 or units.MiniDuelist
			elseif rank >= 2 then
				return units.MiniDuelist02 or units.MiniDuelist
			else
				return units.MiniDuelist
			end
		end
	end

	return nil
end

-- 解析单位资源并校验其 imageData 尺寸不小于目标图, 否则作废
local function resolveCheckedAsset(unit, image)
	local entry = resolveUnitAsset(unit, image)

	if entry and image and entry.image ~= image and entry.imageData and image.getDimensions then
		local iw, ih = image:getDimensions()
		local aw, ah = entry.imageData:getDimensions()

		if aw < iw or ah < ih then
			return nil
		end
	end

	return entry
end

-- 在资源帧表里按 quad 查其 bounds 的中心点(及顶部 y)
local function quadCenterFor(asset, quad)
	if not asset or not asset.quads or not asset.bounds then
		return nil, nil, nil
	end

	for anim, quads in pairs(asset.quads) do
		for i, q in ipairs(quads) do
			if q == quad and asset.bounds[anim] and asset.bounds[anim][i] then
				local b = asset.bounds[anim][i]

				return b.x + b.w * 0.5, b.y + b.h * 0.5, b.y
			end
		end
	end

	return nil, nil, nil
end

-- 按 quad 查 bounds(先直接比对, 再按 viewport 全等比对), 返回 bounds, 动画名, 序号
local function findQuadBounds(asset, quad)
	if not asset or not asset.quads or not asset.bounds then
		return nil, nil, nil
	end

	for anim, quads in pairs(asset.quads) do
		for i, q in ipairs(quads) do
			if q == quad and asset.bounds[anim] and asset.bounds[anim][i] and (asset.bounds[anim][i].w or 0) > 0 and (asset.bounds[anim][i].h or 0) > 0 then
				return asset.bounds[anim][i], anim, i
			end
		end
	end

	if quad and quad.getViewport then
		local vx, vy, vw, vh = quad.getViewport(quad)

		for anim, quads in pairs(asset.quads) do
			for i, q in ipairs(quads) do
				if q and q.getViewport then
					local qx, qy, qw, qh = q.getViewport(q)

					if vx == qx and vy == qy and vw == qw and vh == qh and asset.bounds[anim] and asset.bounds[anim][i] and (asset.bounds[anim][i].w or 0) > 0 and (asset.bounds[anim][i].h or 0) > 0 then
						return asset.bounds[anim][i], anim, i
					end
				end
			end
		end
	end

	return nil, nil, nil
end

local function isShieldGnoll(unit)
	return unit and (unit.kind == "Shield Gnoll" or unit.kind == "방패 놀" or unit.kind == "방패 놀 (Shield Gnoll)" or unit.skin == "방패 놀 (Shield Gnoll)")
end

-- LCG 随机数发生器工厂(护盾电弧用, 保证同种子同轨迹)
local function makeRng(seed)
	local state = seed

	return function ()
		state = (state * 1103515245 + 12345) % 2147483648.0

		return state / 2147483648.0
	end
end

-- 生成一条随机折线电弧: 返回点列, 朝向角, 偏移量
local function makeBolt(x, y, radius, seed)
	local rng = makeRng(seed)
	local angle = rng() * math.pi * 2
	local offset = (rng() - 0.5) * radius * 0.35
	local px = x + math.cos(angle) * offset
	local py = y + math.sin(angle) * offset
	local nx = -math.sin(angle)
	local ny = math.cos(angle)
	local halfChord = math.sqrt(math.max(0, radius ^ 2 - offset ^ 2))
	local pointCount = 5
	local points = {
		{
			x = px - nx * halfChord,
			y = py - ny * halfChord
		},
		[pointCount] = {
			x = px + nx * halfChord,
			y = py + ny * halfChord
		}
	}
	local cosA = math.cos(angle)
	local sinA = math.sin(angle)

	for i = 2, pointCount - 1 do
		local t = (i - 1) / (pointCount - 1)
		local jitter = (rng() - 0.5) * radius * 0.22

		points[i] = {
			x = px + nx * halfChord * (2 * t - 1) + cosA * jitter,
			y = py + ny * halfChord * (2 * t - 1) + sinA * jitter
		}
	end

	return points, angle, offset
end

-- 绘制一条电弧(三层描线 + 节点分叉小弧)
local function drawBolt(points, angle, radius, seed, alpha, scale)
	love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scale or 1) + 0.5)) * 2.2)
	love.graphics.setColor(0.3, 0.85, 1, 0.22 * alpha)

	for i = 1, #points - 1 do
		love.graphics.line(points[i].x, points[i].y, points[i + 1].x, points[i + 1].y)
	end

	love.graphics.setLineWidth(scale * 1.5)
	love.graphics.setColor(0.02, 0.1, 0.2, 0.55 * alpha)

	for i = 1, #points - 1 do
		love.graphics.line(points[i].x - 0.5, points[i].y - 0.5, points[i + 1].x - 0.5, points[i + 1].y - 0.5)
	end

	love.graphics.setLineWidth(scale * 0.8)
	love.graphics.setColor(1, 1, 1, 0.95 * alpha)

	for i = 1, #points - 1 do
		love.graphics.line(points[i].x, points[i].y, points[i + 1].x, points[i + 1].y)
	end

	local rng = makeRng(seed * 7 + 13)

	love.graphics.setLineWidth(scale * 0.6)

	for i = 2, #points - 1 do
		local p = points[i]

		for _ = 1, 1 + math.floor(rng() * 2) do
			local branchAngle = angle + (rng() > 0.5 and 1 or -1) * math.pi * 0.5 + (rng() - 0.5) * 0.8
			local branchLen = radius * (0.12 + rng() * 0.12)

			love.graphics.setColor(0.9, 0.98, 1, 0.85 * alpha)
			love.graphics.line(p.x, p.y, p.x + math.cos(branchAngle) * branchLen, p.y + math.sin(branchAngle) * branchLen)

			if rng() > 0.4 then
				local subAngle = branchAngle + (rng() - 0.5) * 1
				local subLen = branchLen * 0.6
				local bx = p.x + math.cos(branchAngle) * branchLen
				local by = p.y + math.sin(branchAngle) * branchLen

				love.graphics.line(bx, by, bx + math.cos(subAngle) * subLen, by + math.sin(subAngle) * subLen)
			end
		end
	end
end

-- 绘制盾卫的护盾光球(常态脉冲球 + 破碎时的电弧/碎片动画)
local function drawShieldOrb(unit, asset, quad, x, y, scaleX, scaleY, rot, ox, oy)
	if not isShieldGnoll(unit) then
		return
	end

	local charges = unit.shieldBlockCharges
	local breakT = unit.shieldOrbBreakT or 0

	if not (charges == nil or (charges or 0) > 0 or breakT > 0) then
		return
	end

	local entry = resolveCheckedAsset(unit, asset)
	local bounds = nil

	if entry then
		bounds = ({
			findQuadBounds(entry, quad)
		})[1]
	end

	local vx, vy, vw, vh = quad:getViewport()
	local footX = require("src.ui.widgets").sprite_anchor.idleFootX(entry)
	local centerSrcX = footX or bounds and bounds.x + bounds.w * 0.5 or vw * 0.5
	local centerSrcY = bounds and bounds.y + bounds.h * 0.5 or vh * 0.5
	local bw = bounds and bounds.w or vw
	local bh = bounds and bounds.h or vh
	local cx = x + (centerSrcX - (ox or 0)) * (scaleX or 1)
	local cy = y + (centerSrcY - (oy or 0)) * (scaleY or 1)
	local radius = math.max(bw * math.abs(scaleX or 1), bh * math.abs(scaleY or 1)) * 0.4 + math.sin(love.timer.getTime() * 5.5) * 1 + math.max(0, math.min(1, (unit.shieldOrbPulseT or 0) / 0.28)) * 2
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedLineWidth = love.graphics.getLineWidth()

	love.graphics.setLineStyle("smooth")
	love.graphics.setBlendMode("alpha")

	if charges == nil or (charges or 0) > 0 then
		local pulse = math.max(0, math.min(1, (unit.shieldOrbPulseT or 0) / 0.28))

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 + 0.08 * pulse)
		love.graphics.circle("fill", cx, cy, radius, 36)
		love.graphics.setColor(0.4, 0.8, 1, 0.06)
		love.graphics.circle("fill", cx, cy, radius * 0.92, 36)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 + 0.2 * pulse)
		love.graphics.circle("line", cx, cy, radius, 36)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4)
		love.graphics.circle("line", cx, cy, radius + 1, 36)
		love.graphics.setColor(1, 1, 1, 0.35 + 0.15 * pulse)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.4 + 0.5)))
		love.graphics.arc("line", "open", cx, cy, radius * 0.86, math.pi * 1.05, math.pi * 1.45, 16)
		love.graphics.setColor(1, 1, 1, 0.65)
		love.graphics.circle("fill", cx - radius * 0.38, cy - radius * 0.38, radius * 0.12, 16)
		love.graphics.setColor(0.3, 0.7, 1, 0.25)
		love.graphics.arc("line", "open", cx, cy, radius * 0.9, math.pi * 0.05, math.pi * 0.45, 16)

		if charges == 1 then
			if not unit.shieldOrbSeed then
				unit.shieldOrbSeed = love.math.random(1, 100000)
			end

			local seed = unit.shieldOrbSeed
			local points, boltAngle = makeBolt(cx, cy, radius, seed)

			drawBolt(points, boltAngle, radius, seed, 1, scaleX)
		end
	end

	if breakT > 0 then
		-- [?] 缓动公式草稿为 1 - (1 - (1 - t))^3, 化简后等于 1 - t^3, 待清单核对。
		local breakK = 1 - (1 - (1 - math.max(0, math.min(1, breakT / 0.45)))) ^ 3

		if not unit.shieldOrbSeed then
			unit.shieldOrbSeed = love.math.random(1, 100000)
		end

		local seed = unit.shieldOrbSeed * 23 + 203
		local rng = makeRng(seed)

		love.graphics.setColor(0.7, 0.92, 1, (1 - breakK) * 0.65)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.8)))
		love.graphics.circle("line", cx, cy, radius * (1 + breakK * 0.35), 36)

		if breakK < 0.35 then
			love.graphics.setColor(1, 1, 1, (1 - breakK / 0.35) * 0.8)
			love.graphics.circle("fill", cx, cy, radius * (0.2 + breakK * 0.6), 24)
		end

		local points, boltAngle = makeBolt(cx, cy, radius, seed)
		local shift = breakK * radius * 0.5
		local fade = 1 - breakK
		local halfX = cx + math.cos(boltAngle + math.pi) * shift
		local halfY = cy + math.sin(boltAngle + math.pi) * shift

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 * fade)
		love.graphics.arc("fill", halfX, halfY, radius, boltAngle + math.pi * 0.5, boltAngle + math.pi * 1.5, 18)
		love.graphics.setColor(0.4, 0.8, 1, 0.06 * fade)
		love.graphics.arc("fill", halfX, halfY, radius * 0.92, boltAngle + math.pi * 0.5, boltAngle + math.pi * 1.5, 18)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 * fade)
		love.graphics.arc("line", "open", halfX, halfY, radius, boltAngle + math.pi * 0.5, boltAngle + math.pi * 1.5, 18)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4 * fade)
		love.graphics.arc("line", "open", halfX, halfY, radius + 1, boltAngle + math.pi * 0.5, boltAngle + math.pi * 1.5, 18)
		love.graphics.setColor(1, 1, 1, 0.35 * fade)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.4 + 0.5)))
		love.graphics.arc("line", "open", halfX, halfY, radius * 0.86, boltAngle + math.pi * 1.05, boltAngle + math.pi * 1.45, 16)
		love.graphics.setColor(1, 1, 1, 0.65 * fade)
		love.graphics.circle("fill", halfX + math.cos(boltAngle + math.pi * 1.25) * radius * 0.54, halfY + math.sin(boltAngle + math.pi * 1.25) * radius * 0.54, radius * 0.12, 16)
		drawBolt(makeBolt(halfX, halfY, radius, seed), boltAngle, radius, seed, fade, scaleX)

		halfX = cx + math.cos(boltAngle) * shift
		halfY = cy + math.sin(boltAngle) * shift

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 * fade)
		love.graphics.arc("fill", halfX, halfY, radius, boltAngle - math.pi * 0.5, boltAngle + math.pi * 0.5, 18)
		love.graphics.setColor(0.4, 0.8, 1, 0.06 * fade)
		love.graphics.arc("fill", halfX, halfY, radius * 0.92, boltAngle - math.pi * 0.5, boltAngle + math.pi * 0.5, 18)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 * fade)
		love.graphics.arc("line", "open", halfX, halfY, radius, boltAngle - math.pi * 0.5, boltAngle + math.pi * 0.5, 18)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4 * fade)
		love.graphics.arc("line", "open", halfX, halfY, radius + 1, boltAngle - math.pi * 0.5, boltAngle + math.pi * 0.5, 18)
		love.graphics.setColor(0.3, 0.7, 1, 0.25 * fade)
		love.graphics.arc("line", "open", halfX, halfY, radius * 0.9, boltAngle + math.pi * 0.05, boltAngle + math.pi * 0.45, 16)
		drawBolt(makeBolt(halfX, halfY, radius, seed), boltAngle, radius, seed, fade, scaleX)

		local shardRng = makeRng(seed * 3 + 17)

		for i, pointIndex in ipairs({
			2,
			3,
			4
		}) do
			local p = points[pointIndex]
			local shardAngle = (i % 2 == 0 and boltAngle or boltAngle + math.pi) + (shardRng() - 0.5) * 0.3
			local shardDist = radius * (0.3 + shardRng() * 0.35)
			local sx = p.x + math.cos(shardAngle) * shardDist * breakK
			local sy = p.y + math.sin(shardAngle) * shardDist * breakK
			local rot = (shardRng() - 0.5) * 4 * breakK
			local size = radius * (0.24 + shardRng() * 0.16)

			local function rotate(dx, dy)
				return sx + dx * math.cos(rot) - dy * math.sin(rot), sy + dx * math.sin(rot) + dy * math.cos(rot)
			end

			local x1, y1 = rotate(0, -size * 0.6)
			local x2, y2 = rotate(-size * 0.45, size * 0.45)
			local x3, y3 = rotate(size * 0.45, size * 0.3)
			local shardAlpha = (1 - breakK) * 0.9

			love.graphics.setColor(0.75, 0.92, 1, (1 - breakK) * 0.55)
			love.graphics.polygon("fill", x1, y1, x2, y2, x3, y3)
			love.graphics.setLineWidth(math.max(1, math.floor(math.abs(scaleX or 1) * 1.5)))
			love.graphics.setColor(0.3, 0.8, 1, 0.4 * shardAlpha)
			love.graphics.polygon("line", x1, y1, x2, y2, x3, y3)
			love.graphics.setLineWidth(1)
			love.graphics.setColor(1, 1, 1, shardAlpha)
			love.graphics.polygon("line", x1, y1, x2, y2, x3, y3)
		end

		love.graphics.setLineWidth(1.5)

		for i = 1, 6 do
			local rayAngle = i / fade * math.pi * 2 + (rng() - 0.5) * 0.3
			local r0 = radius * (0.2 + breakK * 0.4)
			local r1 = radius * (0.5 + breakK * 0.8)

			love.graphics.setColor(0.85, 0.95, 1, (1 - breakK) * 0.75)
			love.graphics.line(cx + math.cos(rayAngle) * r0, cy + math.sin(rayAngle) * r0, cx + math.cos(rayAngle) * r1, cy + math.sin(rayAngle) * r1)
		end
	end

	love.graphics.setLineWidth(savedLineWidth or 1)

	if savedBlendAlpha == nil then
		love.graphics.setBlendMode(savedBlend)
	else
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.setLineStyle("rough")
end

local colorPixelCache = {}

-- 在图集帧里找指定 RGB 的像素(取最右一个), 返回其中心坐标; 结果按 (动画,序号,颜色) 缓存
local function findColorPixel(asset, quad, r, g, b)
	if not asset or not asset.imageData or not quad then
		return nil, nil
	end

	local bounds, anim, index = findQuadBounds(asset, quad)

	if not anim or not index then
		return nil, nil
	end

	if not colorPixelCache[asset] then
		colorPixelCache[asset] = {}
	end

	local cache = colorPixelCache[asset]
	local key = tostring(anim) .. ":" .. tostring(index) .. ":" .. r .. ":" .. g .. ":" .. b
	local cached = cache[key]

	if cached ~= nil then
		if cached == false then
			return nil, nil
		end

		return cached.x, cached.y
	end

	local vx, vy, vw, vh = quad:getViewport()
	local bestX, bestY = nil

	for y = 0, math.max(0, math.floor(vh) - 1) do
		for x = 0, math.max(0, math.floor(vw) - 1) do
			local pr, pg, pb, pa = asset.imageData:getPixel(vx + x, vy + y)

			if pa and pa > 0 then
				local rr = math.floor((pr or 0) * 255 + 0.5)
				local gg = math.floor((pg or 0) * 255 + 0.5)
				local bb = math.floor((pb or 0) * 255 + 0.5)

				if rr == r and gg == g and bb == b and (not bestX or bestX < x) then
					bestY = y
					bestX = x
				end
			end
		end
	end

	if not bestX then
		cache[key] = false

		return nil, nil
	end

	cache[key] = {
		x = bestX + 0.5,
		y = bestY + 0.5
	}

	return cache[key].x, cache[key].y
end

-- 精准射击待发时的准星闪光(attack 第 5~8 帧)
local function drawPrecisionShot(unit, asset, quad, x, y, scaleX, scaleY, ox, oy)
	if not unit or not unit._pendingPrecisionShot or not unit.anim or unit.anim.name ~= "attack" then
		return
	end

	local frame = unit.anim.frame or 1

	if frame < 5 or frame > 8 then
		return
	end

	local pending = unit._pendingPrecisionShot
	local countdown = tonumber(pending and pending.countdown)

	if not countdown then
		return
	end

	local phase = smoothstep((0.54 - clamp(countdown, 0, 0.54)) / 0.54)

	phase = clamp(frame == 5 and phase * 0.45 or frame == 6 and 0.25 + phase * 0.55 or frame == 7 and 0.55 + phase * 0.35 or 1, 0, 1)

	local scaleAvg = math.max(0.8, (math.abs(scaleX or 1) + math.abs(scaleY or 1)) * 0.5)
	local entry = resolveCheckedAsset(unit, asset)
	local markX, markY = findColorPixel(entry, quad, 37, 35, 34)

	if not markX or not markY then
		return
	end

	local cx = x + (markX - (ox or 0)) * (scaleX or 1)
	local cy = y + (markY - (oy or 0)) * (scaleY or 1)
	local coreR = scaleAvg * (0.4 + phase * 0.72)
	local glowR = scaleAvg * (1.8 + phase * 3.8)
	local alpha1 = 0.34 + phase * 0.38
	local sqrt3Half = math.sqrt(3) * 0.5
	local half = 0.5

	love.graphics.setBlendMode("add")
	love.graphics.setColor(1, 0.88, 0.6, 0.1 + phase * 0.16)
	love.graphics.circle("fill", cx, cy, glowR * (0.52 + phase * 0.1))
	love.graphics.setLineStyle("smooth")
	love.graphics.setLineWidth(math.max(1, scaleAvg * 0.85))
	love.graphics.setColor(1, 0.97, 0.82, alpha1 * 0.42)

	local arm = glowR

	love.graphics.line(cx - arm, cy, cx + arm, cy)
	love.graphics.line(cx - arm * half, cy - arm * sqrt3Half, cx + arm * half, cy + arm * sqrt3Half)
	love.graphics.line(cx + arm * half, cy - arm * sqrt3Half, cx - arm * half, cy + arm * sqrt3Half)
	love.graphics.setLineWidth(math.max(1, scaleAvg * 0.28))
	love.graphics.setColor(1, 0.99, 0.92, alpha1)

	local arm2 = glowR * 0.42

	love.graphics.line(cx - arm2, cy, cx + arm2, cy)
	love.graphics.line(cx - arm2 * half, cy - arm2 * sqrt3Half, cx + arm2 * half, cy + arm2 * sqrt3Half)
	love.graphics.line(cx + arm2 * half, cy - arm2 * sqrt3Half, cx - arm2 * half, cy + arm2 * sqrt3Half)
	love.graphics.setColor(1, 0.99, 0.92, 0.78 + phase * 0.18)
	love.graphics.circle("fill", cx, cy, math.max(1, coreR))
	love.graphics.setColor(1, 1, 0.98, 0.7 + phase * 0.16)
	love.graphics.circle("fill", cx, cy, math.max(1, coreR * 0.45))
	love.graphics.setLineStyle("rough")
	love.graphics.setLineWidth(1)
	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1, 1, 1, 1)
end

-- 爆头待发时的准星闪光(attack 第 1~3 帧, 蓝色)
local function drawHeadshot(unit, asset, quad, x, y, scaleX, scaleY, ox, oy)
	if not unit or not unit._pendingHeadshot or not unit.anim or unit.anim.name ~= "attack" then
		return
	end

	local frame = unit.anim.frame or 1

	if frame < 1 or frame > 3 then
		return
	end

	local pending = unit._pendingHeadshot
	local countdown = tonumber(pending and pending.countdown)

	if not countdown then
		return
	end

	local phase = smoothstep((0.4 - clamp(countdown, 0, 0.4)) / 0.4)

	phase = clamp(frame == 1 and phase * 0.5 or frame == 2 and 0.3 + phase * 0.55 or 1, 0, 1)

	local scaleAvg = math.max(0.8, (math.abs(scaleX or 1) + math.abs(scaleY or 1)) * 0.5)
	local entry = resolveCheckedAsset(unit, asset)
	local markX, markY = findColorPixel(entry, quad, 37, 35, 34)

	if not markX or not markY then
		return
	end

	local cx = x + (markX - (ox or 0)) * (scaleX or 1)
	local cy = y + (markY - (oy or 0)) * (scaleY or 1)
	local coreR = scaleAvg * (0.55 + phase * 1.1)
	local glowR = scaleAvg * (2.8 + phase * 6)
	local alpha = 0.14 + phase * 0.22
	local sqrt3Half = math.sqrt(3) * 0.5
	local half = 0.5

	love.graphics.setBlendMode("add")
	love.graphics.setColor(0.2, 0.55, 1, alpha * 0.7)
	love.graphics.circle("fill", cx, cy, glowR * (0.58 + phase * 0.16))
	love.graphics.setColor(0.55, 0.9, 1, alpha)
	love.graphics.circle("fill", cx, cy, coreR * (2.2 + phase * 1.4))
	love.graphics.setLineStyle("smooth")
	love.graphics.setLineWidth(math.max(1, scaleAvg * 0.55))
	love.graphics.setColor(0.7, 0.96, 1, 0.18 + phase * 0.3)
	love.graphics.circle("line", cx, cy, glowR * (0.3 + phase * 0.38))
	love.graphics.setLineWidth(math.max(1, scaleAvg * 1.1))
	love.graphics.setColor(0.5, 0.82, 1, (0.28 + phase * 0.44) * 0.4)

	local arm = glowR

	love.graphics.line(cx - arm, cy, cx + arm, cy)
	love.graphics.line(cx - arm * half, cy - arm * sqrt3Half, cx + arm * half, cy + arm * sqrt3Half)
	love.graphics.line(cx + arm * half, cy - arm * sqrt3Half, cx - arm * half, cy + arm * sqrt3Half)
	love.graphics.setLineWidth(math.max(1, scaleAvg * 0.55))
	love.graphics.setColor(0.75, 0.94, 1, (0.46 + phase * 0.38) * 0.55)

	local arm2 = glowR * 0.62

	love.graphics.line(cx - arm2, cy, cx + arm2, cy)
	love.graphics.line(cx - arm2 * half, cy - arm2 * sqrt3Half, cx + arm2 * half, cy + arm2 * sqrt3Half)
	love.graphics.line(cx + arm2 * half, cy - arm2 * sqrt3Half, cx - arm2 * half, cy + arm2 * sqrt3Half)
	love.graphics.setLineWidth(math.max(1, scaleAvg * 0.3))
	love.graphics.setColor(0.88, 0.98, 1, 0.62 + phase * 0.3)

	local arm3 = glowR * 0.36

	love.graphics.line(cx - arm3, cy, cx + arm3, cy)
	love.graphics.line(cx - arm3 * half, cy - arm3 * sqrt3Half, cx + arm3 * half, cy + arm3 * sqrt3Half)
	love.graphics.line(cx + arm3 * half, cy - arm3 * sqrt3Half, cx - arm3 * half, cy + arm3 * sqrt3Half)
	love.graphics.setColor(0.88, 1, 1, 0.8 + phase * 0.18)
	love.graphics.circle("fill", cx, cy, math.max(1, coreR))
	love.graphics.setColor(1, 1, 1, 0.88 + phase * 0.1)
	love.graphics.circle("fill", cx, cy, math.max(1, coreR * 0.42))
	love.graphics.setColor(0.8, 0.95, 1, 1)
	love.graphics.circle("fill", cx, cy, math.max(1, coreR * 0.18))
	love.graphics.setLineStyle("rough")
	love.graphics.setLineWidth(1)
	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1, 1, 1, 1)
end

-- 血怒冲锋(FrenziedAssault)期间在单位身后绘制的蓝色火焰残影(三段依次出现)
local function drawBloodSurgeGhost(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	local pending = unit and unit._pendingBloodSurge

	if not pending and unit and unit.skill and unit.skill.kind == "FrenziedAssault" and (unit._aspdBuffT or 0) > 0 then
		local buffDur = math.max(0.01, tonumber(unit._aspdBuffDur) or tonumber(unit.skill.dur) or 2)

		pending = {
			totalT = buffDur - math.max(0, tonumber(unit._aspdBuffT) or 0),
			dur = buffDur
		}
	end

	if not pending or not image or not quad then
		return
	end

	local dur = math.max(0.01, tonumber(pending.dur) or 2)
	local segCount = 3
	local segLen = dur / segCount
	local elapsed = clamp(tonumber(pending.totalT) or 0, 0, dur)
	local seg = math.floor(elapsed / segLen)

	if segCount <= seg then
		seg = segCount - 1
	end

	local localT = elapsed - seg * segLen
	local window = math.min(segLen * 0.88, 0.54)

	if localT < 0 or window < localT then
		return
	end

	local k = clamp(localT / window, 0, 1)
	local ease = smoothstep(k)
	local inv = 1 - smoothstep(k)
	local scaleBase = math.max(1, (math.abs(scaleX or 1) + math.abs(scaleY or 1)) * 0.5)
	local height = scaleBase * (2.2 + 5.4 * ease)
	local scaleBoost = 1 + 0.05 * ease
	local vx, vy, vw, vh = quad:getViewport()
	local cx = x + (vw * 0.5 - (ox or 0)) * (scaleX or 1)
	local bottom = y + (vh - (oy or 0)) * (scaleY or 1)
	local shader = getBlueFireShader()

	if not shader then
		return
	end

	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setShader(shader)

	if shader.hasUniform(shader, "u_grayscale") then
		shader.send(shader, "u_grayscale", timeStopGrayAmount(unit))
	end

	applyTimeStopWaveUniforms(shader)
	love.graphics.setColor(1, 1, 1, 1)

	local sway = math.sin(love.timer.getTime() * 7 + seg * 0.9) * scaleBase * 0.35
	local ghostX = cx + sway
	local ghostTop = bottom - height

	shader:send("u_color", {
		0.3,
		0.01,
		0.02,
		(0.18 + 0.05 * (segCount - seg - 1)) * inv
	})
	love.graphics.setBlendMode("alpha")
	love.graphics.draw(image, quad, cx + sway * 0.45, bottom - height * 0.58, rot or 0, (scaleX or 1) * scaleBoost * 0.98, (scaleY or 1) * scaleBoost * 0.98, vw * 0.5, vh)
	shader:send("u_color", {
		0.88,
		0.05,
		0.06,
		(0.22 + 0.05 * inv) * inv
	})

	if savedBlendAlpha == nil then
		love.graphics.setBlendMode("add")
	else
		love.graphics.setBlendMode("add", "alphamultiply")
	end

	love.graphics.draw(image, quad, ghostX, ghostTop, rot or 0, (scaleX or 1) * scaleBoost, (scaleY or 1) * scaleBoost, vw * 0.5, vh)
	love.graphics.setShader()

	if savedBlendAlpha == nil then
		love.graphics.setBlendMode(savedBlend)
	else
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

-- 单位的身体矩形: 优先用碰撞盒, 否则用帧 viewport 按缩放推导
local function unitBodyRect(unit, quad, scaleX, scaleY)
	local absSx = math.abs(scaleX or 1)
	local absSy = math.abs(scaleY or 1)

	if unit._bodyColX and unit._bodyColY and (unit._bodyColW or 0) > 0 and (unit._bodyColH or 0) > 0 then
		return unit._bodyColX + unit._bodyColW * 0.5, unit._bodyColY + unit._bodyColH * 0.5, unit._bodyColW, unit._bodyColH
	end

	local vx, vy, vw, vh = quad:getViewport()

	return unit.x or 0, unit.y or 0, vw * absSx, vh * absSy
end

-- 缩小/放大"噗"的一下: 把单位轮廓光栅化成像素块并绘制消散动画(逐像素扫描实现)
local function drawScalePoof(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if not unit or not unit._shrinkScalePoof or not image or not quad then
		return
	end

	local poof = unit._shrinkScalePoof
	local progress = clamp((tonumber(poof.t) or 0) / math.max(0.01, tonumber(poof.dur) or 0.4), 0, 1)

	if progress >= 1 then
		return
	end

	local bounds = getUnitScalePoofBounds(unit, image, quad)

	if not bounds or (bounds.w or 0) <= 0 or (bounds.h or 0) <= 0 then
		local _, _, vw, vh = quad.getViewport(quad)

		bounds = {
			x = 0,
			y = 0,
			w = vw,
			h = vh
		}
	end

	local bw = math.max(6, math.floor((bounds.w or 0) + 0.5))
	local bh = math.max(6, math.floor((bounds.h or 0) + 0.5))
	local cx = math.floor(math.floor((bounds.x or 0) + 0.5) + bw * 0.5)
	local cy = math.floor(math.floor((bounds.y or 0) + 0.5) + bh * 0.5)
	local visualScale = shrinkImprint and shrinkImprint.getVisualScale(unit) or 1
	local invScale = not (poof.kind == "grow") and visualScale < 0.999 and visualScale > 0.01 and 1 / visualScale or 1
	local halfW = bw * 0.5 * invScale
	local halfH = bh * 0.5 * invScale
	local baseR = math.max(1.8, math.min(bw, bh) * 0.2) * invScale
	local seedBase = (tonumber(unit.id) or tonumber(unit.spawnIndex) or 1) * 37 + 89

	local function hash(n)
		local s = math.sin(seedBase * 12.9898 + (n or 0) * 78.233) * 43758.5453

		return s - math.floor(s)
	end

	local envelope = progress < 0.2 and (progress / 0.2) ^ 0.5 * 1.08 or progress < 0.6 and 1.08 + (progress - 0.2) / 0.4 * 0.1 or 1.18 + (progress - 0.6) / 0.4 * 0.08
	local alpha = smoothstep(clamp(progress / 0.1, 0, 1)) * (progress < 0.42 and 1 or (1 - (progress - 0.42) / 0.58) ^ 1.45)

	if alpha <= 0.001 then
		return
	end

	-- [?] riseY 的确切定义被草稿吞掉, 按首个圆的 cy 表达式推断为同一上升偏移。
	local riseY = -math.floor(bh * invScale * 0.12 * progress ^ 0.75 + 0.5)
	local circles = {
		{
			cx = cx,
			cy = cy + riseY,
			r = baseR * 1.25 * envelope
		}
	}

	for _, off in ipairs({
		{
			-0.22,
			-0.15
		},
		{
			0.22,
			-0.15
		},
		{
			0,
			0.2
		}
	}) do
		circles[#circles + 1] = {
			cx = math.floor(cx + off[1] * halfW * envelope + 0.5),
			cy = math.floor(cy + off[2] * halfH * envelope + riseY + 0.5),
			r = baseR * 0.95 * envelope
		}
	end

	local ringCount = clamp(math.floor((bw + bh) / 5.5 + 0.5), 5, 8)

	for i = 1, ringCount do
		local ang = (i - 1) / ringCount * math.pi * 2 + (hash(i) - 0.5) * 0.25

		circles[#circles + 1] = {
			cx = math.floor(cx + math.cos(ang) * halfW * (0.75 + 0.25 * hash(i + 20)) * (0.5 + 0.35 * envelope) + math.sin(progress * 15 + i * 1.7) * 0.6 + 0.5),
			cy = math.floor(cy + math.sin(ang) * halfH * (0.75 + 0.25 * hash(i + 40)) * (0.5 + 0.35 * envelope) + riseY + math.cos(progress * 13 + i * 1.9) * 0.5 + 0.5),
			r = baseR * (0.75 + 0.25 * hash(i + 60)) * envelope
		}
	end

	local minX, maxX, minY, maxY = 100000, -100000, 100000, -100000
	local grid = {}

	local function markCell(px, py)
		if not grid[py] then
			grid[py] = {}
		end

		if not grid[py][px] then
			grid[py][px] = true

			if px < minX then
				minX = px
			end

			if maxX < px then
				maxX = px
			end

			if py < minY then
				minY = py
			end

			if maxY < py then
				maxY = py
			end
		end
	end

	for _, circle in ipairs(circles) do
		local ccx = circle.cx
		local ccy = circle.cy
		local rInt = math.floor(circle.r + 0.5)

		for dy = -rInt, rInt do
			local py = ccy + dy

			for dx = -rInt, rInt do
				local px = ccx + dx

				-- [?] 边界判定用的是整数半径还是原始半径, 草稿里 slot50 无赋值, 待核对。
				if dx * dx + dy * dy <= rInt * rInt then
					markCell(px, py)
				end
			end
		end
	end

	local bodyColor = {
		1,
		1,
		1,
		alpha * 0.95
	}
	local sparkColor = {
		1,
		0.88,
		0.45,
		alpha
	}

	love.graphics.push("all")
	love.graphics.setShader()
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.translate(x or 0, y or 0)
	love.graphics.rotate(rot or 0)
	love.graphics.scale(scaleX or 1, scaleY or 1)
	love.graphics.translate(-(ox or 0), -(oy or 0))

	if minY <= maxY and minX <= maxX then
		love.graphics.setColor(bodyColor[1], bodyColor[2], bodyColor[3], bodyColor[4])

		for rowY = minY, maxY do
			local rowCells = grid[rowY]

			if rowCells then
				local running = false
				local runStart = nil

				for colX = minX, maxX + 1 do
					if rowCells[colX] and not running then
						running = true
						runStart = colX
					elseif not rowCells[colX] and running then
						running = false

						love.graphics.rectangle("fill", runStart, rowY, colX - runStart, 1)
					end
				end
			end
		end
	end

	local emberAlpha = alpha * math.max(0, 1 - progress * 1.3)

	for i = 1, 3 do
		local ang = hash(i + 110) * math.pi * 2
		local dist = (halfW + halfH) * 0.5 * (0.65 + progress * 1.2)
		local ex = math.floor(cx + math.cos(ang) * dist + 0.5)
		local ey = math.floor(cy + math.sin(ang) * dist + riseY * 1.2 + 0.5)

		if emberAlpha > 0.05 then
			love.graphics.setColor(bodyColor[1], bodyColor[2], bodyColor[3], emberAlpha)
			love.graphics.rectangle("fill", ex, ey, 1, 1)
		end
	end

	local sparkAlpha = clamp(math.sin(progress * math.pi) ^ 1.2, 0, 1) * alpha

	if sparkAlpha > 0.05 then
		for i = 1, 3 do
			local ang = hash(i + 150) * math.pi * 2
			local dist = (halfW + halfH) * 0.5 * (0.45 + progress * 1.45)
			local sx = math.floor(cx + math.cos(ang) * dist + 0.5)
			local sy = math.floor(cy + math.sin(ang) * dist + riseY * 1.3 + 0.5)

			love.graphics.setColor(sparkColor[1], sparkColor[2], sparkColor[3], sparkAlpha * 0.85)
			love.graphics.rectangle("fill", sx - 1, sy, 3, 1)
			love.graphics.rectangle("fill", sx, sy - 1, 1, 3)
			love.graphics.setColor(1, 1, 1, sparkAlpha)
			love.graphics.rectangle("fill", sx, sy, 1, 1)
		end
	end

	love.graphics.pop()
end

-- 单位在屏幕上的包围盒(中心 + 尺寸): 优先 idle 帧 bounds, 其次碰撞盒, 最后 viewport 推导
local function unitScreenBounds(unit, asset, quad, x, y, scaleX, scaleY, ox, oy)
	local vx, vy, vw, vh = quad:getViewport()
	local absSx = math.abs(scaleX or 1)
	local absSy = math.abs(scaleY or 1)
	local entry = resolveCheckedAsset(unit, asset)
	local bounds = entry and entry.bounds and entry.bounds.idle and entry.bounds.idle[1] or unit and unit.bounds and unit.bounds.idle and unit.bounds.idle[1]

	if bounds and (bounds.w or 0) > 0 and (bounds.h or 0) > 0 then
		local bw = bounds.w or vw
		local bh = bounds.h or vh

		return x + ((bounds.x or 0) + bw * 0.5 - (ox or 0)) * scaleX, y + ((bounds.y or 0) + bh * 0.5 - (oy or 0)) * scaleY, bw * absSx, bh * absSy
	end

	if unit and unit._bodyColX and unit._bodyColY and (unit._bodyColW or 0) > 0 and (unit._bodyColH or 0) > 0 then
		return unit._bodyColX + unit._bodyColW * 0.5, unit._bodyColY + unit._bodyColH * 0.5, unit._bodyColW, unit._bodyColH
	end

	return x + (vw * 0.5 - (ox or 0)) * scaleX, y + (vh * 0.5 - (oy or 0)) * scaleY, vw * absSx * 0.45, vh * absSy * 0.5
end

-- 太空骑士灼烧: 热量着色器重绘 + 电弧残影
local function drawSpaceKnightBurn(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if unit and unit._spaceKnightBurn and require("src.ui.effects").space_knight.replaces(unit) then
		return
	end

	local burn = unit and unit._spaceKnightBurn

	if not burn or not image or not quad then
		return
	end

	local heat = clamp(tonumber(burn.u) or 0, 0, 1)

	if heat <= 0.01 then
		return
	end

	local bcx, bcy, bw, bh = unitScreenBounds(unit, image, quad, x, y, scaleX, scaleY, ox, oy)

	bcx = math.floor(bcx)
	bcy = math.floor(bcy)

	local now = love.timer.getTime()
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	-- [?] 朝向缺省式的确切形式待核对(草稿在 == 0 判断处有吞赋值)。
	local facing = unit and unit.facing or scaleX and scaleX < 0 and -1 or 1

	if facing == 0 then
		facing = -1
	end

	local backDir = -facing
	local shader = getShieldHeatShader()

	if shader then
		local vx, vy, vw, vh = quad:getViewport()

		love.graphics.setBlendMode("alpha", "alphamultiply")
		love.graphics.setShader(shader)
		sendUniform(shader, "u_time", now)
		sendUniform(shader, "u_heat", heat)
		sendUniform(shader, "u_flash", clamp(tonumber(burn.flash) or 0, 0, 1) * 0.75)
		sendUniform(shader, "u_dir", facing)
		sendUniform(shader, "u_quadRect", quadRectOf(image, quad))
		sendUniform(shader, "u_frameSize", {
			vw,
			vh
		})
		love.graphics.setColor(1, 1, 1, savedA)
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
		love.graphics.setShader(love.graphics.getShader())
	end

	love.graphics.setBlendMode("add", "alphamultiply")

	local tipX = math.floor(bcx + facing * bw * 0.32)
	local tipY = math.floor(bcy + 1)

	if heat > 0.22 then
		local k = clamp((heat - 0.2) / 0.8, 0, 1)

		for i = 1, 2 do
			love.graphics.setColor(0.22, 0.75, 1, k * (0.42 - i * 0.14))
			love.graphics.draw(image, quad, x + backDir * math.floor(i * 10 * k), y, rot or 0, scaleX, scaleY, ox, oy)
		end

		local flicker = k * (0.9 + 0.1 * math.sin(now * 24))

		love.graphics.setColor(1, 0.92, 0.4, flicker * 0.9)
		love.graphics.rectangle("fill", tipX - 1, tipY - 2, 2, 5)
		love.graphics.setColor(1, 1, 1, flicker)
		love.graphics.rectangle("fill", tipX, tipY - 1, 1, 3)
		love.graphics.setColor(0.35, 0.85, 1, flicker * 0.85)

		local lineEnd = tipX + facing * math.floor(8 * k)

		love.graphics.line(tipX, tipY, lineEnd, tipY)

		local midY = math.floor(bcy + bh * 0.5 + 1)

		for i = 1, 4 do
			local segW = math.floor((8 + i * 6) * k)
			local segX = bcx + backDir * (math.floor(i * 7 * k) + 6)

			love.graphics.setColor(1, 0.95, 0.6, k * (0.85 - i * 0.15))
			love.graphics.rectangle("fill", backDir > 0 and segX or segX - segW, midY - i % 2, segW, 1)
		end
	else
		local k = clamp(heat / 0.2, 0, 1)

		love.graphics.setColor(1, 0.9, 0.35, k * 0.9)
		love.graphics.rectangle("fill", tipX - 1, tipY - 1, 3, 3)
		love.graphics.setColor(1, 1, 1, k)
		love.graphics.rectangle("fill", tipX, tipY, 1, 1)
	end

	if savedBlendAlpha then
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	else
		love.graphics.setBlendMode(savedBlend)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 太空猎手三种蓄力效果的 (蓄力进度, 命中进度)
-- [?] 草稿该函数吞赋值严重(效果表与 t 的来源), 按字段名推断转写, 待清单核对。
local function spaceHunterChargeState(unit)
	if not unit or unit.alive == false or unit.dying then
		return 0, 0
	end

	local charge = 0
	local hit = 0

	for i = 1, 3 do
		local effect = nil

		if i ~= 1 then
			if i == 2 and (unit._suppressiveRound or unit._shatterCannon) then
				effect = unit._suppressiveRound or unit._shatterCannon

				if require("src.ui.effects").space_hunter.replacesSkill(effect) then
					effect = nil
				end
			end
		elseif unit._spaceHunterGravityRange then
			effect = unit._spaceHunterGravityRange

			if require("src.ui.effects").space_hunter.replaces(effect) then
				effect = nil
			end
		end

		local t = tonumber(effect and effect.t) or 0

		if math.max(0, t) > 0 then
			charge = math.max(charge, math.min(smoothstep(clamp(math.max(0, math.max(0.01, tonumber(effect.dur) or t) - t) / 0.22, 0, 1)), smoothstep(clamp(t / 0.45, 0, 1))))
			hit = math.max(hit, clamp((tonumber(effect.hitT) or 0) / 0.34, 0, 1))
		end
	end

	return charge, hit
end

-- 太空猎手蓄力时用太阳着色器重绘单位(强度/闪光来自蓄力状态)
local function drawSpaceHunterSolar(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if not image or not quad then
		return
	end

	local strength, flash = spaceHunterChargeState(unit)

	if strength <= 0.004 then
		return
	end

	local shader = getSolarShader()

	if not shader then
		return
	end

	local vx, vy, vw, vh = quad:getViewport()
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setShader(shader)
	sendUniform(shader, "u_time", love.timer.getTime())
	sendUniform(shader, "u_strength", strength)
	sendUniform(shader, "u_flash", flash * 0.85)
	sendUniform(shader, "u_quadRect", quadRectOf(image, quad))
	sendUniform(shader, "u_frameSize", {
		vw,
		vh
	})
	love.graphics.setColor(1, 1, 1, savedA)
	love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
	love.graphics.setShader(love.graphics.getShader())
	love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 太空猎手蓄力的上升火花 + 命中十字标记
local function drawSpaceHunterSparks(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if not quad then
		return
	end

	local strength, hit = spaceHunterChargeState(unit)

	if strength <= 0.004 then
		return
	end

	local bcx, bcy, bw, bh = unitScreenBounds(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)

	bcx = math.floor(bcx)
	bcy = math.floor(bcy)

	local now = love.timer.getTime()
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local spreadX = math.max(6, math.floor(bw * 0.5 + 2))
	local spreadY = math.max(8, math.floor(bh * 0.5 + 2))

	love.graphics.setBlendMode("add", "alphamultiply")

	local seed = (tonumber(unit.id) or tonumber(unit.spawnIndex) or 1) * 23 + 47

	for i = 1, 4 do
		local rand = math.sin(seed * 11.17 + i * 31.41) * 43758.5453

		rand = rand - math.floor(rand)

		local cycle = (now * (1.6 + rand * 0.8) + rand) % 1
		local px = math.floor(bcx + (rand * 2 - 1) * spreadX * 0.9)
		local py = math.floor(bcy + spreadY - cycle * spreadY * 2)
		local a = strength * math.sin(cycle * math.pi) * 0.85

		love.graphics.setColor(1, 0.94, 0.4, a)
		love.graphics.rectangle("fill", px, py, 2, 2)
		love.graphics.setColor(0.85, 0.45, 0.05, a * 0.5)
		love.graphics.rectangle("fill", px, py + 2, 2, 1)
	end

	if hit > 0.001 then
		love.graphics.setColor(1, 1, 1, hit * 0.95)
		love.graphics.rectangle("fill", bcx - 4, bcy - 1, 9, 3)
		love.graphics.rectangle("fill", bcx - 1, bcy - 4, 3, 9)
	end

	if not savedBlendAlpha then
		love.graphics.setBlendMode(savedBlend)
	else
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- DPS 窗口的持久状态(挂在 ui._dpsWindow 上)
local function getDpsWindow(ui)
	if not ui then
		return nil
	end

	ui._dpsWindow = ui._dpsWindow or {
		pressUntil = 0,
		open = false,
		progress = 0
	}

	return ui._dpsWindow
end

-- DPS 按钮当前应显示的图片(按下/关闭/常态)
local function dpsButtonImage(ui, ctx)
	if not (ctx and ctx.ui) then
		return nil
	end

	local images = ctx.ui
	local window = getDpsWindow(ui)
	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if window and now < (window.pressUntil or 0) then
		if window.pressKind == "close" then
			return images.dpsButtonClosePressed or images.dpsButtonClose or images.dpsButton
		end

		return images.dpsButtonPressed or images.dpsButton
	end

	if window and (window.open == true or (window.progress or 0) > 0.5) then
		return images.dpsButtonClose or images.dpsButton
	end

	return images.dpsButton
end

-- 羁绊窗口的持久状态(挂在 ui._synergyWindow 上)
local function getSynergyWindow(ui)
	if not ui then
		return nil
	end

	ui._synergyWindow = ui._synergyWindow or {
		pressUntil = 0,
		open = false,
		progress = 0
	}

	return ui._synergyWindow
end

-- 羁绊按钮当前应显示的图片
local function synergyButtonImage(ui, ctx)
	if not (ctx and ctx.ui) then
		return nil
	end

	local images = ctx.ui
	local window = getSynergyWindow(ui)
	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if window and now < (window.pressUntil or 0) then
		if window.pressKind == "close" then
			return images.synergyButtonClosePressed or images.synergyButtonClose or images.synergyButton
		end

		return images.synergyButtonPressed or images.synergyButton
	end

	if window and (window.open == true or (window.progress or 0) > 0.5) then
		return images.synergyButtonClose or images.synergyButton
	end

	return images.synergyButton
end

-- 当前战斗 DPS 行数(实时行 / 上次行 / 单位数兜底)
local function countBattleDpsRows(state)
	if state and state.mode == "battle" and state.getCurrentBattleDpsRows then
		local _, rows = state.getCurrentBattleDpsRows(state)

		if type(rows) == "table" then
			return #rows
		end
	end

	local lastRows = state and state._lastBattleDpsRows or state and state.ui and state.ui._lastBattleDpsRows

	if type(lastRows) == "table" then
		return #lastRows
	end

	if state and tonumber(state._lastBattleUnitCount) ~= nil then
		return math.max(0, math.floor(tonumber(state._lastBattleUnitCount)))
	end

	if (state and state.ui and tonumber(state.ui._lastBattleUnitCount)) ~= nil then
		return math.max(0, math.floor(tonumber(state.ui._lastBattleUnitCount)))
	end

	return 0
end

-- 当前战斗的 DPS 行(按当前选项卡过滤后)
local function getBattleDpsRows(state, ui)
	local rows = nil

	if state and state.mode == "battle" and state.getCurrentBattleDpsRows then
		local _, liveRows = state.getCurrentBattleDpsRows(state)

		if type(liveRows) == "table" then
			rows = liveRows
		end
	end

	if type(rows or state and state._lastBattleDpsRows or state and state.ui and state.ui._lastBattleDpsRows) ~= "table" then
		return nil
	end

	return M.dpsTabRows(rows, M.getDpsTab(ui))
end

-- DPS 行的显示序号(条目自身 displayOrder > 单位的 _dpsDisplayOrder > 兜底)
local function dpsDisplayOrder(entry, fallback)
	local unit = entry and (entry.battleUnit or entry)

	return tonumber(entry and entry.displayOrder) or tonumber(unit and unit._dpsDisplayOrder) or fallback
end

-- 按 y 坐标在 DPS 行里命中一行: 返回显示序号, 下标, 行顶 y
local function findDpsRowAt(rows, y, pitch, height)
	for i = #rows, 1, -1 do
		local order = dpsDisplayOrder(rows[i], i)
		local top = (order - 1) * pitch

		if y >= top and y <= top + height then
			return order, i, top
		end
	end

	return nil
end

-- DPS 槽位列表的滚动范围: 返回最大滚动, 当前滚动, 行数
-- [?] 草稿中字体来源(slot4:getHeight())与第二个返回值被吞, 待清单核对。
local function dpsScrollMetrics(ui, rowsOrState, ctx)
	if not getDpsWindow(ui) then
		return 0, 0, 0
	end

	local cfg = ui and ui.dpsWindow and ui.dpsWindow.slotList or {}
	local count = countBattleDpsRows(rowsOrState)
	local state = ui.dpsWindow

	if not ctx or not ctx.ui or not ctx.ui.dpsSlot or count <= 0 then
		state.scroll = 0
		state.scrollTarget = 0

		return 0, 0, count
	end

	local slotImage = ctx.ui.dpsSlot

	local maxScroll = math.max(0, count * slotImage:getHeight() * math.max(1, math.floor(tonumber(cfg.scale or 2) or 2)) + math.max(0, count - 1) * (tonumber(cfg.gap or 4) or 4) - math.max(1, tonumber(cfg.viewH or 156) or 156))

	state.scrollTarget = clamp(tonumber(state.scrollTarget or 0) or 0, 0, maxScroll)
	state.scroll = clamp(tonumber(state.scroll or 0) or 0, 0, maxScroll)

	return maxScroll, state.scroll, count
end

-- DPS 窗口的空列表提示文字
local function drawDpsEmptyText(ui, box)
	if not ui or not box then
		return
	end

	local windowCfg = ui.dpsWindow or {}

	if windowCfg.emptyText == false then
		return
	end

	local cfg = windowCfg.emptyText or {}
	local lang = _G.currentGameLang or "ko"
	local textKey = cfg.textKey or cfg.langKey
	local text = textKey and language.getText(textKey, lang) or nil
	local fallbackText = language.getText("dps_window_empty", lang)

	if lang == "ko" and cfg.text then
		fallbackText = cfg.text
	end

	local shownText = text and text ~= textKey and text or fallbackText

	if tostring(shownText) == "" then
		return
	end

	local font, fontScale, fontColor = getEffectFontInfo(ui)
	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()

	if font then
		love.graphics.setFont(font)
	end

	local color = cfg.color or fontColor or {
		0.82,
		0.84,
		0.86,
		1
	}
	local scale = cfg.scale or fontScale or 1
	local slotList = windowCfg.slotList or {}
	local textX = nil

	if cfg.x == nil then
		textX = (tonumber(slotList.x or 485) or 485) + (tonumber(slotList.wheelW or 150) or 150) * 0.5
	else
		textX = tonumber(cfg.x) or 0
	end

	local currentFont = love.graphics.getFont()
	local textW = currentFont and currentFont:getWidth(shownText) or 0
	local textH = currentFont and currentFont:getHeight() or 10

	love.graphics.setColor(color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1)
	drawWindowMessageFitted(ui, shownText, currentFont, tonumber(scale) or 1, box.x + textX, box.y + (cfg.y ~= nil and (tonumber(cfg.y) or 0) or (tonumber(slotList.y or 48) or 48) + (tonumber(slotList.viewH or 156) or 156) * 0.5), (tonumber(windowCfg.offsetX or 0) or 0) + textX)

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 羁绊窗口的空列表提示文字
local function drawSynergyEmptyText(ui, box)
	if not ui or not box then
		return
	end

	if (ui.synergyWindow and ui.synergyWindow.emptyText or nil) == false then
		return
	end

	local cfg = (ui.synergyWindow or {}).emptyText or {}
	local lang = _G.currentGameLang or "ko"
	local textKey = cfg.textKey or cfg.langKey or "synergy_window_empty"
	local text = language.getText(textKey, lang)
	local fallbackText = language.getText("synergy_window_empty", lang)

	if lang == "ko" and cfg.text then
		fallbackText = cfg.text
	end

	local shownText = text and text ~= textKey and text or fallbackText

	if tostring(shownText) == "" then
		return
	end

	local font, fontScale, fontColor = getEffectFontInfo(ui)
	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()

	if font then
		love.graphics.setFont(font)
	end

	local color = cfg.color or fontColor or {
		0.82,
		0.84,
		0.86,
		1
	}
	local currentFont = love.graphics.getFont()
	local textW = currentFont and currentFont:getWidth(shownText) or 0
	local textH = currentFont and currentFont:getHeight() or 10
	local textX = tonumber(cfg.x or 573) or 573

	love.graphics.setColor(color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1)
	drawWindowMessageFitted(ui, shownText, currentFont, tonumber(cfg.scale or fontScale or 1) or 1, box.x + textX, box.y + (tonumber(cfg.y or 126) or 126), (tonumber(ui.synergyWindow and ui.synergyWindow.offsetX or 0) or 0) + textX)

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 通用滚动条(轨道 + 滑块)
local function drawScrollbar(ui, box, listCfg, scrollState, maxScroll, contentH)
	if not ui or not box or not listCfg then
		return
	end

	scrollState = scrollState or {}

	local viewH = math.max(1, tonumber(listCfg.viewH or 156) or 156)

	contentH = math.max(viewH, tonumber(contentH or viewH) or viewH)

	love.graphics.setColor(listCfg.scrollbarTrackColor or {
		0.1843137254901961,
		0.1607843137254902,
		0.2196078431372549,
		0.9
	})

	local trackX = math.floor(box.x + (tonumber(listCfg.scrollbarX or 622) or 622) + 0.5)
	local trackY = math.floor(box.y + (tonumber(listCfg.scrollbarY or listCfg.y or 52) or 52) + 0.5)
	local trackW = math.max(1, math.floor(tonumber(listCfg.scrollbarW or 2) or 2))
	local trackH = math.max(8, math.floor(tonumber(listCfg.scrollbarH or viewH) or viewH))

	love.graphics.rectangle("fill", trackX, trackY, trackW, trackH)

	if math.max(0, tonumber(maxScroll or 0) or 0) > 0 then
		love.graphics.setColor(listCfg.scrollbarColor or {
			0.45098039215686275,
			0.40784313725490196,
			0.4980392156862745,
			0.95
		})

		local thumbH = math.max(8, math.floor(trackH * math.min(1, viewH / math.max(viewH, contentH)) + 0.5))

		love.graphics.rectangle("fill", trackX, trackY + math.floor((trackH - thumbH) * (scrollState.scroll or 0) / maxScroll + 0.5), trackW, thumbH)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

-- 羁绊窗口的阵营列表(图标 + 计数 + 阶梯进度条, 带滚动裁剪)
local function drawSynergyFactionList(ui, box, ctx)
	if not ui or not box then
		return
	end

	if (ui.synergyWindow and ui.synergyWindow.factionList or nil) == false then
		return
	end

	local cfg = (ui.synergyWindow or {}).factionList or {}

	ctx = ctx or {}

	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local savedLineWidth = love.graphics.getLineWidth and love.graphics.getLineWidth() or 1
	-- [?] 列表字体来源待核对(草稿 slot10 无赋值), 暂用特效字体信息的第一返回值。
	local listFont = getEffectFontInfo(ui)

	if getSynergyWindow(ui) then
		love.graphics.setFont(listFont)
	end

	local listTop = math.floor(box.y + (tonumber(cfg.y or 52) or 52) + 0.5)
	local rowGap = tonumber(cfg.rowGap or 27) or 27
	local ids = M.getVisibleSynergyFactionIds(ctx)
	local metricsTop, metricsViewH, maxScroll = M.synergyListMetrics(cfg, #ids)
	local listBottom = box.y + metricsTop + metricsViewH
	local scrollState = getSynergyWindow(ui)

	scrollState.scrollTarget = clamp(tonumber(scrollState.scrollTarget or 0) or 0, 0, maxScroll)
	scrollState.scroll = clamp((scrollState.scroll or 0) + (scrollState.scrollTarget - (scrollState.scroll or 0)) * math.min(1, (love.timer and love.timer.getDelta and love.timer.getDelta() or 0) * 14), 0, maxScroll)

	local savedScissorX, savedScissorY, savedScissorW, savedScissorH = nil

	if maxScroll > 0 then
		savedScissorX, savedScissorY, savedScissorW, savedScissorH = love.graphics.getScissor()

		local x1, y1 = love.graphics.transformPoint(box.x, metricsTop)
		local x2, y2 = love.graphics.transformPoint(box.x + (tonumber(box.w) or 640), listBottom)

		love.graphics.intersectScissor(math.floor(math.min(x1, x2) + 0.5), math.floor(math.min(y1, y2) + 0.5), math.max(1, math.floor(math.abs(x2 - x1) + 0.5)), math.max(1, math.floor(math.abs(y2 - y1) + 0.5)))
	end

	local scale = tonumber(cfg.scale or 1) or 1
	local baseX = tonumber(cfg.x or 0) or 0
	local iconX = math.floor(box.x + baseX + (tonumber(cfg.iconX or 513) or 513) + 0.5)
	local iconScale = math.max(0.25, tonumber(cfg.iconScale or 1) or 1)
	local iconOffsetY = tonumber(cfg.iconOffsetY or 0) or 0
	local countX = math.floor(box.x + baseX + (tonumber(cfg.countX or 552) or 552) + 0.5)
	local barX = math.floor(box.x + baseX + (tonumber(cfg.barX or 564) or 564) + 0.5)
	local barW = math.max(8, math.floor(tonumber(cfg.barW or 76) or 76))
	local barH = math.max(1, math.floor(tonumber(cfg.barH or 3) or 3))
	local barOffsetY = tonumber(cfg.barOffsetY or 0) or 0
	local countColor = cfg.countColor or {
		1,
		1,
		1,
		1
	}
	-- [?] fillColor/previewColor 的缺省值待核对。
	local fillColor = cfg.fillColor
	local previewColor = cfg.previewColor
	local bgColor = cfg.bgColor or {
		0.16,
		0.12,
		0.03,
		0.85
	}
	local gridColor = cfg.gridColor or {
		0.12,
		0.09,
		0.02,
		0.55
	}
	local cellTintColor = cfg.cellTintColor
	local panelBloom = ui.imprintPanel and ui.imprintPanel.promotionBar or {}
	local panelBloomCfg = type(panelBloom.bloom) == "table" and panelBloom.bloom or {}
	local bloomCfg = type(cfg.bloom) == "table" and cfg.bloom or {}
	local bloom = {
		enabled = bloomCfg.enabled == nil and panelBloomCfg.enabled or bloomCfg.enabled,
		color = bloomCfg.color or (cfg.previewColor or (cfg.fillColor or {
			0.89,
			0.776,
			0.353,
			1
		})),
		alpha = bloomCfg.alpha or panelBloomCfg.alpha,
		pulseAmp = bloomCfg.pulseAmp or panelBloomCfg.pulseAmp,
		pulseHz = bloomCfg.pulseHz or panelBloomCfg.pulseHz,
		expand = bloomCfg.expand or panelBloomCfg.expand,
		layers = bloomCfg.layers or panelBloomCfg.layers,
		softness = bloomCfg.softness or panelBloomCfg.softness
	}
	local currentFont = love.graphics.getFont()
	local fontH = currentFont and currentFont:getHeight() or 10

	for i, factionId in ipairs(ids) do
		local count = math.max(0, math.floor(tonumber(ctx[factionId]) or 0))
		local rowY = math.floor(listTop + (i - 1) * rowGap - scrollState.scroll + 0.5)
		local barY = math.floor(rowY + fontH * scale * 0.5 - barH * 0.5 + barOffsetY + 0.5)
		local textY = rowY

		if synergyIconCache[factionId] == nil then
			local loaded = nil
			local path = faction.getIconPath(factionId)

			if path then
				local ok, img = pcall(love.graphics.newImage, path)

				if ok then
					loaded = img
				end
			end

			if loaded then
				loaded.setFilter(loaded, "nearest", "nearest")
			end

			synergyIconCache[factionId] = loaded or false
		end

		local icon = synergyIconCache[factionId]
		local hoverPad = tonumber(cfg.iconHoverPad or 2) or 2
		local mouseX = ui.tooltip and ui.tooltip.mouseX or -9999
		local mouseY = ui.tooltip and ui.tooltip.mouseY or -9999

		if mouseY < metricsTop or listBottom < mouseY then
			mouseY = -9999
			mouseX = -9999
		end

		local hoverRect = nil
		local hovering = false

		if icon then
			hoverRect = M.getSynergyFactionIconHoverRect(iconX, rowY, icon.getWidth(icon), icon.getHeight(icon), iconScale, iconOffsetY, hoverPad)
			hovering = M.updateSynergyFactionHover(ui, factionId, hoverRect, mouseX, mouseY, count)

			if Controller and Controller.mark and not ui._synergyFactionHoverDisabled and metricsTop <= rowY and rowY <= listBottom then
				Controller.mark("hud", "synergy_" .. tostring(factionId), hoverRect.x, hoverRect.y, hoverRect.w, hoverRect.h)
			end
		end

		if icon then
			local iconW = icon.getWidth(icon)
			local iconH = icon.getHeight(icon)
			local drawY = hoverRect.drawY

			if cfg.iconOutline ~= false then
				local shader = getOutlineShader()

				if shader then
					shader:send("texelStep", {
						1 / math.max(1, iconW),
						1 / math.max(1, iconH)
					})
					shader:send("outlineColor", cfg.iconOutlineColor or {
						0.08235294117647059,
						0.08235294117647059,
						0.10980392156862745,
						1
					})
					shader:send("threshold", tonumber(cfg.iconOutlineThreshold or 0.05) or 0.05)
					shader:send("radiusPx", tonumber(cfg.iconOutlineRadiusPx or 1) or 1)
					love.graphics.setShader(shader)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(icon, iconX, drawY, 0, iconScale, iconScale)
					love.graphics.setShader()
				end
			end

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(icon, iconX, drawY, 0, iconScale, iconScale)

			if hovering then
				local blendMode, blendAlpha = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add", "alphamultiply")
				love.graphics.setColor(1, 1, 1, tonumber(cfg.iconHoverBrightAlpha or 0.22) or 0.22)
				love.graphics.draw(icon, iconX, drawY, 0, iconScale, iconScale)
				love.graphics.setBlendMode(blendMode or "alpha", blendAlpha or "alphamultiply")
			end
		end

		love.graphics.setColor(countColor[1] or 1, countColor[2] or 1, countColor[3] or 1, countColor[4] or 1)
		love.graphics.print(M.getSynergyFactionCountText(count, factionId), countX, textY, 0, scale, scale)

		local tierProgress, tierCur, tierSteps = faction.getTierProgress(factionId, count)

		progressBar.draw({
			x = barX,
			y = barY,
			w = barW,
			h = barH,
			progress = tierProgress,
			bloomProgress = clamp(tierCur / math.max(1, tierSteps), 0, 1),
			fillColor = fillColor,
			previewColor = previewColor,
			bgColor = bgColor,
			gridColor = gridColor,
			cellTintColor = cellTintColor,
			bloom = bloom,
			steps = tierSteps,
			alphaMul = tonumber(cfg.alpha or 1) or 1,
			scale = tonumber(cfg.effectScale or ui.scale or 1) or 1
		})
	end

	if maxScroll > 0 then
		love.graphics.setScissor(savedScissorX, savedScissorY, savedScissorW, savedScissorH)
		drawScrollbar(ui, box, cfg, scrollState, maxScroll, metricsViewH + maxScroll)
	end

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setLineWidth(savedLineWidth)
	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

local function pointInRect(x, y, rect)
	return rect and rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

-- 通用小提示框(标题 + 多行说明, 自动翻转/钳制位置)
local function drawTooltipText(ui, tip)
	if not ui or not tip or not tip.text then
		return
	end

	if tip.columns then
		return M.drawDpsHealTip(ui, tip)
	end

	local font = ui.tooltip and ui.tooltip.font or ui.font

	if not font then
		return
	end

	local mx = tonumber(tip.mx or 0) or 0
	local my = tonumber(tip.my or 0) or 0
	local text = tip.text

	if tostring(text or "") == "" then
		return
	end

	local lines = type(tip.lines) == "table" and tip.lines or {}
	local padX = 4
	local padY = 4
	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()

	love.graphics.setFont(font)

	local textW = font:getWidth(text)

	for _, line in ipairs(lines) do
		textW = math.max(textW, font.getWidth(font, line))
	end

	local linePitch = font:getHeight() + 1 + 4
	local boxW = math.floor(textW + padX * 2 + 0.5)
	local boxH = math.floor(font:getHeight() + linePitch * #lines + padX * 2 + 0.5)
	local boxX = math.floor(mx + padY + 0.5)
	local boxY = math.floor(my - boxH - padY + 0.5)
	local virtualW = ui.virtual and ui.virtual.W or 640
	local virtualH = ui.virtual and ui.virtual.H or 360

	if virtualW < math.floor(mx + padY + 0.5) + math.floor(textW + padX * 2 + 0.5) then
		boxX = math.floor(mx - boxW - padY + 0.5)
	end

	if boxY < 0 then
		boxY = math.floor(my + padY + 0.5)
	end

	boxX = clamp(boxX, 0, math.max(0, virtualW - boxW))
	boxY = clamp(boxY, 0, math.max(0, virtualH - boxH))

	if not ui.tooltip or not ui.tooltip.drawPixelRoundedRect then
		love.graphics.setColor(0, 0, 0, 0.95)
		love.graphics.rectangle("fill", boxX, boxY, boxW, boxH)
	else
		ui.tooltip:drawPixelRoundedRect(boxX, boxY, boxW, boxH, {
			0,
			0,
			0,
			0.95
		}, nil)
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.print(text, boxX + padX, boxY + padX - 1)
	love.graphics.setColor(0.88, 0.82, 0.73, 1)

	for i, line in ipairs(lines) do
		love.graphics.print(line, boxX + padX, boxY + padX - 1 + linePitch * i)
	end

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- DPS 槽位列表: 游戏结束时直接绘制, 否则先渲染到离屏画布再贴上
-- [?] 个别寄存器级细节(悬停描边图来源、行年级着色目标)按草稿语义推断, 待清单核对。
local function drawDpsSlotList(ui, box, ctx, state)
	if not ui or not box or not ctx or not ctx.ui then
		return
	end

	local slotImage = ctx.ui.dpsSlot

	if not getDpsWindow(ui) then
		return
	end

	local scrollState = ui.dpsWindow
	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local rows = getBattleDpsRows(state, ui)

	M.updateDpsRowAnimations(ui, rows, state, love.timer and love.timer.getDelta and love.timer.getDelta() or 0)

	if (rows and #rows or countBattleDpsRows(state)) <= 0 then
		scrollState.scroll = 0
		scrollState.scrollTarget = 0

		drawScrollbar(ui, box, cfg, scrollState, 0, math.max(1, tonumber(cfg.viewH or 156) or 156))

		ui._dpsEmptyOverlayVisible = true

		local emptyCfg = ui.dpsWindow and ui.dpsWindow.emptyText

		if not ui.dpsWindow or not emptyCfg or emptyCfg.highRes ~= false then
			ui._dpsEmptyOverlayPanelRect = box
		else
			drawDpsEmptyText(ui, box)
		end

		return
	end

	ui._dpsEmptyOverlayVisible = false
	ui._dpsEmptyOverlayPanelRect = nil

	if not slotImage then
		return
	end

	local scale = math.max(1, math.floor(tonumber(cfg.scale or 2) or 2))
	local frameW = slotImage:getWidth()
	local frameH = slotImage:getHeight()
	local gap = tonumber(cfg.gap or 4) or 4
	local viewH = math.max(1, tonumber(cfg.viewH or 156) or 156)
	local maxScroll = dpsScrollMetrics(ui, state, ctx)

	scrollState.scroll = (scrollState.scroll or 0) + ((scrollState.scrollTarget or 0) - (scrollState.scroll or 0)) * math.min(1, (love.timer and love.timer.getDelta and love.timer.getDelta() or 0) * 14)
	scrollState.scroll = clamp(scrollState.scroll or 0, 0, maxScroll)

	if M.dpsListOffstage(ui, box, state) then
		love.graphics.setColor(1, 1, 1, 1)

		return
	end

	local listX = math.floor(box.x + (tonumber(cfg.x or 476) or 476) + 0.5)
	local listY = math.floor(box.y + (tonumber(cfg.y or 52) or 52) + 0.5)
	local barX = tonumber(cfg.damageBarX or 40) or 40
	local barW = math.max(1, tonumber(cfg.damageBarW or 92) or 92)
	local barH = math.max(2, tonumber(cfg.damageBarH or 5) or 5)
	local barOffsetY = tonumber(cfg.damageBarOffsetY or 15) or 15
	local shadowBottomPx = math.max(0, math.floor(tonumber(cfg.damageBarShadowBottomPx or 1) or 1))
	local shadowLeftPx = math.max(0, math.floor(tonumber(cfg.damageBarShadowLeftPx or 2) or 2))
	local damageTextOffsetX = tonumber(cfg.damageTextOffsetX or 0) or 0
	local damageTextOffsetY = tonumber(cfg.damageTextOffsetY or 2) or 2
	local portraitX = tonumber(cfg.portraitX or 3) or 3
	local portraitY = tonumber(cfg.portraitY or 3) or 3
	local portraitScale = math.max(1, math.floor(tonumber(cfg.portraitScale or 1) or 1))
	local hoverIndex = tonumber(ui._dpsHoverRowIndex or 0) or 0
	local maxDamage = 0
	local rowCount = #rows

	if rows then
		for _, row in ipairs(rows) do
			maxDamage = math.max(maxDamage, tonumber(row and row.damage or 0) or 0)
		end
	end

	if state and state.gameOver == true then
		love.graphics.push("all")

		local font = getSLineFont(ui)

		if font then
			love.graphics.setFont(font)
		end

		local sx1, sy1 = love.graphics.transformPoint(listX, listY)
		local sx2, sy2 = love.graphics.transformPoint(listX + math.max(1, math.floor(math.max(frameW * scale, barX + barW + 28) + 0.5)), listY + viewH)
		local scissorY = math.floor(math.min(sy1, sy2) + 0.5)

		love.graphics.intersectScissor(math.floor(math.min(sx1, sx2) + 0.5), scissorY, math.max(1, math.floor(math.abs(sx2 - sx1) + 0.5)), math.max(1, math.floor(math.abs(sy2 - sy1) + 0.5)))

		for i = 1, rowCount do
			local row = rows and rows[i]
			local rowTop = math.floor((dpsDisplayOrder(row, i) - 1) * (frameH * scale + gap) - (scrollState.scroll or 0) + 0.5)

			if rowTop + frameH * scale >= 0 and rowTop <= viewH then
				love.graphics.setShader()
				love.graphics.setColor(1, 1, 1, 1)

				if row and i == hoverIndex then
					local outlineColor = cfg.hoverOutlineColor or ui and ui.dpsButton and ui.dpsButton.outlineColor or {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					}

					love.graphics.setColor(outlineColor[1] or 1, outlineColor[2] or 1, outlineColor[3] or 1, outlineColor[4] or 1)
					love.graphics.draw(hoverOutlineImage(cfg.hoverOutlineRadiusPx or ui and ui.dpsButton and ui.dpsButton.outlineRadiusPx or 1) or slotImage, listX, listY + rowTop, 0, scale, scale)
					love.graphics.setColor(1, 1, 1, 1)
				end

				local portrait = row and M.dpsPortraitImage(ctx, state, row)

				if row and portrait then
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(portrait, listX + portraitX, listY + rowTop + portraitY, 0, portraitScale, portraitScale)
				end

				-- [?] uv12 按 gradeKeyOf 推断(行条目的年级键), uv13 = applyGradePalette。
				if row and applyGradePalette(ui, gradeKeyOf(row)) then
					love.graphics.draw(slotImage, listX, listY + rowTop, 0, scale, scale)
					love.graphics.setShader()
				else
					love.graphics.draw(slotImage, listX, listY + rowTop, 0, scale, scale)
				end

				if row then
					local damage = math.max(0, math.floor((tonumber(row.displayDamage or row.damage or 0) or 0) + 0.5))
					local barPx = math.floor(barW * (row.displayBar or maxDamage > 0 and clamp(damage / maxDamage, 0, 1) or 0) + 0.5)
					local skillBarPx = math.min(barPx, math.floor(barW * (row.displaySkillBar or maxDamage > 0 and clamp(math.min(math.max(0, math.floor((tonumber(row.displaySkillDamage or row.skillDamage or 0) or 0) + 0.5)), damage) / maxDamage, 0, 1) or 0) + 0.5))
					local absBarX = listX + barX
					local absBarY = listY + rowTop + barOffsetY
					local leftCap = math.min(shadowLeftPx, barPx)

					love.graphics.setColor(0.14, 0.11, 0.16, 0.72)
					love.graphics.rectangle("fill", absBarX, absBarY, barW, math.max(barH, barH + shadowBottomPx))

					if barPx > 0 then
						local colorMain, colorShade, colorSkill = M.dpsBarColors(cfg, row)

						love.graphics.setColor(colorShade)

						if shadowBottomPx > 0 then
							love.graphics.rectangle("fill", absBarX, absBarY + barH, barPx, shadowBottomPx)
						end

						if leftCap > 0 then
							love.graphics.rectangle("fill", absBarX, absBarY, leftCap, barH)
						end

						love.graphics.setColor(colorMain)
						love.graphics.rectangle("fill", absBarX + leftCap, absBarY, math.max(0, barPx - leftCap), barH)

						if skillBarPx > 0 then
							local skillX = absBarX + math.max(0, barPx - skillBarPx)

							love.graphics.setColor(colorSkill[1] * 0.48, colorSkill[2] * 0.48, colorSkill[3] * 0.48, colorSkill[4] or 1)

							if shadowBottomPx > 0 then
								love.graphics.rectangle("fill", skillX, absBarY + barH, skillBarPx, shadowBottomPx)
							end

							love.graphics.setColor(colorSkill[1], colorSkill[2], colorSkill[3], colorSkill[4])
							love.graphics.rectangle("fill", skillX, absBarY, skillBarPx, barH)
						end

						M.drawDpsItemShare(cfg, row, maxDamage, absBarX, absBarY, barW, barH, shadowBottomPx, barPx, skillBarPx)
					end

					local damageText = tostring(damage)
					local currentFont = love.graphics.getFont()

					love.graphics.setColor(0.88, 0.82, 0.73, 0.95)
					love.graphics.print(damageText, math.floor(absBarX + (barW - (currentFont and currentFont:getWidth(damageText) or 0)) * 0.5 + damageTextOffsetX + 0.5), math.floor(listY + rowTop + damageTextOffsetY + 0.5))
				end

				love.graphics.setShader()
				love.graphics.setColor(1, 1, 1, 1)
			end
		end

		love.graphics.pop()
		drawScrollbar(ui, box, cfg, scrollState, maxScroll, viewH + maxScroll)

		return
	end

	local canvasW = math.max(1, math.floor(math.max(frameW * scale, barX + barW + 28) + 0.5))
	local canvasH = math.max(1, math.ceil(viewH))

	if not dpsListCanvas or dpsListCanvas:getWidth() < canvasW or dpsListCanvas:getHeight() < canvasH then
		local ok, canvas = pcall(love.graphics.newCanvas, canvasW, canvasH)

		if not ok or not canvas then
			return
		end

		canvas.setFilter(canvas, "nearest", "nearest")

		if dpsListCanvas then
			pcall(dpsListCanvas.release, dpsListCanvas)
		end

		dpsListCanvas = canvas
	end

	love.graphics.push("all")
	love.graphics.setCanvas(dpsListCanvas)
	love.graphics.origin()
	love.graphics.setScissor()
	love.graphics.setStencilTest()
	love.graphics.setShader()
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.setColor(1, 1, 1, 1)

	local font = getSLineFont(ui)

	if font then
		love.graphics.setFont(font)
	end

	for i = 1, rowCount do
		local row = rows and rows[i]
		local rowTop = math.floor((dpsDisplayOrder(row, i) - 1) * (frameH * scale + gap) - (scrollState.scroll or 0) + 0.5)

		if rowTop + frameH * scale >= 0 and rowTop <= viewH then
			if row and i == hoverIndex then
				local outlineColor = cfg.hoverOutlineColor or ui and ui.dpsButton and ui.dpsButton.outlineColor or {
					0.9294117647058824,
					0.9019607843137255,
					0.9529411764705882,
					1
				}

				love.graphics.setShader()
				love.graphics.setColor(outlineColor[1] or 1, outlineColor[2] or 1, outlineColor[3] or 1, outlineColor[4] or 1)
				love.graphics.draw(hoverOutlineImage(cfg.hoverOutlineRadiusPx or ui and ui.dpsButton and ui.dpsButton.outlineRadiusPx or 1) or slotImage, 0, rowTop, 0, scale, scale)
				love.graphics.setColor(1, 1, 1, 1)
			end

			local portrait = row and M.dpsPortraitImage(ctx, state, row)

			if row and portrait then
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(portrait, portraitX, rowTop + portraitY, 0, portraitScale, portraitScale)
			end

			if not row or not applyGradePalette(ui, gradeKeyOf(row)) then
				love.graphics.draw(slotImage, 0, rowTop, 0, scale, scale)
			else
				love.graphics.draw(slotImage, 0, rowTop, 0, scale, scale)
				love.graphics.setShader()
			end

			if row then
				local damage = math.max(0, math.floor((tonumber(row.displayDamage or row.damage or 0) or 0) + 0.5))
				local barPx = math.floor(barW * (row.displayBar or maxDamage > 0 and clamp(damage / maxDamage, 0, 1) or 0) + 0.5)
				local skillBarPx = math.min(barPx, math.floor(barW * (row.displaySkillBar or maxDamage > 0 and clamp(math.min(math.max(0, math.floor((tonumber(row.displaySkillDamage or row.skillDamage or 0) or 0) + 0.5)), damage) / maxDamage, 0, 1) or 0) + 0.5))
				local absBarY = rowTop + barOffsetY
				local leftCap = math.min(shadowLeftPx, barPx)

				love.graphics.setColor(0.14, 0.11, 0.16, 0.72)
				love.graphics.rectangle("fill", barX, absBarY, barW, math.max(barH, barH + shadowBottomPx))

				if barPx > 0 then
					local colorMain, colorShade, colorSkill = M.dpsBarColors(cfg, row)

					love.graphics.setColor(colorShade)

					if shadowBottomPx > 0 then
						love.graphics.rectangle("fill", barX, absBarY + barH, barPx, shadowBottomPx)
					end

					if leftCap > 0 then
						love.graphics.rectangle("fill", barX, absBarY, leftCap, barH)
					end

					love.graphics.setColor(colorMain)
					love.graphics.rectangle("fill", barX + leftCap, absBarY, math.max(0, barPx - leftCap), barH)

					if skillBarPx > 0 then
						local skillX = barX + math.max(0, barPx - skillBarPx)

						love.graphics.setColor((colorSkill[1] or 0.2901960784313726) * 0.48, (colorSkill[2] or 0.5607843137254902) * 0.48, (colorSkill[3] or 0.9058823529411765) * 0.48, colorSkill[4] or 1)

						if shadowBottomPx > 0 then
							love.graphics.rectangle("fill", skillX, absBarY + barH, skillBarPx, shadowBottomPx)
						end

						love.graphics.setColor(colorSkill[1] or 0.2901960784313726, colorSkill[2] or 0.5607843137254902, colorSkill[3] or 0.9058823529411765, colorSkill[4] or 1)
						love.graphics.rectangle("fill", skillX, absBarY, skillBarPx, barH)
					end

					M.drawDpsItemShare(cfg, row, maxDamage, barX, absBarY, barW, barH, shadowBottomPx, barPx, skillBarPx)
				end

				local damageText = tostring(damage)
				local currentFont = love.graphics.getFont()

				love.graphics.setColor(0.88, 0.82, 0.73, 0.95)
				love.graphics.print(damageText, math.floor(barX + (barW - (currentFont and currentFont:getWidth(damageText) or 0)) * 0.5 + damageTextOffsetX + 0.5), math.floor(rowTop + damageTextOffsetY + 0.5))
				love.graphics.setColor(1, 1, 1, 1)
			end
		end
	end

	love.graphics.pop()

	local canvasFullW = dpsListCanvas:getWidth()
	local canvasFullH = dpsListCanvas:getHeight()

	if dpsListQuad then
		dpsListQuad:setViewport(0, 0, canvasW, canvasH, canvasFullW, canvasFullH)
	else
		dpsListQuad = love.graphics.newQuad(0, 0, canvasW, canvasH, canvasFullW, canvasFullH)
	end

	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha", "premultiplied")
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(dpsListCanvas, dpsListQuad, listX, listY)
	love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	drawScrollbar(ui, box, cfg, scrollState, maxScroll, viewH + maxScroll)
end

-- DPS 窗口标题(带选项卡标题列表, 供 fitted 绘制)
local function drawDpsWindowTitle(ui, box, ctx)
	if not ui or not box then
		return
	end

	local cfg = (ui.dpsWindow or {}).title

	if cfg == false then
		return
	end

	cfg = cfg or {}

	local battlefield = ctx or rawget(_G, "battlefield")

	if M.dpsWindowTitleText(ui, battlefield, M.getDpsTab(ui)) == "" then
		return
	end

	local titleText = M.dpsWindowTitleText(ui, battlefield, M.getDpsTab(ui))
	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local font = getSLineFont(ui)

	if font then
		love.graphics.setFont(font)
	end

	local scale = tonumber(cfg.scale or 1.5) or 1.5
	local titleX = math.floor(box.x + (tonumber(cfg.x or 510) or 510) + 0.5)
	local titleY = math.floor(box.y + (tonumber(cfg.y or 26) or 26) + 0.5)
	local color = cfg.color or {
		1,
		0.9,
		0.5,
		1
	}

	love.graphics.setColor(color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1)

	local offsetX = (tonumber(ui.dpsWindow and ui.dpsWindow.offsetX or 0) or 0) + (tonumber(cfg.x or 510) or 510)
	local tabTitles = {}

	for _, tab in ipairs(M.DPS_TABS) do
		tabTitles[#tabTitles + 1] = M.dpsWindowTitleText(ui, battlefield, tab.id)
	end

	M.drawWindowTitleFitted(ui, titleText, font, scale, titleX, titleY, offsetX, {
		y = box.y + (tonumber(cfg.barY or 16) or 16),
		h = tonumber(cfg.barH or 24) or 24
	}, tabTitles)

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 羁绊窗口标题
local function drawSynergyWindowTitle(ui, box)
	if not ui or not box then
		return
	end

	local cfg = (ui.synergyWindow or {}).title

	if cfg == false then
		return
	end

	cfg = cfg or {}

	local lang = _G.currentGameLang or "ko"
	local textKey = cfg.textKey or cfg.langKey or "synergy_window_title"
	local text = language.getText(textKey, lang)
	local fallbackText = language.getText("synergy_window_title", lang)

	if lang == "ko" and cfg.text then
		fallbackText = cfg.text
	end

	local shownText = text and text ~= textKey and text or fallbackText

	if tostring(shownText) == "" then
		return
	end

	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local font = getSLineFont(ui)

	if font then
		love.graphics.setFont(font)
	end

	local color = cfg.color or {
		1,
		0.9,
		0.5,
		1
	}

	love.graphics.setColor(color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1)
	M.drawWindowTitleFitted(ui, shownText, font, tonumber(cfg.scale or 1.5) or 1.5, math.floor(box.x + (tonumber(cfg.x or 510) or 510) + 0.5), math.floor(box.y + (tonumber(cfg.y or 19) or 19) + 0.5), (tonumber(ui.synergyWindow and ui.synergyWindow.offsetX or 0) or 0) + (tonumber(cfg.x or 510) or 510), {
		y = box.y + (tonumber(cfg.barY or 16) or 16),
		h = tonumber(cfg.barH or 24) or 24
	})

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 沙盒模式下 DPS 窗口是否已完全打开
local function dpsWindowSandboxOpen(ui, ctx)
	if not ui or not ctx or ctx.sandboxMode ~= true then
		return false
	end

	local window = getDpsWindow(ui)

	return window and window.open == true and (window.progress or 0) >= 0.98
end

-- DPS 滚动调参编辑器的持久状态
local function getDpsScrollEditor(ui)
	if not ui then
		return nil
	end

	ui._dpsScrollEditor = ui._dpsScrollEditor or {
		active = false,
		savedUntil = 0
	}

	return ui._dpsScrollEditor
end

-- 调参编辑器的三个矩形(列表框 / 调整按钮 / 保存按钮)
local function dpsScrollEditorLayout(ui, box)
	if not ui or not box then
		return nil
	end

	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local listX = math.floor(box.x + (tonumber(cfg.x or 476) or 476) + 0.5)
	local listY = math.floor(box.y + (tonumber(cfg.y or 52) or 52) + 0.5)
	local listW = math.max(24, math.floor(tonumber(cfg.wheelW or 150) or 150))
	local listH = math.max(24, math.floor(tonumber(cfg.viewH or 156) or 156))
	local btnW = 64
	local btnH = 16
	local btnX = math.floor(listX + math.max(0, (listW - btnW) * 0.5) + 0.5)
	local btnY = math.floor(listY + listH + 10 + 0.5)

	return {
		box = {
			x = listX,
			y = listY,
			w = listW,
			h = listH
		},
		adjust = {
			x = btnX,
			y = btnY,
			w = btnW,
			h = btnH
		},
		save = {
			x = btnX,
			y = btnY + 20,
			w = btnW,
			h = btnH
		}
	}
end

local function pointInRect2(x, y, rect)
	return rect and x and y and rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

-- 编辑器的小按钮(底色随 active 变化)
local function drawEditorButton(rect, text, active)
	if not rect then
		return
	end

	if not active then
		love.graphics.setColor(0.18, 0.15, 0.2, 0.88)
	else
		love.graphics.setColor(0.24, 0.34, 0.26, 0.92)
	end

	love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
	love.graphics.setColor(0.72, 0.66, 0.74, 0.95)
	love.graphics.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1)
	love.graphics.setColor(0.88, 0.84, 0.76, 1)

	local font = love.graphics.getFont()

	love.graphics.print(text, math.floor(rect.x + (rect.w - (font and font:getWidth(text) or 0)) * 0.5), math.floor(rect.y + (rect.h - (font and font:getHeight() or 10)) * 0.5 - 1))
	love.graphics.setColor(1, 1, 1, 1)
end

-- 把 DPS 滚动调参结果写回文件
local function saveDpsScrollTuning(ui)
	if not ui or not ui.dpsWindow or not ui.dpsWindow.slotList then
		return false
	end

	local filesystem = love.filesystem

	if not love or not filesystem or not filesystem.write then
		return false
	end

	local cfg = ui.dpsWindow.slotList

	local function num(value)
		return tonumber(value or 0) or 0
	end

	return filesystem.write("dps_scroll_tuning.lua", string.format([[
return {
  slotList = {
    x = %.3f,
    y = %.3f,
    viewH = %.3f,
    wheelW = %.3f,
    scrollbarX = %.3f,
    scrollbarY = %.3f,
    scrollbarH = %.3f,
  },
}
]], num(cfg.x), num(cfg.y), num(cfg.viewH), num(cfg.wheelW), num(cfg.scrollbarX), num(cfg.scrollbarY), num(cfg.scrollbarH))) == true
end

-- 把编辑器里拖出的新列表框写回 slotList 配置
local function applyDpsScrollEditorBox(ui, panelBox, newBox)
	if not ui or not ui.dpsWindow or not ui.dpsWindow.slotList or not panelBox or not newBox then
		return
	end

	local cfg = ui.dpsWindow.slotList

	cfg.x = math.floor(newBox.x - panelBox.x + 0.5)
	cfg.y = math.floor(newBox.y - panelBox.y + 0.5)
	cfg.wheelW = math.max(24, math.floor(newBox.w + 0.5))
	cfg.viewH = math.max(24, math.floor(newBox.h + 0.5))
	cfg.scrollbarX = math.floor(newBox.x - panelBox.x + cfg.wheelW - 4 + 0.5)
	cfg.scrollbarY = cfg.y
	cfg.scrollbarH = cfg.viewH

	if getDpsWindow(ui) then
		local scrollState = ui.dpsWindow

		scrollState.scroll = 0
		scrollState.scrollTarget = 0
	end
end

-- 绘制 DPS 滚动调参编辑器(仅沙盒且窗口全开时)
local function drawDpsScrollEditor(ui, box, ctx)
	if not dpsWindowSandboxOpen(ui, ctx) then
		return
	end

	local editor = getDpsScrollEditor(ui)
	local layout = dpsScrollEditorLayout(ui, box)

	if not layout then
		return
	end

	local savedFont = love.graphics.getFont()

	-- developerFont 由 font_resolver 模块提供(探针核对)。
	love.graphics.setFont(fontResolver.developerFont(love.graphics.getFont()))
	drawEditorButton(layout.adjust, language.getText(editor and editor.active and "editor_editing" or "editor_adjust", "ko"), editor and editor.active)

	if editor and editor.active then
		local listBox = layout.box

		love.graphics.setColor(0.95, 0.9, 0.55, 0.18)
		love.graphics.rectangle("fill", listBox.x, listBox.y, listBox.w, listBox.h)
		love.graphics.setColor(0.98, 0.92, 0.58, 0.95)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", listBox.x + 0.5, listBox.y + 0.5, listBox.w - 1, listBox.h - 1)
		love.graphics.setColor(0.98, 0.92, 0.58, 1)

		local handle = 5

		love.graphics.rectangle("fill", listBox.x + listBox.w - handle, listBox.y + listBox.h - handle, handle, handle)
		love.graphics.rectangle("fill", listBox.x + listBox.w - handle, listBox.y + math.floor(listBox.h * 0.5) - 2, handle, handle)
		love.graphics.rectangle("fill", listBox.x + math.floor(listBox.w * 0.5) - 2, listBox.y + listBox.h - handle, handle, handle)
		drawEditorButton(layout.save, language.getText("editor_save", "ko"), false)

		if (love.timer and love.timer.getTime and love.timer.getTime() or 0) < (editor.savedUntil or 0) then
			love.graphics.setColor(0.78, 0.95, 0.72, 1)
			love.graphics.print(language.getText("editor_saved", "ko"), layout.save.x + layout.save.w + 6, layout.save.y + 1)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	love.graphics.setFont(savedFont)
end

-- DPS 窗口滑入/滑出进度(带缓动), 每帧推进
local function updateDpsWindowSlide(ui)
	if not getDpsWindow(ui) then
		return 0
	end

	local window = getDpsWindow(ui)
	local cfg = ui and ui.dpsWindow or {}
	local dt = love.timer and love.timer.getDelta and love.timer.getDelta() or 0
	local dur = math.max(0.001, tonumber(cfg.slideDur or 0.32) or 0.32)
	local target = window.open and 1 or 0

	if window.progress == nil then
		window.progress = target
	end

	local step = dt / dur

	if window.progress < target then
		window.progress = math.min(target, window.progress + step)
	elseif target < window.progress then
		window.progress = math.max(target, window.progress - step)
	end

	local k = clamp(window.progress or 0, 0, 1)

	if (cfg.ease or "outCubic") == "linear" then
		return k
	end

	return 1 - (1 - k) * (1 - k) * (1 - k)
end

-- 羁绊窗口滑入/滑出进度(带缓动), 每帧推进
local function updateSynergyWindowSlide(ui)
	if not getSynergyWindow(ui) then
		return 0
	end

	local window = getSynergyWindow(ui)

	-- isEnabled 由 faction 模块提供(探针核对)。
	if not faction.isEnabled() then
		window.open = false
		window.progress = 0
		window.pressUntil = 0
		window.pressKind = nil

		return 0
	end

	local cfg = ui and ui.synergyWindow or {}
	local dt = love.timer and love.timer.getDelta and love.timer.getDelta() or 0
	local dur = math.max(0.001, tonumber(cfg.slideDur or 0.32) or 0.32)
	local target = window.open and 1 or 0

	if window.progress == nil then
		window.progress = target
	end

	local step = dt / dur

	if window.progress < target then
		window.progress = math.min(target, window.progress + step)
	elseif target < window.progress then
		window.progress = math.max(target, window.progress - step)
	end

	local k = clamp(window.progress or 0, 0, 1)

	if (cfg.ease or "outCubic") == "linear" then
		return k
	end

	return 1 - (1 - k) * (1 - k) * (1 - k)
end

-- DPS 窗口面板的当前矩形(随滑入进度插值)
-- [?] x 插值式中被草稿写成函数调用的一项按乘法解读, 待清单核对。
local function dpsWindowPanelRect(ui, ctx, progress)
	if not ctx or not ctx.ui or not ctx.ui.dpsWindow or not ui or not ui.virtual then
		return nil
	end

	local cfg = ui and ui.dpsWindow or {}
	local img = ctx.ui.dpsWindow
	local iw = img:getWidth()
	local ih = img:getHeight()
	local sx = (ui.virtual.W or 640) / math.max(1, iw)
	local sy = (ui.virtual.H or 360) / math.max(1, ih)
	local offsetX = tonumber(cfg.offsetX or 0) or 0
	local offsetY = tonumber(cfg.offsetY or 0) or 0
	local buttonCfg = ui and ui.dpsButton or {}
	local buttonW = 0

	if ctx and ctx.ui and ctx.ui.dpsButton then
		local buttonImg = ctx.ui.dpsButton

		buttonW = buttonImg:getWidth() * math.max(1, math.floor(tonumber(buttonCfg.scaleStep or buttonCfg.scale or 1) or 1))
	end

	local panelLeftX = tonumber(buttonCfg.panelLeftX or cfg.panelLeftX or 464) or 464
	local attachX = tonumber(buttonCfg.panelAttachX)

	if attachX == nil then
		attachX = panelLeftX - buttonW
	end

	local t = clamp(progress or 0, 0, 1)

	return {
		x = math.floor(((ui.virtual.W or 640) - buttonW + (tonumber(buttonCfg.offsetX or 0) or 0) - attachX - t * (tonumber(buttonCfg.offsetX or 0) or 0)) * (1 - t) + offsetX * t + 0.5),
		y = math.floor(offsetY + 0.5),
		w = iw * sx,
		h = ih * sy,
		sx = sx,
		sy = sy,
		img = img,
		iw = iw,
		ih = ih
	}
end

-- DPS 按钮的当前矩形(可跟随窗口面板或消防员位置)
local function dpsButtonRect(ui, panelRect, ctx, progress)
	if not ctx or not ctx.ui or not ctx.ui.dpsButton or not ui or not ui.virtual or not panelRect then
		return nil
	end

	local img = ctx.ui.dpsButton
	local cfg = ui and ui.dpsButton or {}
	local scale = math.max(1, math.floor(tonumber(cfg.scaleStep or cfg.scale or 1) or 1))
	local iw = img:getWidth()
	local ih = img:getHeight()
	local x = nil

	if cfg.attachToWindow ~= false then
		local panel = dpsWindowPanelRect(ui, ctx, progress)
		local panelLeftX = tonumber(cfg.panelLeftX or (ui.dpsWindow or {}).panelLeftX or 464) or 464
		local attachX = tonumber(cfg.panelAttachX)

		if attachX == nil then
			attachX = panelLeftX - iw * scale
		end

		x = math.floor((panel and panel.x or 0) + attachX + tonumber(cfg.offsetX or 0) + 0.5)
	else
		local rawX = nil

		if cfg.x ~= nil then
			rawX = tonumber(cfg.x) or 0
		elseif cfg.alignRight ~= false then
			rawX = (ui.virtual.W or 640) - iw * scale
		else
			rawX = panelRect.x + panelRect.w - iw * scale
		end

		x = math.floor(rawX + tonumber(cfg.offsetX or 0) + 0.5)
	end

	local fireman = _G.fireman

	return {
		x = x,
		y = math.floor((cfg.followFiremanY ~= false and fireman and fireman.image and panelRect.y + panelRect.h + (fireman.offsetY or -16) - (fireman.frameH or 20) * math.max(1, math.floor(fireman.scaleStep or 2)) or panelRect.y + panelRect.h - ih * scale) + tonumber(cfg.offsetY or 0) + 0.5),
		w = iw * scale,
		h = ih * scale,
		scale = scale,
		img = img,
		iw = iw,
		ih = ih
	}
end

-- 羁绊窗口面板的当前矩形(随滑入进度插值)
local function synergyWindowPanelRect(ui, ctx, progress)
	if not ctx or not ctx.ui or not ctx.ui.synergyWindow and not ctx.ui.dpsWindow or not ui or not ui.virtual then
		return nil
	end

	local cfg = ui and ui.synergyWindow or {}
	local img = ctx.ui.synergyWindow or ctx.ui.dpsWindow
	local iw = img:getWidth()
	local ih = img:getHeight()
	local sx = (ui.virtual.W or 640) / math.max(1, iw)
	local sy = (ui.virtual.H or 360) / math.max(1, ih)
	local offsetX = tonumber(cfg.offsetX or 0) or 0
	local offsetY = tonumber(cfg.offsetY or 0) or 0
	local buttonCfg = ui and ui.synergyButton or {}
	local buttonW = 0

	if ctx and ctx.ui and ctx.ui.synergyButton then
		local buttonImg = ctx.ui.synergyButton

		buttonW = buttonImg:getWidth() * math.max(1, math.floor(tonumber(buttonCfg.scaleStep or buttonCfg.scale or 1) or 1))
	end

	local panelLeftX = tonumber(buttonCfg.panelLeftX or cfg.panelLeftX or 464) or 464
	local attachX = tonumber(buttonCfg.panelAttachX)

	if attachX == nil then
		attachX = panelLeftX - buttonW
	end

	local t = clamp(progress or 0, 0, 1)

	return {
		x = math.floor(((ui.virtual.W or 640) - buttonW + (tonumber(buttonCfg.offsetX or 0) or 0) - attachX - t * (tonumber(buttonCfg.offsetX or 0) or 0)) * (1 - t) + offsetX * t + 0.5),
		y = math.floor(offsetY + 0.5),
		w = iw * sx,
		h = ih * sy,
		sx = sx,
		sy = sy,
		img = img,
		iw = iw,
		ih = ih
	}
end

-- 羁绊按钮的当前矩形
local function synergyButtonRect(ui, panelRect, ctx, progress)
	if not ctx or not ctx.ui or not ctx.ui.synergyButton or not ui or not ui.virtual or not panelRect then
		return nil
	end

	local img = ctx.ui.synergyButton
	local cfg = ui and ui.synergyButton or {}
	local scale = math.max(1, math.floor(tonumber(cfg.scaleStep or cfg.scale or 1) or 1))
	local iw = img:getWidth()
	local ih = img:getHeight()
	local x = nil
	local belowPanel = nil

	if cfg.attachToWindow ~= false then
		local panel = synergyWindowPanelRect(ui, ctx, progress)
		local panelLeftX = tonumber(cfg.panelLeftX or (ui.synergyWindow or {}).panelLeftX or 464) or 464
		local attachX = tonumber(cfg.panelAttachX)

		if attachX == nil then
			attachX = panelLeftX - iw * scale
		end

		x = math.floor((panel and panel.x or 0) + attachX + tonumber(cfg.offsetX or 0) + 0.5)
		belowPanel = panel
	else
		local rawX = nil

		if cfg.x ~= nil then
			rawX = tonumber(cfg.x) or 0
		else
			rawX = (ui.virtual.W or 640) - iw * scale
		end

		x = math.floor(rawX + tonumber(cfg.offsetX or 0) + 0.5)
	end

	return {
		x = x,
		-- [?] 是否位于面板下方由一个被吞的谓词(uv1)决定, 暂以 belowPanel 存在为准。
		y = math.floor((belowPanel and belowPanel.y + belowPanel.h + (tonumber(cfg.gapY or 4) or 4) or panelRect.y + panelRect.h - ih * scale) + tonumber(cfg.offsetY or 0) + 0.5),
		w = iw * scale,
		h = ih * scale,
		scale = scale,
		img = img,
		iw = iw,
		ih = ih
	}
end

-- 教程进行中或原石已激活(此时屏蔽窗口交互)
local function isTutorialOrStoneActive(unit)
	if unit and unit._stoneActivated and unit._stoneActivated.active then
		return true
	end

	local tutorial = rawget(_G, "Tutorial")

	if tutorial then
		if tutorial.isRunning and tutorial.isRunning() then
			return true
		end

		if tutorial.isPending and tutorial.isPending() then
			return true
		end

		if tutorial.isActive and tutorial.isActive() then
			return true
		end
	elseif unit and unit._tutorialRunning then
		return true
	end

	return false
end

-- 是否处于战斗中(教程/原石激活也算)
local function isInBattle(ui, bf)
	if isTutorialOrStoneActive(ui) then
		return true
	end

	bf = bf or rawget(_G, "battlefield")

	return bf and bf.mode == "battle" or false
end

-- DPS 窗口完全打开时返回选项卡矩形(供外部命中测试)
-- [?] 参数与面板矩形的来源被草稿吞掉, 按 (ui, box, ctx, bf) 推断。
local function dpsTabHitRects(ui, box, ctx, bf)
	if not ui or not box or not ctx or ui._sectionShortcut then
		return nil
	end

	if isTutorialOrStoneActive(ui, bf) then
		return nil
	end

	if ui._shopMode or ui._stoneMode then
		return nil
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return nil
	end

	local window = getDpsWindow(ui)

	if not window or window.open ~= true or (window.progress or 0) <= 0.98 then
		return nil
	end

	local panel = dpsWindowPanelRect(ui, ctx, 1)

	return panel and M.dpsTabRects(ui, panel) or nil
end

-- DPS 行悬停命中: 返回显示序号与下标
-- [?] 参数顺序按 (ui, box, ctx, state, px, py) 推断。
local function dpsRowHover(ui, box, ctx, state, px, py)
	if not ui or not box or not ctx or not px or not py then
		return nil
	end

	if isTutorialOrStoneActive(ui, state) then
		return nil
	end

	if ui._shopMode or ui._stoneMode then
		return nil
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return nil
	end

	local rows = getBattleDpsRows(state, ui)

	if not rows or #rows <= 0 then
		return nil
	end

	local window = getDpsWindow(ui)

	if not window or window.open ~= true and (window.progress or 0) <= 0.01 then
		return nil
	end

	local k = clamp(window.progress or 0, 0, 1)
	local panel = dpsWindowPanelRect(ui, ctx, 1 - (1 - k) * (1 - k) * (1 - k))

	if not panel then
		return nil
	end

	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local slotImage = ctx and ctx.ui and ctx.ui.dpsSlot
	local scale = math.max(1, math.floor(tonumber(cfg.scale or 2) or 2))
	local imgW = slotImage and slotImage:getWidth() or 17
	local imgH = slotImage and slotImage:getHeight() or 18
	local listX = panel.x + (tonumber(cfg.x or 476) or 476)
	local listY = panel.y + (tonumber(cfg.y or 52) or 52)
	local listW = math.max(imgW * scale, tonumber(cfg.wheelW or 150) or 150)
	local viewH = math.max(1, tonumber(cfg.viewH or 156) or 156)

	if px < listX or px > listX + listW or py < listY or py > listY + viewH then
		return nil
	end

	local order, index, top = findDpsRowAt(rows, py - listY + (window.scroll or 0), math.max(1, imgH * scale + (tonumber(cfg.gap or 4) or 4)), imgH * scale)

	if not order then
		return nil
	end

	local rowY = listY + top - (window.scroll or 0)
	local hit = pointInRect2(px, py, {
		x = listX,
		y = rowY,
		w = imgW * scale,
		h = imgH * scale
	})

	if order then
		local portrait = M.dpsPortraitImage(ctx, state, rows[index])

		if portrait then
			local portraitScale = math.max(1, math.floor(tonumber(cfg.portraitScale or 1) or 1))

			hit = hit or pointInRect2(px, py, {
				x = listX + (tonumber(cfg.portraitX or 3) or 3),
				y = rowY + (tonumber(cfg.portraitY or 3) or 3),
				w = portrait:getWidth() * portraitScale,
				h = portrait:getHeight() * portraitScale
			})
		end
	end

	if hit then
		return order, index
	end

	return nil
end

-- DPS 行悬停提示: 按命中的条段(技能/道具/基础)生成提示内容
-- [?] 参数顺序按 (ui, box, ctx, state, px, py) 推断; 行条目取自命中下标。
local function dpsRowTooltip(ui, box, ctx, state, px, py)
	if not ui or not box or not ctx or not px or not py then
		return nil
	end

	if isTutorialOrStoneActive(ui, state) then
		return nil
	end

	if ui._shopMode or ui._stoneMode then
		return nil
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return nil
	end

	local rows = getBattleDpsRows(state, ui)

	if not rows or #rows <= 0 then
		return nil
	end

	local window = getDpsWindow(ui)

	if not window or window.open ~= true and (window.progress or 0) <= 0.01 then
		return nil
	end

	local k = clamp(window.progress or 0, 0, 1)
	local panel = dpsWindowPanelRect(ui, ctx, 1 - (1 - k) * (1 - k) * (1 - k))

	if not panel then
		return nil
	end

	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local slotImage = ctx and ctx.ui and ctx.ui.dpsSlot
	local scale = math.max(1, math.floor(tonumber(cfg.scale or 2) or 2))
	local imgH = slotImage and slotImage:getHeight() or 18
	local listX = panel.x + (tonumber(cfg.x or 476) or 476)
	local listY = panel.y + (tonumber(cfg.y or 52) or 52)
	local viewH = math.max(1, tonumber(cfg.viewH or 156) or 156)

	if px < listX or py < listY or py > listY + viewH then
		return nil
	end

	local order, index, top = findDpsRowAt(rows, py - listY + (window.scroll or 0), math.max(1, imgH * scale + (tonumber(cfg.gap or 4) or 4)), imgH * scale)

	if not order then
		return nil
	end

	local row = rows[index]
	local lang = _G.currentGameLang or "ko"

	if row.tab == "kills" then
		return {
			columns = true,
			text = language.getText("dps_kills_run", lang),
			total = tostring(row.runKills or 0),
			sections = {},
			mx = px,
			my = py
		}
	end

	if row.tab == "heal" then
		local breakdown = M.dpsHealBreakdown(row, lang)

		breakdown.my = py
		breakdown.mx = px

		return breakdown
	end

	if row.tab == "taken" then
		local breakdown = M.dpsTakenBreakdown(row, lang)

		breakdown.my = py
		breakdown.mx = px

		return breakdown
	end

	local maxDamage = 0

	for _, other in ipairs(rows) do
		maxDamage = math.max(maxDamage, tonumber(other and other.damage or 0) or 0)
	end

	if maxDamage <= 0 then
		return nil
	end

	local damage = math.max(0, math.floor((tonumber(row.damage or 0) or 0) + 0.5))
	local skillDamage = tonumber(row.skillDamage or 0) or 0
	local barX = tonumber(cfg.damageBarX or 40) or 40
	local barW = math.max(1, tonumber(cfg.damageBarW or 92) or 92)
	local barH = math.max(2, tonumber(cfg.damageBarH or 5) or 5)
	local shadowBottomPx = math.max(0, math.floor(tonumber(cfg.damageBarShadowBottomPx or 1) or 1))
	local barY = listY + top - (window.scroll or 0) + (tonumber(cfg.damageBarOffsetY or 15) or 15)
	local barPx = math.floor(barW * clamp(damage / maxDamage, 0, 1) + 0.5)
	local skillPx = math.min(barPx, math.floor(barW * clamp(math.min(math.max(0, math.floor(skillDamage + 0.5)), damage) / maxDamage, 0, 1) + 0.5))
	local itemPx = M.dpsItemShareWidth({
		itemDamage = row.itemDamage
	}, maxDamage, barW, barPx, skillPx)
	local basicPx = math.max(0, barPx - skillPx - itemPx)
	local basicRect = {
		x = listX + barX,
		y = barY,
		w = basicPx,
		h = barH + shadowBottomPx
	}
	local skillRect = {
		x = listX + barX + math.max(0, barPx - skillPx),
		y = barY,
		w = skillPx,
		h = barH + shadowBottomPx
	}
	local itemRect = {
		x = listX + barX + math.max(0, barPx - skillPx - itemPx),
		y = barY,
		w = itemPx,
		h = barH + shadowBottomPx
	}
	local tab = row.tab or "damage"
	local skillText = language.getText(tab == "taken" and "dps_taken_shield" or "dps_skill_damage", lang)
	local basicText = language.getText(tab == "taken" and "dps_taken_hp" or tab == "heal" and "dps_heal_amount" or "dps_basic_damage", lang)

	if skillPx > 0 and pointInRect2(px, py, skillRect) then
		return {
			text = skillText,
			mx = px,
			my = py
		}
	end

	if itemPx > 0 and pointInRect2(px, py, itemRect) then
		local itemMod = require("src.game.item")
		local entries = {}

		for itemId, amount in pairs(row.itemDamageBy or {}) do
			local itemEntry = itemMod.getById(itemId)

			entries[#entries + 1] = {
				name = itemEntry and language.getText("item.name." .. tostring(itemEntry.id), lang) or tostring(itemId),
				amount = math.floor((tonumber(amount) or 0) + 0.5)
			}
		end

		table.sort(entries, function (a, b)
			if a.amount ~= b.amount then
				return b.amount < a.amount
			end

			return a.name < b.name
		end)

		local lines = {}

		for _, entry in ipairs(entries) do
			lines[#lines + 1] = entry.name .. " " .. tostring(entry.amount)
		end

		return {
			text = language.getText(tab == "heal" and "dps_item_heal" or "dps_item_damage", lang),
			lines = lines,
			mx = px,
			my = py
		}
	end

	if basicPx > 0 and pointInRect2(px, py, basicRect) then
		return {
			text = basicText,
			mx = px,
			my = py
		}
	end

	return nil
end

-- 绘制羁绊按钮(含悬停描边、窗口面板与阴影、角标)
local function drawSynergyButton(ui, panelRect, ctx, state, progress)
	-- isEnabled 由 faction 模块提供(探针核对)。
	if not faction.isEnabled() then
		return
	end

	local rect = synergyButtonRect(ui, panelRect, ctx, progress)

	if not rect then
		return
	end

	local img = synergyButtonImage(ui, ctx) or rect.img
	local rx, ry, rscale, riw, rih = rect.x, rect.y, rect.scale, rect.iw, rect.ih
	local cfg = ui and ui.synergyButton or {}
	local hovering = false

	if (ui and ui.synergyButton or {}).hover ~= false and not isTutorialOrStoneActive(ui, state) and (not state or state.gameOver ~= true) and (not ui or not ui.pauseOverlayState or not ui.pauseOverlayState.active) then
		local mouseX = ui and ui.tooltip and ui.tooltip.mouseX
		local mouseY = ui and ui.tooltip and ui.tooltip.mouseY

		if mouseX and mouseY then
			hovering = rx <= mouseX and mouseX <= rx + riw * rscale and ry <= mouseY and mouseY <= ry + rih * rscale
		end
	end

	if hovering then
		local shader = getOutlineShader()

		if shader then
			love.graphics.setShader(shader)
			shader:send("texelStep", {
				1 / math.max(1, riw),
				1 / math.max(1, rih)
			})
			shader:send("outlineColor", cfg.outlineColor or {
				0.9294117647058824,
				0.9019607843137255,
				0.9529411764705882,
				1
			})
			shader:send("threshold", cfg.outlineThreshold or 0.5)
			shader:send("radiusPx", cfg.outlineRadiusPx or 2)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(img, rx, ry, 0, rscale, rscale)
			love.graphics.setShader()
		end
	end

	local panel = synergyWindowPanelRect(ui, ctx, progress)

	if panel and ui and ui.virtual and panelRect then
		local windowCfg = ui and ui.synergyWindow or {}
		local titleCfg = windowCfg.title
		local emptyCfg = windowCfg.emptyText
		local factionCfg = windowCfg.factionList
		local titleOverlay = not titleCfg or titleCfg.highRes ~= false
		local emptyOverlay = emptyCfg ~= false and (not emptyCfg or emptyCfg.highRes ~= false)
		local factionOverlay = factionCfg ~= false and (not factionCfg or factionCfg.highRes ~= false)
		local counts = M.getSynergyFactionCounts(state)

		ui._synergyTitleOverlayPanelRect = titleOverlay and panel or nil
		ui._synergyEmptyOverlayPanelRect = emptyOverlay and panel or nil
		ui._synergyEmptyOverlayVisible = emptyOverlay and #M.getVisibleSynergyFactionIds(counts) == 0
		ui._synergyFactionOverlayPanelRect = factionOverlay and panel or nil
		ui._synergyFactionOverlayCounts = factionOverlay and counts or nil

		love.graphics.setColor(1, 1, 1, windowCfg.alpha or 1)
		love.graphics.draw(panel.img, panel.x, panel.y, 0, panel.sx, panel.sy)
		love.graphics.setColor(1, 1, 1, 1)

		if not titleOverlay then
			drawSynergyWindowTitle(ui, panel)
		end

		if emptyCfg and not emptyOverlay then
			drawSynergyEmptyText(ui, panel)
		end

		if factionCfg and not factionOverlay then
			drawSynergyFactionList(ui, panel, counts)
		end
	end

	if ctx and ctx.ui and ctx.ui.dpsShadow then
		local shadowImg = ctx.ui.dpsShadow

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(shadowImg, math.floor(rx + (riw * rscale - shadowImg:getWidth() * rscale) * 0.5 + tonumber(cfg.shadowOffsetX or 0) + 0.5), math.floor(ry + (rih * rscale - shadowImg:getHeight() * rscale) * 0.5 + tonumber(cfg.shadowOffsetY or 0) + 0.5), 0, rscale, rscale)
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(img, rx, ry, 0, rscale, rscale)
	love.graphics.setColor(1, 1, 1, 1)

	if Controller and Controller.badge and not isTutorialOrStoneActive(ui, state) and (not state or state.gameOver ~= true) then
		Controller.badge("synergy", img, rx, ry, rscale, rscale, {
			corner = "br"
		})
	end
end

-- HSV 转 RGB
local function hsvToRgb(h, s, v)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p = v * (1 - s)
	local q = v * (1 - f * s)
	local t = v * (1 - (1 - f) * s)
	local r, g, b

	if i % 6 == 0 then
		r, g, b = v, t, p
	elseif i == 1 then
		r, g, b = q, v, p
	elseif i == 2 then
		r, g, b = p, v, t
	elseif i == 3 then
		r, g, b = p, q, v
	elseif i == 4 then
		r, g, b = t, p, v
	elseif i == 5 then
		r, g, b = v, p, q
	end

	return r, g, b
end

-- 导出专用着色器 getter(与内部同名 getter 是不同的着色器, 各自缓存)
local xGradeGlowCache = nil

local function exportGradeGlowShader()
	if xGradeGlowCache ~= nil then
		return xGradeGlowCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern vec2 texelStep;    // 1 screen pixel in texture coords
    extern vec4 glowColor;    // RGB + intensity alpha
    extern float threshold;   // alpha threshold for silhouette
    extern float radiusPx;    // Blur radius
    extern vec4 u_frameUV;    // minU, minV, sizeU, sizeV
    extern float u_time;      // For pulsing

    float sampleA(Image tex, vec2 tc) {
      vec2 uvMin = u_frameUV.xy;
      vec2 uvMax = u_frameUV.xy + u_frameUV.zw;
      vec2 pad = texelStep * 0.5;
      vec2 c = clamp(tc, uvMin + pad, uvMax - pad);
      return Texel(tex, c).a;
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a0 = sampleA(tex, tc);
      // Only draw glow OUTSIDE the sprite.
      if (a0 > threshold) return vec4(0.0);

      float total = 0.0;
      float totalWeight = 0.0;

      // Constant integer loops are portable across the older GLSL compilers
      // still used by a few Windows iGPUs. Avoid float-loop termination here:
      // a driver fault in this promotion-only shader presents as green/black
      // full frames rather than a recoverable LÖVE shader error.
      for (int ring = 1; ring <= 2; ring++) {
        float dist = float(ring) * 0.5;
        // Weight falls off with distance
        float w = 1.0 - (dist * 0.5);

        // Rotate each ring slightly to interleave samples
        float angleOffset = float(ring) * 0.3926991;

        for (int sampleIndex = 0; sampleIndex < 8; sampleIndex++) {
          float angle = float(sampleIndex) * 0.7853982 + angleOffset;
          vec2 dir = vec2(cos(angle), sin(angle));
          total += sampleA(tex, tc + dir * texelStep * radiusPx * dist) * w;
          totalWeight += w;
        }
      }

      // Normalize
      float alpha = total / totalWeight;

      // Soften the curve to make it look like a glow rather than a hard outline
      // smoothstep(min, max, x) -> smooth transition
      // Increased multiplier and adjusted range for higher contrast
      alpha = smoothstep(0.1, 0.9, alpha * 3.0);

      // Subtle pulse
      float pulse = 0.9 + 0.1 * sin(u_time * 3.0);

      return vec4(glowColor.rgb, glowColor.a * alpha * pulse);
    }
  ]])

	xGradeGlowCache = ok and shader or false

	return xGradeGlowCache or nil
end

local xPrismGlowCache = nil

local function exportPrismGlowShader()
	if xPrismGlowCache ~= nil then
		return xPrismGlowCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern vec2  texelStep;    // 1 screen pixel in texture coords
    extern float threshold;    // alpha threshold for silhouette
    extern float radiusPx;     // blur radius
    extern vec4  u_frameUV;    // minU, minV, sizeU, sizeV
    extern float u_time;       // seconds
    extern float u_alpha;      // overall glow strength
    extern vec2  u_dir;        // drift direction
    extern float u_cycle;      // seconds per cycle
    extern float u_scale;      // spatial scale
    extern float u_colorGain;  // overall color gain
    extern float u_saturation; // saturation multiplier
    extern float u_mixBP;      // bias towards blue-purple palette

    vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
      return a + b * cos(6.28318 * (c * x + d));
    }

    float sampleA(Image tex, vec2 tc) {
      vec2 uvMin = u_frameUV.xy;
      vec2 uvMax = u_frameUV.xy + u_frameUV.zw;
      vec2 pad = texelStep * 0.5;
      vec2 c = clamp(tc, uvMin + pad, uvMax - pad);
      return Texel(tex, c).a;
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a0 = sampleA(tex, tc);
      if (a0 > threshold) return vec4(0.0); // draw only outside silhouette

      float total = 0.0;
      float totalWeight = 0.0;

      // Keep both loop bounds compile-time constants. Some older Intel/AMD
      // GLSL drivers miscompile the former float loops with a computed step,
      // which can corrupt the promotion frame or reset the graphics context.
      // Two staggered 8-sample rings are plenty at this sprite size and cut
      // the fragment cost by more than half.
      for (int ring = 1; ring <= 2; ring++) {
        float dist = float(ring) * 0.5;
        float w = 1.0 - (dist * 0.5);
        float angleOffset = float(ring) * 0.3926991;

        for (int sampleIndex = 0; sampleIndex < 8; sampleIndex++) {
          float angle = float(sampleIndex) * 0.7853982 + angleOffset;
          vec2 dir = vec2(cos(angle), sin(angle));
          total += sampleA(tex, tc + dir * texelStep * radiusPx * dist) * w;
          totalWeight += w;
        }
      }

      float alpha = total / totalWeight;
      // Increase contrast by steepening the smoothstep curve
      // smoothstep(0.1, 0.8, ...) cuts off low values and saturates high values earlier
      alpha = smoothstep(0.1, 0.8, alpha * 3.0);

      // Local UV (0..1 in the current frame) for stable prismatic color.
      vec2 tcL = tc;
      if (u_frameUV.z > 0.0 && u_frameUV.w > 0.0){
        tcL = (tc - u_frameUV.xy) / u_frameUV.zw;
        tcL = clamp(tcL, 0.0, 1.0);
      }

      vec2 dir = u_dir;
      if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
      else dir = normalize(dir);
      vec2 ortho = vec2(-dir.y, dir.x);

      float u = dot(tcL, dir) * u_scale + (u_time / max(u_cycle, 0.001));
      float v = dot(tcL, ortho) * u_scale;

      vec3 colBP = palette(u,
        vec3(0.55, 0.50, 0.58),
        vec3(0.25, 0.20, 0.28),
        vec3(1.00, 1.00, 1.00),
        vec3(0.10, 0.43, 0.78)
      );
      vec3 colWide = palette(u,
        vec3(0.52), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66)
      );
      vec3 outRGB = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));

      float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
      outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));
      outRGB *= max(0.0, u_colorGain);

      float pulse = 0.92 + 0.08 * sin(u_time * 2.2);
      float aOut = clamp(u_alpha, 0.0, 1.0) * alpha * pulse;
      return vec4(outRGB, aOut);
    }
  ]])

	xPrismGlowCache = ok and shader or false

	return xPrismGlowCache or nil
end

local xPrismFoilCache = nil

local function exportPrismFoilShader()
	if xPrismFoilCache ~= nil then
		return xPrismFoilCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern number u_time;
    extern number u_alpha;
    extern vec2   u_dir;
    extern number u_cycle;
    extern number u_scale;
    extern number u_grainScale;
    extern number u_grainAmp;
    extern number u_filmFreq;
    extern number u_filmAmp;
    extern number u_specular;
    extern number u_fresnelPow;
    extern vec4   u_frameUV;
    extern number u_colorGain;
    extern number u_saturation;
    extern number u_mixBP;

    vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
      return a + b * cos(6.28318 * (c * x + d));
    }

    float hash(vec2 p){
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc) * color;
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
      vec3 colWide = palette(u,
        vec3(0.52), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66)
      );
      vec3 foil = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));

      float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
      float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
      float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.15;

      float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
      vec3 outRGB = foil * grainMul + spec;

      float diag = tcL.x + tcL.y;
      float sweepPos = fract(u_time / max(u_cycle, 0.001)) * 2.0;
      float d = abs(diag - sweepPos);
      d = min(d, abs(diag - (sweepPos + 2.0)));
      d = min(d, abs(diag - (sweepPos - 2.0)));
      float width = 0.22;
      float sweep = 1.0 - smoothstep(0.0, width, d);
      sweep = sweep * sweep;
      float hue = diag * 0.35 + (u_time / max(u_cycle, 0.001)) * 0.9;
      vec3 sweepCol = 0.5 + 0.5 * vec3(
        cos(6.28318 * (hue + 0.00)),
        cos(6.28318 * (hue + 0.33)),
        cos(6.28318 * (hue + 0.66))
      );
      sweepCol = mix(sweepCol, vec3(1.0), 0.78);
      sweepCol = clamp(sweepCol * 1.45, 0.0, 1.0);
      float sweepGain = 1.35;
      float w = clamp((0.45 - alpha) / 0.30, 0.0, 1.0);
      float sweepAlphaBoost = mix(1.0, 1.0 / max(alpha, 0.030), w);
      outRGB += sweepCol * sweep * sweepGain * sweepAlphaBoost * 1.60;
      float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
      outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));
      outRGB *= max(0.0, u_colorGain);
      return vec4(outRGB, alpha);
    }
  ]])

	xPrismFoilCache = ok and shader or false

	return xPrismFoilCache or nil
end

local xLegendaryFoilCache = nil

local function exportLegendaryFoilShader()
	if xLegendaryFoilCache ~= nil then
		return xLegendaryFoilCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern number u_time;
    extern number u_alpha;
    extern vec2   u_dir;
    extern number u_cycle;
    extern number u_scale;
    extern number u_grainScale;
    extern number u_grainAmp;
    extern number u_filmFreq;
    extern number u_filmAmp;
    extern number u_specular;
    extern number u_fresnelPow;
    extern vec4   u_frameUV;
    extern number u_colorGain;
    extern number u_saturation;
    extern number u_mixBP;
    extern number u_pulseAmp;
    extern number u_pulseHz;
    extern number u_pulseSharpness;
    extern number u_pulseMin;

    vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
      return a + b * cos(6.28318 * (c * x + d));
    }

    float hash(vec2 p){
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc) * color;
      if (base.a <= 0.001) return vec4(0.0);
      float alpha = clamp(u_alpha, 0.0, 1.0) * base.a;
      if (alpha <= 0.0) return vec4(0.0);

      // Pulse multiplier for the base foil only.
      // IMPORTANT: do NOT pulse the output alpha under ('add','alphamultiply'),
      // because that would also scale the diagonal sweep (user requested sweep stays stable).
      float pulseMul = 1.0;
      float hz = max(0.0, u_pulseHz);
      float amp = clamp(u_pulseAmp, 0.0, 1.0);
      if (hz > 0.0 && amp > 0.0) {
        float s = 0.5 + 0.5 * sin(6.28318 * (u_time * hz));
        float sharp = max(0.5, u_pulseSharpness);
        float shaped = pow(s, sharp);
        float minMul = clamp(u_pulseMin, 0.0, 1.0);
        pulseMul = mix(minMul, 1.0 + amp, shaped);
      }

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

      // Warm metallic foil palettes (gold -> amber). u_mixBP biases towards the brighter/yellower set.
      float tWarm = 0.5 + 0.5 * sin(6.28318 * ((u_time / max(u_cycle, 0.001)) * 0.55 + v * 0.22));
      float warmBias = clamp(u_mixBP + (tWarm - 0.5) * 0.48, 0.0, 1.0);
      float xWarm = x + (tWarm - 0.5) * 0.35;
      float uWarm = u + (tWarm - 0.5) * 0.22;
      vec3 colAmber = palette(xWarm,
        vec3(0.72, 0.46, 0.16),
        vec3(0.20, 0.16, 0.10),
        vec3(1.00, 1.00, 1.00),
        vec3(0.05, 0.08, 0.12)
      );
      vec3 colGold = palette(uWarm,
        vec3(0.80, 0.62, 0.22),
        vec3(0.18, 0.12, 0.06),
        vec3(1.00, 1.00, 1.00),
        vec3(0.00, 0.04, 0.08)
      );
      vec3 foil = mix(colAmber, colGold, warmBias);

      float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
      float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
      float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.10;

      float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
      vec3 baseRGB = (foil * grainMul + spec) * pulseMul;

      // Diagonal highlight sweep, warm-only.
      float diag = tcL.x + tcL.y;
      float sweepPos = fract(u_time / max(u_cycle, 0.001)) * 2.0;
      float d = abs(diag - sweepPos);
      d = min(d, abs(diag - (sweepPos + 2.0)));
      d = min(d, abs(diag - (sweepPos - 2.0)));
      float width = 0.22;
      float sweep = 1.0 - smoothstep(0.0, width, d);
      sweep = sweep * sweep;
      float hue = diag * 0.35 + (u_time / max(u_cycle, 0.001)) * 0.9;
      float k = 0.5 + 0.5 * cos(6.28318 * hue);
      float k2 = clamp(k * 0.75 + tWarm * 0.25, 0.0, 1.0);
      vec3 sweepCol = mix(vec3(1.0, 0.82, 0.34), vec3(1.0, 0.98, 0.68), k2);
      // Brighter sweep coloration (keep warm tone but significantly more readable)
      float whiteLift = 0.78 + 0.18 * tWarm;
      sweepCol = mix(sweepCol, vec3(1.0), clamp(whiteLift, 0.0, 0.98));
      sweepCol = clamp(sweepCol * 1.45, 0.0, 1.0);
      float sweepGain = 1.35;
      // Under ('add','alphamultiply') the source RGB is multiplied by alpha.
      // Compensate so the sweep stays visible even when overlay alpha is low.
      // Make the sweep less transparent: compensate more aggressively only when alpha is low.
      float w = clamp((0.45 - alpha) / 0.30, 0.0, 1.0);
      float sweepAlphaBoost = mix(1.0, 1.0 / max(alpha, 0.030), w);
      vec3 sweepRGB = sweepCol * sweep * sweepGain * sweepAlphaBoost * 1.60;

      // Apply color controls/dimming to the base foil, but keep the sweep independent
      // so it doesn't get washed out by finalMul/pulse tuning.
      float Y = dot(baseRGB, vec3(0.2126, 0.7152, 0.0722));
      baseRGB = mix(vec3(Y), baseRGB, max(0.0, u_saturation));
      baseRGB *= max(0.0, u_colorGain);
      baseRGB *= 0.82;

      // Desaturate sweep as well if u_saturation is 0 (Time Stop case)
      float sY = dot(sweepRGB, vec3(0.2126, 0.7152, 0.0722));
      sweepRGB = mix(vec3(sY), sweepRGB, max(0.0, u_saturation));

      vec3 outRGB = baseRGB + sweepRGB;
      return vec4(outRGB, alpha);
    }
  ]])

	xLegendaryFoilCache = ok and shader or false

	return xLegendaryFoilCache or nil
end

local xTintedFoilCache = nil

local function exportTintedFoilShader()
	if xTintedFoilCache ~= nil then
		return xTintedFoilCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern number u_time;
    extern number u_alpha;
    extern vec2   u_dir;
    extern number u_cycle;
    extern number u_scale;
    extern number u_grainScale;
    extern number u_grainAmp;
    extern number u_filmFreq;
    extern number u_filmAmp;
    extern number u_specular;
    extern number u_fresnelPow;
    extern vec4   u_frameUV;
    extern number u_colorGain;
    extern number u_saturation;
    extern number u_pulseAmp;
    extern number u_pulseHz;
    extern number u_pulseSharpness;
    extern number u_pulseMin;
    extern number u_sweepEnable;
    extern vec3   u_tintLo;
    extern vec3   u_tintHi;
    extern vec3   u_sweepLo;
    extern vec3   u_sweepHi;

    float hash(vec2 p){
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc) * color;
      if (base.a <= 0.001) return vec4(0.0);
      float alpha = clamp(u_alpha, 0.0, 1.0) * base.a;
      if (alpha <= 0.0) return vec4(0.0);

      // Pulse multiplier for the base foil only (sweep must stay stable).
      float pulseMul = 1.0;
      float hz = max(0.0, u_pulseHz);
      float amp = clamp(u_pulseAmp, 0.0, 1.0);
      if (hz > 0.0 && amp > 0.0) {
        float s = 0.5 + 0.5 * sin(6.28318 * (u_time * hz));
        float sharp = max(0.5, u_pulseSharpness);
        float shaped = pow(s, sharp);
        float minMul = clamp(u_pulseMin, 0.0, 1.0);
        pulseMul = mix(minMul, 1.0 + amp, shaped);
      }

      vec2 dir = u_dir;
      if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
      else dir = normalize(dir);
      vec2 ortho = vec2(-dir.y, dir.x);

      // Frame-local UV (stable in spritesheets)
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

      // Subtle per-grade hue drift between two tints.
      float t = 0.5 + 0.5 * sin(6.28318 * (x * 0.08 + v * 0.03));
      vec3 foil = mix(u_tintLo, u_tintHi, t);

      float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
      float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
      float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.10;

      float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
      vec3 baseRGB = (foil * grainMul + spec) * pulseMul;

      // Diagonal highlight sweep (match legendary visibility)
      float tSweep = 0.5 + 0.5 * sin(6.28318 * ((u_time / max(u_cycle, 0.001)) * 0.55 + v * 0.22));
      float diag = tcL.x + tcL.y;
      float sweepPos = fract(u_time / max(u_cycle, 0.001)) * 2.0;
      float d = abs(diag - sweepPos);
      d = min(d, abs(diag - (sweepPos + 2.0)));
      d = min(d, abs(diag - (sweepPos - 2.0)));
      float width = 0.22;
      float sweep = 1.0 - smoothstep(0.0, width, d);
      sweep = sweep * sweep;

      float hue = diag * 0.35 + (u_time / max(u_cycle, 0.001)) * 0.9;
      float k = 0.5 + 0.5 * cos(6.28318 * hue);
      float k2 = clamp(k * 0.75 + tSweep * 0.25, 0.0, 1.0);
      vec3 sweepCol = mix(u_sweepLo, u_sweepHi, k2);
      float whiteLift = 0.78 + 0.18 * tSweep;
      sweepCol = mix(sweepCol, vec3(1.0), clamp(whiteLift, 0.0, 0.98));
      sweepCol = clamp(sweepCol * 1.45, 0.0, 1.0);

      float sweepGain = 1.35;
      float w = clamp((0.45 - alpha) / 0.30, 0.0, 1.0);
      float sweepAlphaBoost = mix(1.0, 1.0 / max(alpha, 0.030), w);
      vec3 sweepRGB = sweepCol * sweep * sweepGain * sweepAlphaBoost * 1.60;
      sweepRGB *= clamp(u_sweepEnable, 0.0, 1.0);

      // Apply color controls to base only; keep sweep independent.
      float Y = dot(baseRGB, vec3(0.2126, 0.7152, 0.0722));
      baseRGB = mix(vec3(Y), baseRGB, max(0.0, u_saturation));
      baseRGB *= max(0.0, u_colorGain);
      baseRGB *= 0.82;

      // Desaturate sweep as well if u_saturation is 0 (Time Stop case)
      float sY = dot(sweepRGB, vec3(0.2126, 0.7152, 0.0722));
      sweepRGB = mix(vec3(sY), sweepRGB, max(0.0, u_saturation));

      vec3 outRGB = baseRGB + sweepRGB;
      return vec4(outRGB, alpha);
    }
  ]])

	xTintedFoilCache = ok and shader or false

	return xTintedFoilCache or nil
end

local xLegendarySweepCache = nil

local function exportLegendarySweepShader()
	if xLegendarySweepCache then
		return xLegendarySweepCache
	end

	xLegendarySweepCache = love.graphics.newShader([[
    extern number u_time;
    extern number u_alpha;
    extern number u_cycle;
    extern vec4   u_frameUV; // {minU,minV,sizeU,sizeV}
    extern vec3   u_tint;    // legendary highlight color
    extern number u_width;   // band thickness (in frame-local UV)
    extern number u_gain;    // overall strength

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc) * color;
      if (base.a <= 0.001) return vec4(0.0);
      float a = clamp(u_alpha, 0.0, 1.0) * base.a;
      if (a <= 0.0) return vec4(0.0);

      // Local sprite-space UV (0..1 inside the current frame)
      vec2 tcL = tc;
      if (u_frameUV.z > 0.0 && u_frameUV.w > 0.0){
        tcL = (tc - u_frameUV.xy) / u_frameUV.zw;
        tcL = clamp(tcL, 0.0, 1.0);
      }

      float diag = tcL.x + tcL.y; // 0..2
      float sweepPos = fract(u_time / max(u_cycle, 0.001)) * 2.0;
      float d = abs(diag - sweepPos);
      d = min(d, abs(diag - (sweepPos + 2.0)));
      d = min(d, abs(diag - (sweepPos - 2.0)));
      float width = max(0.001, u_width);
      float sweep = 1.0 - smoothstep(0.0, width, d);
      sweep = sweep * sweep;

      // Match prism sweep behavior under ('add','alphamultiply'):
      // - RGB carries the highlight; alpha stays as the overlay alpha.
      // - Let alphamultiply handle premultiplication.
      float gain = max(0.0, u_gain);
      vec3 outRGB = u_tint * (sweep * gain);
      return vec4(outRGB, a);
    }
  ]])

	return xLegendarySweepCache
end

local xSilhouetteCache = nil

local function exportSilhouetteShader()
	if xSilhouetteCache then
		return xSilhouetteCache
	end

	xSilhouetteCache = love.graphics.newShader([[
        extern vec4 u_color;
        extern float u_grayscale;
        extern bool u_ts_active;
        extern vec2 u_ts_center;
        extern float u_ts_radius;
        extern float u_ts_softness;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            vec3 res = u_color.rgb;
            float mask = 1.0;
            if (u_ts_active) {
                float dist = distance(sc, u_ts_center);
                float edge = smoothstep(u_ts_radius, u_ts_radius + u_ts_softness, dist);
                mask = 1.0 - edge;
            }
            float grayAmt = u_grayscale * mask;
            if (grayAmt > 0.001) {
                float gray = dot(res, vec3(0.299, 0.587, 0.114));
                res = mix(res, vec3(gray), grayAmt);
            }
            return vec4(res, texel.a * u_color.a);
        }
    ]])

	return xSilhouetteCache
end

local xUnitColorSwapCache = nil

local function exportUnitColorSwapShader()
	if xUnitColorSwapCache then
		return xUnitColorSwapCache
	end

	xUnitColorSwapCache = love.graphics.newShader([[
        extern vec3 u_srcClothesH;
        extern vec3 u_srcClothes;
        extern vec3 u_srcShadow;
        extern vec3 u_dstClothesH;
        extern vec3 u_dstClothes;
        extern vec3 u_dstShadow;
        extern bool u_swapClothesH;

        extern vec3 u_srcCloakH;
        extern vec3 u_srcCloakC;
        extern vec3 u_dstCloakH;
        extern vec3 u_dstCloakC;
        extern bool u_swapCloak;

        extern vec3 u_srcSkinH;
        extern vec3 u_srcSkinC;
        extern vec3 u_dstSkinH;
        extern vec3 u_dstSkinC;
        extern bool u_swapSkin;

        extern vec3 u_srcIronH;
        extern vec3 u_srcIronC;
        extern vec3 u_srcIronS;
        extern vec3 u_dstIronH;
        extern vec3 u_dstIronC;
        extern vec3 u_dstIronS;
        extern bool u_swapIron;

        extern float u_tolerance;

        // Judgement Tint Uniforms
        extern bool u_judgementActive;
        extern float u_strength;
        extern float u_weight;
        extern float u_targetHue;
        extern float u_hueBlend;
        extern float u_satGain;
        extern float u_highlightPreserve;
        extern float u_greenGuard;
        extern float u_redBias;
        extern vec3 u_fogColor;
        extern float u_fogAmt;
        extern float u_desat;

        // Poison Tint
        extern float u_poisonStrength;

        // Chill Tint
        extern float u_chillStrength;

        // Time Stop Grayscale
        extern float u_grayscale;
        extern bool u_ts_active;
        extern vec2 u_ts_center;
        extern float u_ts_radius;
        extern float u_ts_softness;

        vec3 rgb2hsv(vec3 c){
            float maxc = max(c.r, max(c.g, c.b));
            float minc = min(c.r, min(c.g, c.b));
            float delta = maxc - minc;
            float h = 0.0;
            if (delta > 1e-5){
                if (maxc == c.r){ h = mod((c.g - c.b) / delta, 6.0); }
                else if (maxc == c.g){ h = ((c.b - c.r) / delta) + 2.0; }
                else { h = ((c.r - c.g) / delta) + 4.0; }
                h /= 6.0;
                if (h < 0.0) h += 1.0;
            }
            float s = (maxc <= 0.0) ? 0.0 : (delta / maxc);
            float v = maxc;
            return vec3(h,s,v);
        }
        vec3 hsv2rgb(vec3 h){
            float H = h.x * 6.0;
            float C = h.z * h.y;
            float X = C * (1.0 - abs(mod(H,2.0)-1.0));
            vec3 rgb = vec3(0.0);
            if (0.0 <= H && H < 1.0) rgb = vec3(C,X,0.0);
            else if (1.0 <= H && H < 2.0) rgb = vec3(X,C,0.0);
            else if (2.0 <= H && H < 3.0) rgb = vec3(0.0,C,X);
            else if (3.0 <= H && H < 4.0) rgb = vec3(0.0,X,C);
            else if (4.0 <= H && H < 5.0) rgb = vec3(X,0.0,C);
            else if (5.0 <= H && H < 6.0) rgb = vec3(C,0.0,X);
            float m = h.z - C;
            return rgb + m;
        }

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 texel = Texel(tex, tc);
            if (texel.a < 0.01) return vec4(0.0);

            vec3 rgb = texel.rgb;
            vec3 finalRGB = rgb;

            // 1. Apply Color Swap
            if (u_swapClothesH && distance(rgb, u_srcClothesH) < u_tolerance) {
                finalRGB = u_dstClothesH;
            } else if (distance(rgb, u_srcClothes) < u_tolerance) {
                finalRGB = u_dstClothes;
            } else if (distance(rgb, u_srcShadow) < u_tolerance) {
                finalRGB = u_dstShadow;
            } else if (u_swapCloak && distance(rgb, u_srcCloakH) < u_tolerance) {
                finalRGB = u_dstCloakH;
            } else if (u_swapCloak && distance(rgb, u_srcCloakC) < u_tolerance) {
                finalRGB = u_dstCloakC;
            } else if (u_swapSkin && distance(rgb, u_srcSkinH) < u_tolerance) {
                finalRGB = u_dstSkinH;
            } else if (u_swapSkin && distance(rgb, u_srcSkinC) < u_tolerance) {
                finalRGB = u_dstSkinC;
            } else if (u_swapIron && distance(rgb, u_srcIronH) < u_tolerance) {
                finalRGB = u_dstIronH;
            } else if (u_swapIron && distance(rgb, u_srcIronC) < u_tolerance) {
                finalRGB = u_dstIronC;
            } else if (u_swapIron && distance(rgb, u_srcIronS) < u_tolerance) {
                finalRGB = u_dstIronS;
            }

            // 2. Apply Judgement Tint if active
            if (u_judgementActive) {
                float strength = u_strength * u_weight;
                if (strength > 0.0001) {
                    vec3 hsv = rgb2hsv(finalRGB);
                    float greenness = clamp(finalRGB.g - max(finalRGB.r, finalRGB.b), 0.0, 1.0);
                    float guard = mix(1.0, 1.0 - u_greenGuard, greenness);
                    float hueDiff = u_targetHue - hsv.x;
                    if (hueDiff > 0.5) hueDiff -= 1.0; else if (hueDiff < -0.5) hueDiff += 1.0;
                    hsv.x += hueDiff * u_hueBlend * strength * guard;
                    if (hsv.x < 0.0) hsv.x += 1.0; else if (hsv.x > 1.0) hsv.x -= 1.0;
                    float diff = u_targetHue - hsv.x;
                    if (diff > 0.5) diff -= 1.0; else if (diff < -0.5) diff += 1.0;
                    float ad = abs(diff);
                    float k = smoothstep(0.12, 0.38, ad);
                    float desatAmt = u_desat * strength * k;
                    hsv.y = clamp(hsv.y + u_satGain * strength - desatAmt, 0.0, 1.0);
                    float preserve = smoothstep(0.0, 1.0, hsv.z);
                    float lift = 0.03 * strength * (1.0 - preserve * u_highlightPreserve);
                    hsv.z = clamp(mix(hsv.z, 0.6, lift), 0.0, 1.0);
                    finalRGB = hsv2rgb(hsv);
                    float lumaOut = dot(finalRGB, vec3(0.299, 0.587, 0.114));
                    float redLift = u_redBias * strength * smoothstep(0.15, 0.85, 1.0 - lumaOut);
                    finalRGB.r = clamp(finalRGB.r + redLift, 0.0, 1.0);
                    finalRGB = mix(finalRGB, u_fogColor, u_fogAmt * strength);
                    finalRGB = mix(finalRGB, finalRGB, 0.06 * strength); // detailMix
                }
            }

            // 3. Apply Poison Tint (Sickly Muddy Green)
            if (u_poisonStrength > 0.001) {
                vec3 sicklyGreen = vec3(0.22, 0.42, 0.08);
                vec3 multiplied = finalRGB * sicklyGreen * 1.5;
                finalRGB = mix(finalRGB, multiplied, u_poisonStrength * 0.85);
                finalRGB.g += u_poisonStrength * 0.06 * (1.0 - u_poisonStrength * 0.5);
            }

            // 4. Apply Chill Tint (Blue Filter)
            if (u_chillStrength > 0.001) {
                vec3 chillColor = vec3(0.1, 0.35, 1.0);
                vec3 tinted = finalRGB * chillColor * 2.1;
                finalRGB = mix(finalRGB, tinted, u_chillStrength * 0.7);
            }

            // 5. Apply Time Stop Grayscale
            float tsMask = 1.0;
            if (u_ts_active) {
                float dist = distance(sc, u_ts_center);
                float edge = smoothstep(u_ts_radius, u_ts_radius + u_ts_softness, dist);
                tsMask = 1.0 - edge;
            }
            float grayAmt = u_grayscale * tsMask;
            if (grayAmt > 0.001) {
                float gray = dot(finalRGB, vec3(0.299, 0.587, 0.114));
                finalRGB = mix(finalRGB, vec3(gray), grayAmt);
            }

            return vec4(finalRGB, texel.a) * color;
        }
    ]])

	return xUnitColorSwapCache
end

-- ================= 导出接口 =================

function M.reloadLanguageFonts()
	fc.sline = nil
	fc.slineKey = nil
	fc.name = nil
	fc.nameKey = nil
end

function M.getDpsDamageFont(ui)
	return getSLineFont(ui)
end

-- 波次开始前预热资源(边框图、光环图等), 返回是否全部就绪
-- [?] 第三项预热调用(uv2)的确切目标待核对。
function M.prepareWaveStartResources(ui)
	local w = ui and ui.virtual and ui.virtual.W
	local h = ui and ui.virtual and ui.virtual.H

	if not ui or not ui.virtual or not w or not h then
		w, h = love.graphics.getDimensions()
	end

	w = math.max(1, math.floor((tonumber(w) or 1) + 0.5))
	h = math.max(1, math.floor((tonumber(h) or 1) + 0.5))

	local absorb = ui and ui.battle and ui.battle.absorb or ui and ui.absorb or {}
	local borderImg = getBorderFrameImage(w, h)
	local ringImg = getRingFadeImage(w, h, (absorb.glowMaxRadiusPx or 15) + 16, math.max(1.5, (absorb.glowFalloff or 1) * 1.55))

	getPrismGlowShader()

	if love.graphics.flushBatch then
		love.graphics.flushBatch()
	end

	return borderImg ~= nil and ringImg ~= nil
end

-- 减速 debuff 的染色覆盖层
function M.drawSlowDebuffOverlay(image, quad, x, y, rot, scaleX, scaleY, ox, oy, strength, kind)
	if not image or not quad then
		return
	end

	local savedShader = love.graphics.getShader()
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local shader = getSlowShader()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setShader(shader)
	shader:send("u_time", love.timer.getTime())
	shader:send("u_slowStrength", clamp(tonumber(strength) or 1, 0, 1))

	if kind ~= "gazer" then
		shader:send("u_slowColor", {
			0.78,
			0.4,
			0.1
		})
		shader:send("u_slowEdgeColor", {
			0.95,
			0.5,
			0.1
		})
	else
		shader:send("u_slowColor", {
			0.95,
			0.62,
			0.05
		})
		shader:send("u_slowEdgeColor", {
			1,
			0.92,
			0.32
		})
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
	love.graphics.setShader(savedShader)
	love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 洞穴石化蜥蜴的石化单位(石像着色器, 带逐行扫描的垂直包围)
function M.drawCaveBasiliskPetrifiedUnit(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy, bf, state)
	if not unit or not unit._oathHelmStone and not unit._caveBasiliskPetrified or not image or not quad then
		return false
	end

	if type(state) ~= "table" then
		return false
	end

	local shader = getStoneShader()

	if not shader then
		return false
	end

	local vx, vy, vw, vh = quad.getViewport(quad)
	local iw, ih = image.getDimensions(image)
	local entry = nil

	if bf then
		if unit.side == "enemy" and bf.getUnitAssetForEnemy then
			entry = bf.getUnitAssetForEnemy(bf, unit)
		elseif bf.getUnitAssetForAlly then
			entry = bf.getUnitAssetForAlly(bf, unit)
		end
	end

	local vTop = 0
	local vBottom = vh

	if entry and entry.image == image and entry.imageData then
		entry._petrifyFrameBounds = entry._petrifyFrameBounds or {}

		if not entry._petrifyFrameBounds[quad] then
			local minRow = vh
			local maxRow = -1

			for row = 0, vh - 1 do
				for col = 0, vw - 1 do
					local _, _, _, a = entry.imageData:getPixel(vx + col, vy + row)

					if a > 0 then
						minRow = math.min(minRow, row)
						maxRow = math.max(maxRow, row)

						break
					end
				end
			end

			entry._petrifyFrameBounds[quad] = minRow <= maxRow and {
				minRow,
				maxRow + 1
			} or {
				0,
				vh
			}
		end

		local cached = entry._petrifyFrameBounds[quad]

		vBottom = cached[2]
		vTop = cached[1]
	end

	love.graphics.push("all")
	love.graphics.setShader(shader)
	shader:send("u_progress", math.max(0, math.min(1, (tonumber(state.t) or 0) / math.max(0.01, tonumber(state.riseDuration) or 1))))
	shader:send("u_facing", (unit.facing or 1) < 0 and -1 or 1)
	shader:send("u_quadRect", {
		vx / math.max(1, iw),
		vy / math.max(1, ih),
		vw / math.max(1, iw),
		vh / math.max(1, ih)
	})
	shader:send("u_frameSize", {
		vw,
		vh
	})
	shader:send("u_verticalBounds", {
		vTop,
		vBottom
	})
	shader:send("u_brightStone", {
		0.74,
		0.75,
		0.7
	})
	shader:send("u_darkStone", {
		0.24,
		0.25,
		0.25
	})
	love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
	love.graphics.pop()

	return true
end

function M.prepareWastelandPiperResources()
	return getCurseShader() ~= nil
end

-- 荒原笛手魅惑单位的染色重绘
function M.drawWastelandPiperCharmedUnit(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	local charm = unit and (unit._wastelandPiperCharm or unit._tricksterCharm)

	if type(charm) ~= "table" or not image or not quad then
		return false
	end

	local shader = getCurseShader()

	if not shader then
		return false
	end

	local vx, vy, vw, vh = quad:getViewport()
	local iw, ih = image:getDimensions()

	love.graphics.setShader(shader)
	shader:send("u_time", tonumber(charm.t) or 0)
	shader:send("u_quadRect", {
		vx / math.max(1, iw),
		vy / math.max(1, ih),
		vw / math.max(1, iw),
		vh / math.max(1, ih)
	})
	shader:send("u_frameSize", {
		vw,
		vh
	})
	love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
	love.graphics.setShader(love.graphics.getShader())

	return true
end

function M.prepareSuccubusTemptResources()
	return getTemptShader() ~= nil
end

-- 魅魔诱惑单位的染色重绘
function M.drawSuccubusTemptedUnit(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if type(unit and unit._succubusCharm) ~= "table" or not image or not quad then
		return false
	end

	local shader = getTemptShader()

	if not shader then
		return false
	end

	local charm = unit._succubusCharm
	local vx, vy, vw, vh = quad:getViewport()
	local iw, ih = image:getDimensions()

	love.graphics.setShader(shader)
	shader:send("u_time", tonumber(charm.t) or 0)
	shader:send("u_quadRect", {
		vx / math.max(1, iw),
		vy / math.max(1, ih),
		vw / math.max(1, iw),
		vh / math.max(1, ih)
	})
	shader:send("u_frameSize", {
		vw,
		vh
	})
	love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
	love.graphics.setShader(love.graphics.getShader())

	return true
end

function M.prepareClassSelectionResources()
	return getSunSprite() ~= nil
end

-- 职业选择界面的阳光(使用预热好的太阳精灵图)
function M.drawClassSelectSunlight(x, y, scale, alpha, rot)
	if alpha <= 0 then
		return
	end

	local img = sc.sunSprite

	if not img then
		return
	end

	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("add", "alphamultiply")

	local size = 130 * scale
	local iw, ih = img:getDimensions()

	love.graphics.setShader()
	love.graphics.setColor(1, 1, 1, alpha)
	love.graphics.draw(img, x, y, -(rot or 0) * 0.3, size / iw, size / ih, iw * 0.5, ih * 0.5)
	love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	love.graphics.setColor(1, 1, 1, 1)
end

-- 职业卡上单位的年级辉光/箔面特效
function M.drawClassCardUnitEffects(ui, card, image, quad, x, y, scaleX, scaleY, alpha)
	if not image or not quad then
		return
	end

	local gradeKey = normalizeGradeKey(card and card.grade or "normal")
	local jackpot = card and card.jackpot5th == true or gradeKey == "prism"
	local now = love.timer.getTime()
	local alphaFactor = alpha or 1

	if alphaFactor <= 0.01 then
		return
	end

	local texelX = 1 / (math.max(1, image.getWidth(image)) * math.max(0.001, math.abs(scaleX)))
	local texelY = 1 / (math.max(1, image.getHeight(image)) * math.max(0.001, math.abs(scaleY)))
	local frameUV = quadRectOf(image, quad)

	if not jackpot then
		local glowColor, glowAlpha = nil

		if gradeKey == "special" then
			glowAlpha = 0.85
			glowColor = {
				0.9411764705882353,
				0.30980392156862746,
				0.8470588235294118
			}
		elseif gradeKey == "advanced" then
			glowAlpha = 0.85
			glowColor = {
				0.32,
				0.68,
				0.42
			}
		elseif gradeKey == "rare" then
			glowAlpha = 0.85
			glowColor = {
				0.24,
				0.48,
				0.76
			}
		elseif gradeKey == "legendary" then
			glowAlpha = 0.85
			glowColor = {
				0.79,
				0.6,
				0.12
			}
		end

		local shader = exportGradeGlowShader()

		if glowColor and shader then
			love.graphics.setShader(shader)
			shader:send("texelStep", {
				texelX,
				texelY
			})
			shader:send("glowColor", {
				glowColor[1],
				glowColor[2],
				glowColor[3],
				(glowAlpha or 0.85) * alphaFactor
			})
			shader:send("threshold", 0.01)
			shader:send("radiusPx", 3)
			shader:send("u_frameUV", frameUV)
			shader:send("u_time", now)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(image, quad, x, y, 0, scaleX, scaleY)
			love.graphics.setShader()
		end
	else
		local shader = exportPrismGlowShader()

		if shader then
			local foilCfg = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}
			local angle = (foilCfg.angleDeg or 20) * math.pi / 180

			love.graphics.setShader(shader)
			shader:send("texelStep", {
				texelX,
				texelY
			})
			shader:send("threshold", 0.01)
			shader:send("radiusPx", 3)
			shader:send("u_frameUV", frameUV)
			shader:send("u_time", now)
			shader:send("u_alpha", 0.92 * alphaFactor)
			shader:send("u_dir", {
				math.cos(angle),
				math.sin(angle)
			})
			shader:send("u_cycle", foilCfg.cycleSec or 4)
			shader:send("u_scale", foilCfg.scale or 2.5)
			shader:send("u_colorGain", 1.25)
			shader:send("u_saturation", 1.6)
			shader:send("u_mixBP", (foilCfg.mixBP or 0.55) * 0.3)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(image, quad, x, y, 0, scaleX, scaleY)
			love.graphics.setShader()
		end
	end

	love.graphics.setColor(1, 1, 1, alphaFactor)
	love.graphics.draw(image, quad, x, y, 0, scaleX, scaleY)
	love.graphics.setColor(1, 1, 1, 1)

	local foilCfg = ui and ui.battle and (ui.battle.legendaryFoil or ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}
	local foilShader = nil

	if jackpot then
		foilShader = exportPrismFoilShader()
	elseif gradeKey == "legendary" then
		foilShader = exportLegendaryFoilShader()
	elseif gradeKey == "advanced" or gradeKey == "rare" then
		foilShader = exportTintedFoilShader()
	end

	if foilShader then
		local angle = (foilCfg.angleDeg or 20) * math.pi / 180
		local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

		love.graphics.setShader(foilShader)
		foilShader:send("u_time", now)
		foilShader:send("u_alpha", (foilCfg.alpha ~= nil and foilCfg.alpha or 0.2) * alphaFactor)
		foilShader:send("u_dir", {
			math.cos(angle),
			math.sin(angle)
		})
		foilShader:send("u_cycle", foilCfg.cycleSec or 4)
		foilShader:send("u_scale", foilCfg.scale or 2.5)

		local grain = foilCfg.grain or {}
		local film = foilCfg.film or {}

		foilShader:send("u_grainScale", grain.scale or 3)
		foilShader:send("u_grainAmp", grain.amp or 0.2)
		foilShader:send("u_filmFreq", film.freq or 2)
		foilShader:send("u_filmAmp", film.amp or 0.25)
		foilShader:send("u_specular", foilCfg.specular or 0.35)
		foilShader:send("u_fresnelPow", foilCfg.fresnelPow or 2.5)
		foilShader:send("u_colorGain", foilCfg.colorGain or 1)
		foilShader:send("u_saturation", foilCfg.saturation or 1)
		foilShader:send("u_frameUV", quadRectOf(image, quad))

		if foilShader:hasUniform("u_mixBP") then
			foilShader:send("u_mixBP", foilCfg.mixBP or 0.55)
		end

		if gradeKey == "advanced" or gradeKey == "rare" then
			local tintLo, tintHi, sweepLo, sweepHi

			if gradeKey ~= "advanced" then
				tintHi = {
					0.55,
					0.78,
					1
				}
				tintLo = {
					0.24,
					0.48,
					0.76
				}
				sweepHi = {
					0.8,
					0.95,
					1
				}
				sweepLo = {
					0.45,
					0.7,
					0.95
				}
			else
				tintHi = {
					0.65,
					0.92,
					0.7
				}
				tintLo = {
					0.32,
					0.68,
					0.42
				}
				sweepHi = {
					0.85,
					1,
					0.9
				}
				sweepLo = {
					0.55,
					0.9,
					0.7
				}
			end

			foilShader.send(foilShader, "u_tintLo", tintLo)
			foilShader.send(foilShader, "u_tintHi", tintHi)
			foilShader.send(foilShader, "u_sweepLo", sweepLo)
			foilShader.send(foilShader, "u_sweepHi", sweepHi)
			foilShader.send(foilShader, "u_pulseAmp", 0)
			foilShader.send(foilShader, "u_pulseHz", 0)
			foilShader.send(foilShader, "u_pulseSharpness", 2)
			foilShader.send(foilShader, "u_pulseMin", 0.65)
			foilShader.send(foilShader, "u_sweepEnable", 1)
		end

		love.graphics.setColor(1, 1, 1, alphaFactor)

		if savedBlendAlpha ~= nil then
			love.graphics.setBlendMode("add", "alphamultiply")
		else
			love.graphics.setBlendMode("add")
		end

		love.graphics.draw(image, quad, x, y, 0, scaleX, scaleY)
		love.graphics.setShader()

		if savedBlendAlpha ~= nil then
			love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
		else
			love.graphics.setBlendMode(savedBlend)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end
end

-- ================= 特效添加接口 =================
-- 地震状态(时长/漂移时长/时钟/震级): add 时钟 = 时长, 随后递减
local qk = { dur = 0, floatDur = 0, clock = 0, magnitude = 0 }

function M.addOverdriveEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "slice",
		dur = 0.3,
		x = x,
		y = y
	})
end

function M.addSoulExtractEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "soul_extract",
		dur = 0.4,
		x = x,
		y = y
	})
end

function M.addKnockbackEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "knockback",
		dur = 0.35,
		x = x,
		y = y
	})
end

function M.addBashEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "bash",
		dur = 0.3,
		x = x,
		y = y
	})
end

function M.addPoisonTickEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "poison_tick",
		dur = 0.35,
		x = x,
		y = y
	})
end

function M.addBleedSlashEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "bleed_slash",
		dur = 0.3,
		x = x,
		y = y
	})
end

function M.addBleedTickEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "bleed_tick",
		dur = 0.4,
		x = x,
		y = y
	})
end

function M.addRuinTickEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "ruin_tick",
		dur = 0.5,
		x = x,
		y = y
	})
end

function M.addBloodSurgeHitEffect(unit)
	if not unit then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "blood_surge_hit",
		dur = 0.28,
		x = unit._hpBarX or unit.x or 0,
		y = unit._hpBarY and unit._hpBarY - 6 or (unit.y or 0) - 20
	})
end

function M.addBloodPriceTickEffect(unit)
	if not unit then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "blood_price_tick",
		dur = 0.26,
		x = unit._hpBarX or unit.x or 0,
		y = unit._hpBarY and unit._hpBarY - 6 or (unit.y or 0) - 20
	})
end

function M.addBloodMistBurst(x, y, s)
	if x == nil or y == nil then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "blood_mist",
		dur = 0.22,
		x = x,
		y = y,
		s = s or 1
	})
end

function M.addBloodAxeTrail(x, y, dir)
	if x == nil or y == nil then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "blood_axe_trail",
		dur = 0.28,
		x = x,
		y = y,
		dir = dir or 1
	})
end

function M.addBloodPriceHitX(x, y, s)
	if x == nil or y == nil then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "blood_price_hit_x",
		dur = 0.22,
		x = x,
		y = y,
		s = s or 1
	})
end

function M.addSlamHitEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListB, {
		t = 0,
		type = "slam_hit",
		dur = 0.5,
		x = x,
		y = y
	})
end

function M.addShockwaveEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListB, {
		t = 0,
		type = "shockwave_hit",
		dur = 0.5,
		x = x,
		y = y
	})
end

function M.addArcaneCoreEffect(x, y, dur)
	local effect = {
		t = 0,
		type = "arcane_core",
		alive = true,
		x = x,
		y = y,
		dur = dur or 2
	}

	table.insert(effectListB, effect)

	return effect
end

function M.addArcaneOrbEffect(x1, y1, x2, y2, target)
	local effect = {
		type = "arcane_orb",
		t = 0,
		dur = 0.8,
		x1 = x1,
		y1 = y1,
		x2 = x2,
		y2 = y2,
		target = target
	}

	table.insert(effectListA, effect)

	return effect
end

function M.addArcaneExplodeEffect(x, y)
	table.insert(effectListA, {
		t = 0,
		type = "arcane_explode",
		dur = 0.35,
		x = x,
		y = y
	})
end

function M.addCrushingSlamHitEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListB, {
		t = 0,
		type = "crushing_slam_hit",
		dur = 0.5,
		x = x,
		y = y
	})
end

function M.addCrushingShockwaveEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListB, {
		t = 0,
		type = "crushing_shockwave_hit",
		dur = 0.5,
		x = x,
		y = y
	})
end

function M.addEarthquakeEffect(dur, floatDur, bf, area)
	-- [?] vfx 配置来源表待核对(暂按 constants)。
	local cfg = constants.vfx.earthquake

	qk.dur = dur or cfg.duration
	qk.floatDur = floatDur or cfg.floatDuration or 1.2
	qk.clock = qk.dur
	qk.magnitude = cfg.magnitude

	require("src.ui.effects").earthquake.start(bf, area)
end

function M.preDrawBattlefield(area, bf)
	if not bf then
		return
	end

	_currentBattlefield = bf
	_currentBattleArea = area

	if (bf.timeStopT and bf.timeStopT > 0 or _timeStopPhase and _timeStopPhase ~= "idle") then
		local shader = getTimeStopShadeShader()

		if shader then
			love.graphics.setShader(shader)
			shader.send(shader, "u_strength", 1)
			applyTimeStopWaveUniforms(shader, area, bf)
		end
	end

	if qk.clock > 0 then
		love.graphics.push()

		local shakeAmp = qk.magnitude * math.max(0, 1 - (qk.dur - qk.clock) / 0.8)

		if shakeAmp > 0 and require("src.ui.screen").shake.enabled() then
			local t = love.timer.getTime() * 10

			love.graphics.translate((love.math.noise(t, 10) * 2 - 1) * shakeAmp, (love.math.noise(t, 20) * 2 - 1) * shakeAmp)
		end
	end
end

function M.drawEarthquakeAnimation(area, bf)
	if qk.clock > 0 then
		require("src.ui.effects").earthquake.draw(area, qk.dur - qk.clock, bf or _currentBattlefield, qk.dur)
	end
end

function M.postDrawBattlefield()
	_currentBattlefield = nil
	_currentBattleArea = nil

	love.graphics.setShader()

	if qk.clock > 0 then
		love.graphics.pop()
	end
end

function M.addExplosionEffect(x, y, radius, footY)
	if not x or not y then
		return
	end

	local selfDestruct = require("src.ui.effects").self_destruct

	table.insert(effectListA, {
		type = "explosion",
		t = 0,
		x = x,
		y = y,
		footY = footY,
		style = selfDestruct.STYLE,
		dur = selfDestruct.duration(selfDestruct.STYLE),
		radius = radius or 80
	})
end

function M.addAnnihilationEffect(x, y)
	if not x or not y then
		return
	end

	local dur = 0.6
	local cone = assets and assets.projectiles and assets.projectiles.FireCone

	if cone and cone.frames and cone.speed then
		dur = cone.frames * cone.speed
	end

	table.insert(effectListA, {
		t = 0,
		type = "fire_cone",
		x = x,
		y = y,
		dur = dur
	})
end

function M.addSkywardEffect(unit, st)
	if not unit or not st then
		return
	end

	local dur = (tonumber(st.dur) or 0.8) + 1
	local seed = love.math.random() * 7

	table.insert(effectListA, {
		type = "skyward",
		t = 0,
		unit = unit,
		st = st,
		x = st.x,
		y = st.y,
		dur = dur,
		seed = seed
	})
	table.insert(effectListB, {
		type = "skyward_ground",
		t = 0,
		unit = unit,
		st = st,
		x = st.x,
		y = st.y,
		dur = dur,
		seed = seed
	})
end

function M.addMeteorEffect(x, y, radius)
	if not x or not y then
		return
	end

	local meteor = require("src.ui.effects").meteor

	radius = tonumber(radius) or meteor.BLAST

	local fallDur = 1.3
	local dur = fallDur + meteor.GROUND + 0.25
	local seed = love.math.random() * 7

	table.insert(effectListA, {
		t = 0,
		type = "meteor",
		x = x,
		y = y,
		fallDur = fallDur,
		dur = dur,
		seed = seed,
		radius = radius
	})
	table.insert(effectListB, {
		t = 0,
		type = "meteor_ground",
		x = x,
		y = y,
		fallDur = fallDur,
		dur = dur,
		seed = seed,
		radius = radius
	})
end

function M.itemEffects()
	return effectListA
end

function M.addLifestealEffect(a, b, c, d, e)
	if not a or not b or not c or not d then
		return
	end

	table.insert(effectListA, require("src.ui.effects").lifesteal.new(a, b, c, d, e))
end

function M.addShadowSuckEffect(x1, y1, x2, y2)
	if not x1 or not y1 or not x2 or not y2 then
		return
	end

	local particles = {}
	local rand = love and love.math and love.math.random or math.random

	for i = 1, 7 do
		table.insert(particles, {
			delay = (i - 1) * 0.1,
			spreadX = (rand() - 0.5) * 16,
			spreadY = (rand() - 0.5) * 16,
			curve = (rand() - 0.5) * 45,
			speedOffset = 0.8 + rand() * 0.4,
			seed = rand() * 1000
		})
	end

	table.insert(effectListA, {
		type = "shadow_suck",
		t = 0,
		_shadowConsumed = false,
		dur = 0.85,
		x1 = x1,
		y1 = y1,
		x2 = x2,
		y2 = y2,
		pData = particles
	})
end

function M.addBlindEffect(x, y)
	if not x or not y then
		return
	end
end

function M.addChainEffect(x1, y1, x2, y2)
	if not x1 or not y1 or not x2 or not y2 then
		return
	end

	table.insert(effectListA, {
		type = "chain",
		t = 0,
		dur = 0.48,
		x1 = x1,
		y1 = y1,
		x2 = x2,
		y2 = y2
	})
end

function M.addExecuteEffect(x, y)
	if not x or not y then
		return
	end

	table.insert(effectListA, {
		t = 0,
		type = "execute",
		dur = 1.2,
		x = x,
		y = y,
		icon = require("src.ui.imprint"):getShortIconImage("execute")
	})
end

function M.getCurrentTargetDPIScale()
	if not love or not love.graphics or not love.graphics.getCanvas then
		return 1
	end

	local canvas = love.graphics.getCanvas()

	if not canvas or not canvas.getDPIScale then
		return 1
	end

	local ok, scale = pcall(canvas.getDPIScale, canvas)

	if not ok then
		return 1
	end

	if (tonumber(scale) or 1) <= 0 then
		return 1
	end

	return scale
end

-- 把当前时停波前信息写入着色器 uniform(中心/半径/柔和度按 DPI 缩放)
local lastWaveArea, lastWaveBf = nil, nil

applyTimeStopWaveUniforms = function (shader, area, bf)
	if not shader then
		return
	end

	local info = timeStopWaveInfo(area or lastWaveArea, bf or lastWaveBf)

	if shader:hasUniform("u_ts_active") then
		shader:send("u_ts_active", info and true or false)
	end

	if not info then
		return
	end

	local dpi = M.getCurrentTargetDPIScale()

	if shader.hasUniform(shader, "u_ts_center") then
		shader.send(shader, "u_ts_center", {
			info.cx * dpi,
			info.cy * dpi
		})
	end

	if shader.hasUniform(shader, "u_ts_radius") then
		shader.send(shader, "u_ts_radius", info.radius * dpi)
	end

	if shader.hasUniform(shader, "u_ts_softness") then
		shader.send(shader, "u_ts_softness", info.softness * dpi)
	end
end

M.applyTimeStopWaveUniforms = applyTimeStopWaveUniforms

function M.isTimeStopAnimBlocking()
	return ts.phase == "in" or ts.phase == "out"
end

function M.addTimeStopEffect(source, cx, cy)
	-- [?] 原稿将入参写入两个用途未明的局部量(ts.a/ts.b); 相位机与波前时长经行为测试标定为固定 1。
	ts.a = source
	ts.b = source
	ts.phase = "in"
	ts.elapsed = 0

	if cx and cy then
		ts.center = {
			cx,
			cy
		}
	else
		ts.center = nil
	end
end

-- 战斗每帧更新: 血迹拖尾、时停相位机、特效列表、吸血/冲击/朝向等单位状态
-- [?] 两个递减计时器(ts.c/D)与面积缓存的确切用途待核对。
local battleTimeAcc = 0
local majestyLevelState = 0
local hopStartT = 0
local hopDur = 1
local fb = { img = nil, quads = {} }

function M.updateBattle(dt, bf)
	if bf and bf.enemies then
		local step = dt or 0

		for _, enemy in ipairs(bf.enemies) do
			if isBloodAssassinUnit(enemy) then
				local inArea = true
				local area = bf.area

				if area and area.x and area.w then
					inArea = enemy.x <= area.x + area.w + 20
				end

				if inArea and not enemy._bloodScentUsed and not enemy.dying then
					enemy._bloodTrailAlpha = math.min(1, (enemy._bloodTrailAlpha or 0) + step * 1.5)
				else
					enemy._bloodTrailAlpha = math.max(0, (enemy._bloodTrailAlpha or 0) - step * 2)
				end
			end
		end
	end

	if not bf or not bf.allies then
		return
	end

	local tsActive = bf.timeStopT and bf.timeStopT > 0

	if qk.clock > 0 then
		qk.clock = math.max(0, qk.clock - (dt or 0))
	end

	battleTimeAcc = battleTimeAcc + (dt or 0)

	local majesty = 0

	for _, ally in ipairs(bf.allies) do
		if ally and ally.alive and not ally.dying and ally.imprints then
			for _, imprint in pairs(ally.imprints) do
				if imprint.id == "majesty" then
					majesty = math.max(majesty, imprint.level or 1)
				end
			end
		end
	end

	-- [?] 该值(盟友最高 majesty 等级)的消费者待核对。
	majestyLevelState = majesty

	if ts.c > 0 then
		ts.c = math.max(0, ts.c - dt)
	end

	if ts.d > 0 then
		ts.d = math.max(0, ts.d - dt)
	end

	if ts.phase ~= "idle" then
		if ts.phase == "in" then
			ts.elapsed = ts.elapsed + dt

			if ts.elapsed >= (ts.inDur or 0) then
				ts.phase = "hold"
				ts.elapsed = 0
			end
		elseif ts.phase == "hold" then
			if not tsActive and bf and (bf.timeStopT or 0) <= 0 then
				ts.phase = "out"
				ts.elapsed = 0
			end
		elseif ts.phase == "out" then
			ts.elapsed = ts.elapsed + dt

			if ts.elapsed >= (ts.outDur or 0) then
				ts.phase = "idle"
				ts.elapsed = 0
				ts.center = nil
			end
		end
	elseif tsActive then
		ts.phase = "hold"
		ts.elapsed = 0
	end

	for i = #effectListA, 1, -1 do
		local effect = effectListA[i]

		effect.t = effect.t + dt

		if effect.type == "lifesteal" then
			require("src.ui.effects").lifesteal.update(effect)
		end

		if effect.dur <= effect.t then
			table.remove(effectListA, i)
		end
	end

	for i = #effectListB, 1, -1 do
		local effect = effectListB[i]

		effect.t = effect.t + dt

		if effect.dur <= effect.t then
			table.remove(effectListB, i)
		end
	end

	for _, ally in ipairs(bf.allies) do
		if ally and ally._lifestealGlow then
			require("src.ui.effects").lifesteal.tick(ally, dt)
		end

		if ally and ally._lifestealSpritePulse then
			local pulse = ally._lifestealSpritePulse

			pulse.t = (pulse.t or 0) + dt

			if pulse.t >= (pulse.dur or 0.16) then
				ally._lifestealSpritePulse = nil
			end
		end

		if ally and ally.alive and not ally.dying then
			if ally._impactSquash then
				ally._impactSquash.t = (ally._impactSquash.t or 0) + dt

				if (ally._impactSquash.t or 0) >= (ally._impactSquash.dur or 0.2) then
					ally._impactSquash = nil
				end
			end

			if ally._overdriveActive then
				ally._overdriveAuraT = (ally._overdriveAuraT or 0) + dt
			else
				ally._overdriveAuraT = nil
			end

			if (ally.fearT or 0) > 0 then
				ally.facing = -1
			elseif not (ally.anim and (ally.anim.name == "attack" or ally.anim.name == "attack2" or ally.anim.name == "attack3")) then
				if ally.facing == nil then
					local target = ally.target

					if ally.target and target.x and ally.x and target.alive and not target.dying then
						ally.facing = target.x < ally.x and -1 or 1
					else
						ally.facing = 1
					end
				end
			elseif ally._attackFacing then
				ally.facing = ally._attackFacing
			end
		elseif ally and ally.alive and ally.dying and ally._overdriveActive then
			ally._overdriveAuraT = (ally._overdriveAuraT or 0) + dt
		end
	end

	if bf.enemies then
		for _, enemy in ipairs(bf.enemies) do
			if enemy and enemy._lifestealGlow then
				require("src.ui.effects").lifesteal.tick(enemy, dt)
			end

			if enemy and enemy._lifestealSpritePulse then
				local pulse = enemy._lifestealSpritePulse

				pulse.t = (pulse.t or 0) + dt

				if pulse.t >= (pulse.dur or 0.16) then
					enemy._lifestealSpritePulse = nil
				end
			end

			if enemy and enemy.alive and not enemy.dying then
				if enemy._impactSquash then
					enemy._impactSquash.t = (enemy._impactSquash.t or 0) + dt

					if (enemy._impactSquash.t or 0) >= (enemy._impactSquash.dur or 0.2) then
						enemy._impactSquash = nil
					end
				end

				if (enemy.fearT or 0) > 0 then
					enemy.facing = 1
				elseif not (enemy.anim and (enemy.anim.name == "attack" or enemy.anim.name == "attack2" or enemy.anim.name == "attack3")) and enemy.facing == nil then
					local target = enemy.target

					if not enemy.target or not target.x or not enemy.x or not target.alive or not not target.dying then
						enemy.facing = -1
					else
						enemy.facing = enemy.x < target.x and 1 or -1
					end
				end
			end
		end
	end
end

function M.unitCleanup(unit)
	if unit and unit._render2Pushed then
		love.graphics.pop()

		unit._render2Pushed = false
	end

	if tsContext and (tsContext.timeStopT or 0) > 0 and unitHasImprint(unit, "timeless") then
		local shader = getTimeStopShadeShader()

		if shader then
			love.graphics.setShader(shader)
			shader.send(shader, "u_strength", 1)
			M.applyTimeStopWaveUniforms(shader)
		end
	end

	if unit then
		unit._useManualCleanup = false
	end
end

function M.getUnitVisualScale(unit, size)
	local scale = math.max(0.1, tonumber(unit and unit.demonLordDominionScale) or 1)
	local elite = unit and unit.endlessElite

	if unit and elite and not elite.boss then
		scale = scale * math.max(0.1, tonumber(elite.scale) or 1)
	elseif unit and unit.endlessSplitChild then
		scale = scale * 0.75
	end

	if math.abs(scale - 1) > 0.0001 then
		local visual = shrinkImprint.getVisualScale(unit) * scale
		local density = math.max(1, tonumber(size) or 32) / 32 * math.max(0.01, tonumber(rawget(_G, "__slotGameplayCanvasDensity")) or 1)

		if density < 3.9999 then
			return visual
		end

		return math.max(0.1, math.max(1, math.floor(density * visual + 0.5)) / density)
	end

	return shrinkImprint.getPixelPerfectVisualScale(unit, size, rawget(_G, "__slotGameplayCanvasDensity"))
end

function M.getUnitDominionVisualScale(unit, size)
	local scale = math.max(0.1, tonumber(unit and unit.demonLordDominionScale) or 1)

	if math.abs(scale - 1) <= 0.0001 then
		return 1
	end

	local density = math.max(1, tonumber(size) or 32) / 32 * math.max(0.01, tonumber(rawget(_G, "__slotGameplayCanvasDensity")) or 1)

	if density < 3.9999 then
		return scale
	end

	return math.max(0.1, math.max(1, math.floor(density * scale + 0.5)) / density)
end

function M.getUnitShadowScale(unit, size, mul)
	return (tonumber(mul) or 1) * M.getUnitVisualScale(unit, size)
end

getUnitScalePoofBounds = function (unit, image, quad)
	if not quad then
		return nil
	end

	local entry = resolveCheckedAsset(unit, image)
	local bounds = entry and ({
		findQuadBounds(entry, quad)
	})[1]

	if entry and bounds and (bounds.w or 0) > 0 and (bounds.h or 0) > 0 then
		return bounds
	end

	if entry and entry.bounds and entry.bounds.idle and entry.bounds.idle[1] then
		local idle = entry.bounds.idle[1]

		if (idle.w or 0) > 0 and (idle.h or 0) > 0 then
			return idle
		end
	end

	local vx, vy, vw, vh = quad.getViewport(quad)

	return {
		x = 0,
		y = 0,
		w = vw,
		h = vh
	}
end

M.getUnitScalePoofBounds = getUnitScalePoofBounds

-- 单位绘制前: 按视觉缩放/冲击挤压/吸血脉冲等计算变换并 push
-- [?] 跳跃三元组与锚点模式切换量的确切来源待核对。
function M.drawUnitWrapperPre(unit, bf)
	if not unit then
		return
	end

	if tsContext and (bf and (bf.timeStopT or 0) > 0) and unitHasImprint(unit, "timeless") then
		love.graphics.setShader()
	end

	if unit.dying or unit.revivedAlready then
		love.graphics.setColor(1, 1, 1, 0)
	end

	local visualScale = (unit.enlargeScale or 1) * M.getUnitVisualScale(unit, bf)
	local hopY = 0

	if hopStartT > 0 and battleTimeAcc - hopStartT < hopDur then
		local hopK = (battleTimeAcc - hopStartT) / hopDur

		hopY = -24 * 4 * hopK * (1 - hopK)
	end

	local roarY = 0
	local roarSX, roarSY = 1, 1
	local recoilX = 0
	local squashSX, squashSY = 1, 1
	local pulseSX, pulseSY = 1, 1
	local roar = unit._emperorsRoarFollowup

	if roar and unit.anim and unit.anim.name == "attack" then
		local frame = unit.anim.frame or 1
		local peakY = roar.peakY or 6

		if not roar.released then
			local squashX = roar.squashX or 0.04
			local squashY = roar.squashY or 0.08

			if frame < 5 then
				local squashDur = math.max(0.001, roar.squashDur or 0.06)
				local k = 0

				if frame == 4 then
					k = smoothstep((unit.anim.t or 0) / squashDur)
				end

				roarSX = 1 + squashX * k
				roarSY = 1 - squashY * k
			else
				local k = smoothstep((roar.holdT or 0) / math.max(0.001, roar.riseDur or 0.08))

				roarY = -peakY * k
				roarSX = 1 + squashX * (1 - k)
				roarSY = 1 - squashY * (1 - k)
			end
		else
			roarY = -peakY * (1 - smoothstep((roar.releaseT or 0) / math.max(0.001, roar.fallDur or 0.12)))
		end
	end

	local squash = unit._impactSquash

	if squash then
		local dur = squash.dur or 0.2
		local t = squash.t or 0
		local squashX = squash.squashX or 0.16
		local squashY = squash.squashY or 0.24
		local recoil = squash.recoilX or 0
		local dir = squash.dir or 1
		local k = clamp(t / math.max(0.001, dur), 0, 1)

		if k < 0.35 then
			local e = smoothstep(k / 0.35)

			squashSX = 1 + squashX * e
			squashSY = 1 - squashY * e
			recoilX = dir * recoil * e
		else
			local e = smoothstep((k - 0.35) / 0.65)

			squashSX = 1 + squashX + (1 - squashX * 0.35 - (1 + squashX)) * e
			squashSY = 1 - squashY + (1 + squashY * 0.18 - (1 - squashY)) * e
			recoilX = dir * recoil * (1 - e)
		end
	end

	if unit._lifestealSpritePulse then
		pulseSX, pulseSY = require("src.ui.effects").lifesteal.pulseScale(unit._lifestealSpritePulse)
	end

	if unit._render2Pushed then
		return
	end

	if math.abs(visualScale - 1) > 0.001 or hopY ~= 0 or roarY ~= 0 or math.abs(roarSX - 1) > 0.001 or math.abs(roarSY - 1) > 0.001 or math.abs(squashSX - 1) > 0.001 or math.abs(squashSY - 1) > 0.001 or math.abs(recoilX) > 0.001 or math.abs(pulseSX - 1) > 0.001 or math.abs(pulseSY - 1) > 0.001 then
		love.graphics.push()

		local baseSize = bf or 32

		if (tonumber(unit.demonLordDominionScale) or 1) > 1.0001 then
			local skin = unit.skin or unit.unit and unit.unit.skin
			local entry = skin and assets and assets.units and assets.units[skin] or nil

			if entry and tonumber(entry.frameH) then
				baseSize = entry.frameH * math.max(1, math.floor(baseSize / 32 + 0.5))
			end
		end

		local anchorX = math.floor(unit.x or 0)
		local anchorY = math.floor((unit.y or 0) + baseSize * 0.5)

		-- [?] 锚点取整模式的切换量(草稿 slot4)待核对, 暂按单位 scale 字段。
		if math.abs((unit.scale or 1) - 1) > 0.001 then
			anchorX = math.floor((unit.x or 0) + 0.5)
			anchorY = math.floor((unit.y or 0) + 0.5) + math.floor(baseSize * 0.5 + 0.5)
		end

		if bf and bf.entityFootPoint then
			local _, footY = bf.entityFootPoint(bf, unit, bf)

			if footY then
				anchorY = math.floor(footY + 0.5)
			end
		end

		love.graphics.translate(anchorX + recoilX, anchorY + hopY + roarY)

		local totalSX = visualScale * roarSX * squashSX * pulseSX
		local totalSY = visualScale * roarSY * squashSY * pulseSY

		if math.abs(totalSX - 1) > 0.001 or math.abs(totalSY - 1) > 0.001 then
			love.graphics.scale(totalSX, totalSY)
		end

		love.graphics.translate(-anchorX, -anchorY)

		unit._render2Pushed = true
		unit._useManualCleanup = true
	end
end

-- 单位本体绘制前的各类光效(胜利信号/太空猎手/星光圣骑士/巫师/君主光环/威严火焰/欺诈残影/守护爆发等)
function M.drawUnitOverdrivePre(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if not unit or unit.dying and not unit.reviving then
		return
	end

	if unit.endlessBoss then
		require("src.ui.effects").endless_look.drawPre(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	local vx, vy, vw, vh = quad:getViewport()
	local enlarge = unit.enlargeScale or 1

	if not unit._render2Pushed and enlarge > 1.001 then
		love.graphics.push()

		local anchorX = x + (vw * 0.5 - (ox or 0)) * scaleX
		local anchorY = y + (vh - (oy or 0)) * scaleY

		love.graphics.translate(anchorX, anchorY)
		love.graphics.scale(enlarge, enlarge)
		love.graphics.translate(-anchorX, -anchorY)

		unit._render2Pushed = true
	end

	if unit._lastOverdrivePreFrame == (_G.frameCount or 0) then
		return
	end

	unit._lastOverdrivePreFrame = _G.frameCount or 0

	if unit._victorySignalFX or unit._victorySignalT then
		require("src.ui.effects").victory_signal.drawBehind(unit, resolveCheckedAsset(unit, image), quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit._spaceHunterGravityRange or unit._suppressiveRound or unit._shatterCannon then
		require("src.ui.effects").space_hunter.drawBehind(unit, image, quad, x, y, scaleX, scaleY, ox, oy, resolveCheckedAsset(unit, image))
	end

	if unit._starlightTheft and quad then
		require("src.ui.effects").starlight_paladin.drawUnitBehind(unit, image, quad, x, y, scaleX, scaleY, ox, oy)
	end

	if (unit._spaceWizardExchangeMotion or unit._spaceWizardLanded) and quad then
		require("src.ui.effects").space_wizard.drawUnitBehind(unit, image, quad, x, y, scaleX, scaleY, ox, oy)
	end

	local entry = resolveCheckedAsset(unit, image)
	local centerX = vw / 2
	local centerY = vh / 2

	if not entry or not entry.bounds or not entry.bounds.idle or not entry.bounds.idle[1] then
		local foundX, foundY = quadCenterFor(entry, quad)

		if foundX then
			centerY = foundY
			centerX = foundX
		end
	else
		local idle = entry.bounds.idle[1]

		centerX = idle.x + idle.w * 0.5
		centerY = idle.y + idle.h * 0.5
	end

	local hasMajesty = unitHasImprint(unit, "majesty")

	if unitHasImprint(unit, "overlord") and not unit.isShadowMinion and image and quad then
		require("src.ui.effects").overlord_aura.draw(image, quad, x, y, scaleX, scaleY, ox, oy, entry, battleTimeAcc, nil, timeStopGrayAmount(unit))
	end

	if hasMajesty then
		if fb.img == nil then
			local ok, img = pcall(love.graphics.newImage, "src/sprites/projectile/fireback.png")

			if not ok or not img then
				fb.img = false
			else
				img.setFilter(img, "nearest", "nearest")

				local iw, ih = img.getDimensions(img)

				for i = 0, 7 do
					fb.quads[i + 1] = love.graphics.newQuad(i * 24, 0, 24, 40, iw, ih)
				end

				fb.img = img
			end
		end

		if fb.img and hasMajesty then
			local frameQuad = fb.quads[math.floor(battleTimeAcc * 10) % 8 + 1]

			love.graphics.push()
			love.graphics.translate(x, y)
			love.graphics.rotate(rot or 0)
			love.graphics.scale(scaleX or 1, scaleY or 1)
			love.graphics.translate(-(ox or 0), -(oy or 0))

			local shader = getBlueFireShader()

			love.graphics.setShader(shader)

			if shader:hasUniform("u_grayscale") then
				shader:send("u_grayscale", timeStopGrayAmount(unit))
			end

			M.applyTimeStopWaveUniforms(shader)
			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.8, 0.9, 1, 0.45)
			love.graphics.draw(fb.img, frameQuad, require("src.ui.widgets").sprite_anchor.idleFootX(entry) or centerX, centerY - 10, 0, 1, 1, 12, 20)
			love.graphics.setShader()
			love.graphics.setBlendMode("alpha")
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.pop()
		end
	end

	if (unit.skin == "DeceiverForm2" or unit.deceiverForm == 2 or unit.form == 2 or unit._deceiverChanged == true) and image and quad then
		local now = love.timer.getTime()
		local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
		local savedR, savedG, savedB, savedA = love.graphics.getColor()

		unit._trailHistory = unit._trailHistory or {}

		local history = unit._trailHistory
		local frameCount = _G.frameCount or 0

		if not history.lastFrame or history.lastFrame ~= frameCount then
			local entryRec = history[12] or {}

			for i = math.min(#history + 1, 12), 2, -1 do
				history[i] = history[i - 1]
			end

			entryRec.y = y
			entryRec.x = x
			entryRec.quad = quad
			entryRec.sy = scaleY
			entryRec.sx = scaleX
			history[1] = entryRec
			history.lastFrame = frameCount
		end

		love.graphics.setBlendMode("add", "alphamultiply")

		local shader = getTintShader()

		if shader then
			love.graphics.setShader(shader)

			if shader.hasUniform(shader, "u_grayscale") then
				shader.send(shader, "u_grayscale", 0)
			end

			if shader.hasUniform(shader, "u_ts_active") then
				shader.send(shader, "u_ts_active", false)
			end

			local trail8 = history[8]

			if trail8 and trail8.quad then
				shader:send("u_color", {
					0.85,
					0.05,
					0.15,
					0.12
				})
				love.graphics.draw(image, trail8.quad, trail8.x, trail8.y, rot or 0, trail8.sx, trail8.sy, ox, oy)
			end

			local trail4 = history[4]

			if trail4 and trail4.quad then
				shader:send("u_color", {
					0.85,
					0.05,
					0.15,
					0.24
				})
				love.graphics.draw(image, trail4.quad, trail4.x, trail4.y, rot or 0, trail4.sx, trail4.sy, ox, oy)
			end

			love.graphics.setShader()
		end

		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	local drawCX = x + (centerX - (ox or 0)) * scaleX
	local drawCY = y + (centerY - (oy or 0)) * scaleY

	if unit._bloodSurgeActive or unit.skill and unit.skill.kind == "FrenziedAssault" and (unit._aspdBuffT or 0) > 0 then
		drawBloodSurgeGhost(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	local burst = unit.guardianChallengeBurst

	if burst then
		local burstK = clamp((burst.t or 0) / math.max(0.01, burst.dur or 0.4), 0, 1)
		local fade = 1 - burstK
		local shader = getTintShader()

		if shader then
			local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

			love.graphics.setShader(shader)

			if shader.hasUniform(shader, "u_grayscale") then
				shader.send(shader, "u_grayscale", timeStopGrayAmount(unit))
			end

			M.applyTimeStopWaveUniforms(shader)

			if savedBlendAlpha == nil then
				love.graphics.setBlendMode("add")
			else
				love.graphics.setBlendMode("add", "alphamultiply")
			end

			for i = 1, 3 do
				local grow = 1 + clamp(burstK + (i - 1) * 0.08, 0, 1) * (0.18 + i * 0.07)

				shader:send("u_color", {
					0.72,
					1,
					0.68,
					fade * (0.62 - i * 0.1)
				})
				love.graphics.draw(image, quad, drawCX, drawCY, rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
			end

			love.graphics.setShader()

			if savedBlendAlpha ~= nil then
				love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
			else
				love.graphics.setBlendMode(savedBlend)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	if (unit._spaceGuardianShieldActive or unit._spaceGuardianShieldSpawnBurst) and image and quad then
		local now = love.timer.getTime()
		local shader = getTintShader()

		if shader then
			local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

			love.graphics.setShader(shader)

			if shader.hasUniform(shader, "u_grayscale") then
				shader.send(shader, "u_grayscale", timeStopGrayAmount(unit))
			end

			M.applyTimeStopWaveUniforms(shader)

			if savedBlendAlpha == nil then
				love.graphics.setBlendMode("add")
			else
				love.graphics.setBlendMode("add", "alphamultiply")
			end

			local shieldK = math.max(0, math.min(1, math.max(0, tonumber(unit._spaceGuardianShieldT) or 0) / 0.22))
			local hitK = math.max(0, math.min(1, (tonumber(unit._spaceGuardianShieldHitT) or 0) / 0.18))
			local spawnBurst = unit._spaceGuardianShieldSpawnBurst
			local spawnK = spawnBurst and math.min(1, (tonumber(spawnBurst.t) or 0) / math.max(0.01, tonumber(spawnBurst.dur) or 0.35)) or 1

			if spawnBurst and spawnK < 1 then
				local strength = (1 - spawnK) * (unit._spaceGuardianShieldActive and shieldK or 1)

				for i = 1, 3 do
					local grow = 1 + clamp(spawnK + (i - 1) * 0.08, 0, 1) * (0.28 + i * 0.12)

					shader:send("u_color", {
						i == 1 and 1 or 0.25,
						i == 1 and 0.92 or 0.85,
						i == 1 and 0.45 or 1,
						strength * (0.9 - i * 0.18)
					})
					love.graphics.draw(image, quad, drawCX, drawCY, rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
				end
			end

			if unit._spaceGuardianShieldActive and shieldK > 0.001 then
				if hitK > 0 then
					local grow = 1 + hitK * 0.14

					shader:send("u_color", {
						1,
						1,
						1,
						hitK * 0.95 * shieldK
					})
					love.graphics.draw(image, quad, drawCX, drawCY, rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
				end

				for i = 1, 3 do
					local grow = 1.04 + i * 0.04 + math.sin(now * 6 + i) * 0.02

					shader:send("u_color", {
						i == 3 and 1 or 0.15 + i * 0.12,
						i == 3 and 0.88 or 0.8 + i * 0.06,
						i == 3 and 0.35 or 1,
						(0.3 + 0.25 * (math.sin(now * (16 + i * 5) + i * 2.1) * 0.5 + 0.5) + hitK * 0.35) * shieldK * (1.1 - i * 0.18)
					})
					love.graphics.draw(image, quad, drawCX + math.sin(now * 30 + i * 2.3) * (0.9 + i * 0.4), drawCY + math.cos(now * 34 + i * 1.9) * (0.9 + i * 0.4), rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
				end
			end

			love.graphics.setShader()

			if savedBlendAlpha == nil then
				love.graphics.setBlendMode(savedBlend)
			else
				love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	local burn = unit._spaceKnightBurn

	if burn and require("src.ui.effects").space_knight.replaces(unit) then
		burn = nil
	end

	if burn and image and quad and (tonumber(burn.u) or 0) > 0.02 then
		local shader = getTintShader()

		if shader then
			local now = love.timer.getTime()
			local heat = clamp(tonumber(burn.u) or 0, 0, 1)
			local dirSign = (tonumber(burn.dir) or -1) >= 0 and 1 or -1
			local flash = clamp(tonumber(burn.flash) or 0, 0, 1)
			local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

			love.graphics.setShader(shader)

			if shader:hasUniform("u_grayscale") then
				shader.send(shader, "u_grayscale", timeStopGrayAmount(unit))
			end

			M.applyTimeStopWaveUniforms(shader)

			if savedBlendAlpha ~= nil then
				love.graphics.setBlendMode("add", "alphamultiply")
			else
				love.graphics.setBlendMode("add")
			end

			local reach = math.abs(scaleX or 1) * (3 + 6 * heat)

			for i = 1, 4 do
				local frac = (i - 1) / 3
				local flameAlpha = heat * (0.68 - i / 4 * 0.42) * (0.75 + 0.25 * math.sin(now * (24 + i * 8) + i * 1.5))

				if flameAlpha > 0.004 then
					local grow = 1 + frac * (0.04 + 0.08 * heat)

					shader:send("u_color", {
						0.25 + (1 - frac) * 0.7,
						0.05 + (1 - frac) * 0.35,
						0.45 + (1 - frac) * 0.45,
						flameAlpha
					})
					love.graphics.draw(image, quad, drawCX - dirSign * reach * frac + math.floor(math.sin(now * 30 + i * 2) * (0.5 + frac * 1.2)), drawCY + math.floor(math.cos(now * 26 + i * 1.5) * (0.5 + frac * 1)), rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
				end
			end

			if flash > 0.004 then
				local grow = 1 + flash * 0.16

				shader:send("u_color", {
					1,
					0.9,
					0.98,
					flash * 0.92
				})
				love.graphics.draw(image, quad, drawCX, drawCY, rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
			end

			love.graphics.setShader()

			if savedBlendAlpha ~= nil then
				love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
			else
				love.graphics.setBlendMode(savedBlend)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	if unit.fearT and unit.fearT > 0 then
		local now = love.timer.getTime()
		local shader = getTintShader()

		if shader then
			love.graphics.setShader(shader)

			if shader.hasUniform(shader, "u_grayscale") then
				shader.send(shader, "u_grayscale", timeStopGrayAmount(unit))
			end

			M.applyTimeStopWaveUniforms(shader)
			love.graphics.setBlendMode("add")

			for i = 1, 3 do
				shader:send("u_color", {
					0.3 + i * 0.1,
					0,
					0.6,
					0.15 + 0.2 * (math.sin(now * (20 + i * 5) + i) * 0.5 + 0.5)
				})

				local grow = 1.02 + i * 0.03

				love.graphics.draw(image, quad, drawCX + math.sin(now * 40 + i) * 1.5, drawCY + math.cos(now * 45 + i) * 1.5, rot or 0, scaleX * grow, scaleY * grow, centerX, centerY)
			end

			love.graphics.setShader()
			love.graphics.setBlendMode("alpha")
		end
	end
end

function M.drawUnitScalePoof(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	return drawScalePoof(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
end

-- [?] 世界矩形换算的上下文参数(impRectCtx)待核对。
local hitFlashCtx = nil
local impRectCtx = nil
local impD = { minX = nil, minY = nil, maxX = nil, maxY = nil, maxDistSq = 0, cx = 0, cy = 0 }
local impTrailPoints = {}

function M.drawImpExplosion(effect)
	if not effect or not love or not love.graphics then
		return
	end

	local t = tonumber(effect.t) or 0
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	require("src.game.projectiles").imp_explosion.forEachRect(math.max(0.01, t), math.max(t, tonumber(effect.dur) or 0.42), function (px, py, pw, ph, r, g, b, a)
		local wx, wy, ww, wh = require("src.game.projectiles").imp_explosion.getWorldRect(effect, px, py, pw, ph)

		love.graphics.setColor(r, g, b, a)
		love.graphics.rectangle("fill", wx, wy, ww, wh)
	end)

	if not savedBlendAlpha then
		love.graphics.setBlendMode(savedBlend)
	else
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

function M.drawImpExplosionDebug(effect)
	if not effect or not love or not love.graphics then
		return
	end

	local imp = require("src.game.projectiles").imp_explosion
	local frameInfo = imp.getFrameInfo(effect.t, effect.dur)

	if not frameInfo then
		return
	end

	local cx = math.floor((effect.x or 0) + 0.5)
	local cy = math.floor((effect.y or 0) + 0.5)

	impD.cx = cx
	impD.cy = cy

	local savedR, savedG, savedB, savedA = love.graphics.getColor()
	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
	local savedLineWidth = love.graphics.getLineWidth()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	imp.forEachResolvedPixel(effect.t, effect.dur, function (px, py, _u1, _u2, _u3, alpha, filled)
		if not alpha or alpha <= 0 then
			return
		end

		local wx, wy, ww, wh = imp.getWorldRect(effect, px, py, 1, 1)
		local x2 = wx + ww
		local y2 = wy + wh

		if not filled then
			love.graphics.setColor(0.62, 0.7, 0.76, 0.2 * alpha)
		else
			impD.minX = impD.minX and math.min(impD.minX, wx) or wx
			impD.minY = impD.minY and math.min(impD.minY, wy) or wy
			impD.maxX = impD.maxX and math.max(impD.maxX, x2) or x2
			impD.maxY = impD.maxY and math.max(impD.maxY, y2) or y2

			local dx = math.max(math.abs(wx - impD.cx), math.abs(x2 - impD.cx))
			local dy = math.max(math.abs(wy - impD.cy), math.abs(y2 - impD.cy))

			impD.maxDistSq = math.max(impD.maxDistSq, dx * dx + dy * dy)

			love.graphics.setColor(1, 0.12, 0.1, 0.42 * alpha)
		end

		love.graphics.rectangle("fill", wx, wy, ww, wh)
	end)

	-- 至少有一个实心像素时绘制十字标记与调试标注(条件为包围盒 minX 已设置)。
	if impD.minX then
		local radius = math.ceil(math.sqrt(impD.maxDistSq))

		love.graphics.setLineWidth(1)
		love.graphics.setColor(1, 0.22, 0.24, 0.95)
		love.graphics.line(cx - 3, cy, cx + 3, cy)
		love.graphics.line(cx, cy - 3, cx, cy + 3)

		local label = string.format("임프 피해 판정  프레임 %d  반경 %d  빨간 영역만", frameInfo, radius)
		local savedFont = love.graphics.getFont()
		local devFont = fontResolver.developerFont(savedFont)

		love.graphics.setFont(devFont)

		local bgW = math.max(1, (devFont and devFont:getWidth(label) or 112) + 4)
		local bgH = math.max(1, (devFont and devFont:getHeight() or 9) + 2)

		love.graphics.setColor(0.04, 0.04, 0.05, 0.82)
		love.graphics.rectangle("fill", impD.minX, impD.minY - bgH - 1, bgW, bgH)
		love.graphics.setColor(1, 0.18, 0.14, 1)
		love.graphics.print(label, impD.minX + 2, impD.minY - bgH)
		love.graphics.setFont(savedFont)
	end

	for _, contact in ipairs(effect.hitContacts or {}) do
		if contact.x and contact.y then
			local hx = math.floor(contact.x)
			local hy = math.floor(contact.y)

			love.graphics.setColor(1, 0.92, 0.16, 0.95)
			love.graphics.rectangle("line", hx - 1.5, hy - 1.5, 3, 3)
			love.graphics.line(hx - 3, hy, hx + 3, hy)
			love.graphics.line(hx, hy - 3, hx, hy + 3)
		end
	end

	love.graphics.setLineWidth(savedLineWidth)

	if savedBlendAlpha then
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	else
		love.graphics.setBlendMode(savedBlend)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- 单位本体绘制后的各类前景光效(减速/束缚/过载/技能专属/复活调色/受击闪烁/中毒/眩晕/增幅印记等)
-- [?] uv6/uv7/uv13/uv14/uv15 五个内部绘制函数的确切对应(骑士灼烧/护盾宝珠/猎手日光/猎手火花)待探针核对。
function M.drawUnitOverdrivePost(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	if not unit then
		return
	end

	if unit.endlessElite or unit.endlessBoss then
		require("src.ui.effects").endless_look.drawPost(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	local absSX = math.abs(scaleX or 1)
	local absSY = math.abs(scaleY or 1)

	if unit.skill and (unit.skill.kind == "CleansingWave" or unit.skill.kind == "TripleTide") and unit.anim then
		require("src.ui.effects").cleansing_wave.drawCaster(unit, image, quad, x, y, scaleX, scaleY, ox, oy, "over")
	end

	if (unit.skin == "DeceiverForm2" or unit.deceiverForm == 2 or unit.form == 2 or unit._deceiverChanged == true) and image and quad then
		local now = love.timer.getTime()
		local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
		local savedR, savedG, savedB, savedA = love.graphics.getColor()

		love.graphics.setBlendMode("add", "alphamultiply")

		local shader = getTintShader()

		if shader then
			love.graphics.setShader(shader)
			shader.send(shader, "u_color", {
				0.9,
				0.1,
				0.2,
				0.14 + 0.06 * math.sin(now * 4)
			})

			if shader.hasUniform(shader, "u_grayscale") then
				shader.send(shader, "u_grayscale", 0)
			end

			if shader.hasUniform(shader, "u_ts_active") then
				shader.send(shader, "u_ts_active", false)
			end

			love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
			love.graphics.setShader()
		end

		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	if (unit.guardThrustSlow and (unit.guardThrustSlow.dur or 0) > 0 or unit.observerSlow and (unit.observerSlow.dur or 0) > 0 or unit.gazerAtkDown and (unit.gazerAtkDown.dur or 0) > 0) and image and quad then
		M.drawSlowDebuffOverlay(image, quad, x, y, rot, scaleX, scaleY, ox, oy, 1, unit.gazerAtkDown and (unit.gazerAtkDown.dur or 0) > 0 and "gazer" or "observer")
	end

	if unit and ((unit.bindingT or 0) > 0 or (unit._ankleTrapT or 0) > 0 or (unit._gateNetT or 0) > 0) and image and quad then
		local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
		local savedR, savedG, savedB, savedA = love.graphics.getColor()

		love.graphics.setBlendMode("alpha", "alphamultiply")

		local shader = getBindShader()

		love.graphics.setShader(shader)
		shader:send("u_time", love.timer.getTime())
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
		love.graphics.setShader()
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	if unit and (unit.overloadShockT or 0) > 0 and image and quad then
		local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
		local savedR, savedG, savedB, savedA = love.graphics.getColor()
		local shader = getBlinkShader()

		love.graphics.setShader(shader)
		shader:send("u_time", love.timer.getTime() + (unit.x or 0) * 0.013 + (unit.y or 0) * 0.017)
		love.graphics.setBlendMode("add", "alphamultiply")
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
		love.graphics.setShader()
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	drawPrecisionShot(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	drawHeadshot(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)

	local revived = unit.dying and unit.reviving or unit.revivedAlready

	if unit._lastOverdrivePostFrame == (_G.frameCount or 0) then
		if not unit._useManualCleanup and unit._render2Pushed then
			love.graphics.pop()

			unit._render2Pushed = false
		end

		return
	end

	unit._lastOverdrivePostFrame = _G.frameCount or 0

	drawSpaceKnightBurn(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	drawShieldOrb(unit, image, quad, x, y, scaleX, scaleY, ox, oy)

	if (unit._spaceHunterGravityRange or unit._suppressiveRound or unit._shatterCannon) and quad then
		require("src.ui.effects").space_hunter.drawMark(unit, image, quad, x, y, scaleX, scaleY, ox, oy, unitScreenBounds(unit, image, quad, x, y, scaleX, scaleY, ox, oy))
	end

	if (unit._starlightTheft or unit._starlightReturn) and quad then
		require("src.ui.effects").starlight_paladin.drawUnitFront(unit, image, quad, x, y, scaleX, scaleY, ox, oy, unitScreenBounds(unit, image, quad, x, y, scaleX, scaleY, ox, oy))
	end

	if (unit._spaceWizardExchangeMotion or unit._spaceWizardLanded) and quad then
		require("src.ui.effects").space_wizard.drawUnitFront(unit, image, quad, x, y, scaleX, scaleY, ox, oy, unitScreenBounds(unit, image, quad, x, y, scaleX, scaleY, ox, oy))
	end

	if unit._victorySignalFX or unit._victorySignalT or unit.skill and unit.skill.kind == "VictorySignal" then
		require("src.ui.effects").victory_signal.draw(unit, resolveCheckedAsset(unit, image), quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit.skill and unit.skill.kind == "CallOfThePlains" then
		require("src.ui.effects").call_of_the_plains.draw(unit, resolveCheckedAsset(unit, image), x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit.skill and unit.skill.kind == "CrushingCounter" then
		require("src.ui.effects").crushing_counter.draw(unit, resolveCheckedAsset(unit, image), quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit.skill and unit.skill.kind == "BurstThrust" then
		require("src.ui.effects").burst_thrust.draw(unit, resolveCheckedAsset(unit, image), quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit.skill and unit.skill.kind == "ShatterCannon" then
		require("src.ui.effects").shatter_cannon.drawCharge(unit, resolveCheckedAsset(unit, image), quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if revived then
		local savedR, savedG, savedB, savedA = love.graphics.getColor()

		love.graphics.setColor(1, 1, 1, 1)

		local palette = gradeClothesPalettes[unit.grade or "normal"]
		local sym = unit.sym or unit.symbol
		local swapped = false

		if (sym == "W" or sym == "S" or sym == "A" or sym == "H" or sym == "M" or sym == "D") and palette then
			local shader = exportUnitColorSwapShader()

			love.graphics.setShader(shader)

			swapped = true

			if sym ~= "D" then
				shader.send(shader, "u_swapClothesH", false)
				shader.send(shader, "u_swapCloak", false)
			else
				shader:send("u_swapClothesH", true)
				shader:send("u_srcClothesH", {
					0.596,
					0.847,
					0.973
				})
				shader:send("u_dstClothesH", palette.clothesH or palette.clothes)

				if not palette.cloakH then
					shader.send(shader, "u_swapCloak", false)
				else
					shader.send(shader, "u_swapCloak", true)
					shader.send(shader, "u_srcCloakH", {
						0.816,
						0.063,
						0
					})
					shader.send(shader, "u_srcCloakC", {
						0.565,
						0.063,
						0
					})
					shader.send(shader, "u_dstCloakH", palette.cloakH)
					shader.send(shader, "u_dstCloakC", palette.cloak)
				end
			end

			shader.send(shader, "u_srcClothes", {
				0.376,
				0.596,
				0.91
			})
			shader.send(shader, "u_srcShadow", {
				0.251,
				0.345,
				0.753
			})
			shader.send(shader, "u_dstClothes", palette.clothes)
			shader.send(shader, "u_dstShadow", palette.shadow)

			if palette.ironHighlight then
				shader.send(shader, "u_swapIron", true)
				shader.send(shader, "u_srcIronH", {
					0.71,
					0.839,
					0.871
				})
				shader.send(shader, "u_srcIronC", {
					0.549,
					0.678,
					0.776
				})
				shader.send(shader, "u_srcIronS", {
					0.353,
					0.482,
					0.58
				})
				shader.send(shader, "u_dstIronH", palette.ironHighlight)
				shader.send(shader, "u_dstIronC", palette.ironColor)
				shader.send(shader, "u_dstIronS", palette.ironShadow)
			else
				shader.send(shader, "u_swapIron", false)
			end

			shader.send(shader, "u_tolerance", 0.01)
			shader.send(shader, "u_judgementActive", false)

			if shader.hasUniform(shader, "u_poisonStrength") then
				shader.send(shader, "u_poisonStrength", 0)
			end

			if shader.hasUniform(shader, "u_chillStrength") then
				shader.send(shader, "u_chillStrength", 0)
			end
		end

		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)

		if swapped then
			love.graphics.setShader()
		end

		if not unit._twinStarBarrierActive and unit.hitFlash and unit.hitFlash.t and unit.hitFlash.t < (unit.hitFlash.dur or 0.16) then
			local flashAlpha = (1 - math.max(0, math.min(1, unit.hitFlash.t / (unit.hitFlash.dur or 0.16)))) * (hitFlashCtx and hitFlashCtx.ui and hitFlashCtx.ui.battle and hitFlashCtx.ui.battle.hitFlashMaxAlpha or 0.6)
			local shader = getTintShader()

			if shader then
				local fr, fg, fb, fa = 1, 1, 1, 1

				if type(unit.hitFlash.color) == "table" then
					local color = unit.hitFlash.color

					fr = color[1] or fr
					fg = color[2] or fg
					fb = color[3] or fb
					fa = color[4] or fa
				end

				love.graphics.setShader(shader)
				shader:send("u_color", {
					fr,
					fg,
					fb,
					flashAlpha * fa
				})
				love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
				love.graphics.setShader()
			end
		end

		drawSpaceHunterSparks(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	local highlighted = false
	local gameUi = rawget(_G, "ui")

	if gameUi and gameUi.tooltip and gameUi.tooltip.isHighlighted then
		if gameUi.tooltip:isHighlighted(unit.isEnemy and "enemy" or "ally", unit) then
			highlighted = true
		elseif gameUi.tooltip:isHighlighted("roster", unit) then
			highlighted = true
		end
	end

	if highlighted then
		local grade = unit.grade or "normal"
		local outlineColor = {
			1,
			1,
			1,
			1
		}
		local held = false

		if gameUi.tooltip and gameUi.tooltip._heldRef == unit and gameUi.tooltip._predTarget then
			held = true
		end

		if held then
			outlineColor = {
				0.7,
				0.4,
				1,
				1
			}
		elseif unit.jackpot5th == true then
			outlineColor = {
				prism = true
			}
		elseif grade == "advanced" then
			outlineColor = {
				0.5,
				1,
				0.6,
				1
			}
		elseif grade == "rare" then
			outlineColor = {
				0.5,
				0.8,
				1,
				1
			}
		elseif grade == "legendary" then
			outlineColor = {
				1,
				0.9,
				0.4,
				1
			}
		end

		if gameUi.tooltip.drawOutlineImage then
			-- [?] 原稿此处有数个空参数(ljd 丢失), 按位置保留 nil。
			gameUi.tooltip:drawOutlineImage(image, x, y, scaleX, scaleY, ox, oy, outlineColor, false, nil, nil, nil, nil, nil, nil, quad, unit, resolveCheckedAsset(unit, image))
		end
	end

	if unit.reviving and not (unit.hitFlash and unit.hitFlash.t < (unit.hitFlash.dur or 0.16)) then
		love.graphics.setBlendMode("add")

		local glow = 0.85 + 0.15 * love.math.noise(battleTimeAcc * 15)

		love.graphics.setColor(glow, glow, glow * 0.8, 0.2 + (unit.anim and unit.anim.reverse and 0.6 or 0.4) * (math.sin(love.timer.getTime() * 22) * 0.5 + 0.5))
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox, oy)
		love.graphics.setBlendMode("alpha")
	end

	if unit._overdriveActive then
		love.graphics.setBlendMode("add")
		love.graphics.setColor(1, 0.32, 0, 0.28 + 0.42 * (math.sin((unit._overdriveAuraT or 0) * 18) * 0.5 + 0.5))
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
		love.graphics.setBlendMode("alpha")
	end

	if (unit.enlargeScale or 0) > 1.001 then
		love.graphics.setBlendMode("add")
		love.graphics.setColor(1, 0.84, 0, 0.05 + 0.15 * (math.sin(love.timer.getTime() * 5) * 0.5 + 0.5))
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
		love.graphics.setBlendMode("alpha")
	end

	drawSpaceHunterSolar(unit, image, quad, x, y, scaleX, scaleY, ox, oy)
	drawShieldOrb(unit, image, quad, x, y, scaleX, scaleY, ox, oy)

	if unit.side == "enemy" and majestyLevelState > 0 then
		local entry = resolveCheckedAsset(unit, image)
		local vx, vy, vw, vh = quad:getViewport()
		local markerCX = vw / 2
		local markerCY = vh / 2
		local markerTop = 0
		local anchorQuad = entry and entry.quads and entry.quads.idle and entry.quads.idle[1] or quad
		local foundX, foundY, foundTop = quadCenterFor(entry, anchorQuad)

		if foundX then
			markerTop = foundTop
			markerCY = foundY
			markerCX = foundX
		end

		local anchorX = x + (markerCX - (ox or 0)) * scaleX
		local anchorY = y + (markerTop - (oy or 0)) * scaleY

		love.graphics.setLineStyle("smooth")

		for i = 1, 2 do
			local phase = math.fmod(battleTimeAcc * 0.85 + (i - 1) * 0.5 + (unit.id or 0) * 0.1, 1)
			local mx = anchorX + (i - 1.5) * 10
			local my = anchorY - 14 + phase * 15

			love.graphics.setColor(1, 0.35, 0.35, math.sin(phase * math.pi) * 0.8)

			local wTop = 1.2
			local hTop = 3.5
			local wTri = 5
			local hTri = 3

			love.graphics.rectangle("fill", mx - wTop / 2, my - hTop - hTri, wTop, hTop)
			love.graphics.polygon("fill", mx - wTri / 2, my - hTri, mx + wTri / 2, my - hTri, mx, my)
		end

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.setLineStyle("rough")
		love.graphics.setBlendMode("alpha")
	end

	local poison = unit.poison

	if poison and (poison.dur or 0) > 0 or (unit._poisonVisualT or 0) > 0 then
		local absSY2 = math.abs(scaleY or 1)
		local shader = getTintShader()

		love.graphics.setShader(shader)

		local stacks = math.min(1, (poison and poison.stacks or 1) / 3)

		shader:send("u_tint", {
			1 - 0.95 * stacks,
			1 - 0.25 * stacks,
			1 - 0.95 * stacks
		})
		love.graphics.setBlendMode("multiply", "premultiplied")
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
		love.graphics.setShader()
		love.graphics.setBlendMode("add")
		love.graphics.setColor(0.02, 0.25 * stacks, 0.02, 0.2 + 0.3 * (math.sin(love.timer.getTime() * 8) * 0.5 + 0.5))
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)

		-- [?] 毒泡锚点辅助函数的确切定义待核对。
		local bubbleCX, bubbleCY, bubbleW = unitScreenBounds(unit, quad, scaleX, scaleY)
		local bubbleCount = 4
		local spread = (bubbleW or math.abs(scaleX or 1) * 20) * 0.45
		local bubbleTime = battleTimeAcc

		for i = 1, bubbleCount do
			local frac = (bubbleTime * 0.55 + i * 0.25) % 1
			local bx = bubbleCX + math.sin(i * 15 + bubbleTime * 2.5) * spread
			local by = bubbleCY - frac * 22 * absSY2
			local radius = math.max(1.5, math.floor(3 * (1 - frac) * absSX + 0.5))

			love.graphics.setColor(0.1, 0.8, 0.1, 0.7 * (1 - frac))
			love.graphics.circle("fill", bx, by, radius * 0.5)
			love.graphics.setColor(0.4, 1, 0.4, 0.5 * (1 - frac))
			love.graphics.circle("fill", bx, by, radius * 0.2)
		end

		love.graphics.setBlendMode("alpha")
	end

	if unit.poisonHitFlash and not unit._twinStarBarrierActive then
		local alpha = 0.8 * (1 - clamp(unit.poisonHitFlash.t / unit.poisonHitFlash.dur, 0, 1))
		local shader = getTintShader()

		if shader then
			love.graphics.setShader(shader)
			shader:send("u_color", {
				0.1,
				1,
				0.1,
				alpha
			})
			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
			love.graphics.setShader()
			love.graphics.setBlendMode("alpha")
		end
	end

	if unit.bleedHitFlash and not unit._twinStarBarrierActive then
		local alpha = 0.8 * (1 - clamp(unit.bleedHitFlash.t / unit.bleedHitFlash.dur, 0, 1))
		local shader = getTintShader()

		if shader then
			love.graphics.setShader(shader)
			shader:send("u_color", {
				0.95,
				0.02,
				0.1,
				alpha
			})
			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
			love.graphics.setShader()
			love.graphics.setBlendMode("alpha")
		end
	end

	local selfAlpha, selfBlue = nil, nil

	if unit.selfDestructing and unit.selfDestructT and unit.selfDestructDur then
		selfAlpha = clamp(unit.selfDestructT / math.max(0.001, unit.selfDestructDur), 0, 1) * 0.95
		selfBlue = 0.8
	elseif unit.dying and (tonumber(unit.impExplosionDamage) or 0) > 0 then
		local delay = math.max(0.001, tonumber(unit.impExplosionDelay) or 0.25)
		local deathT = math.max(0, tonumber(unit.deathT) or 0)

		selfAlpha = not unit._impExplosionTriggered and 0.15 + 0.85 * clamp(deathT / delay, 0, 1) or clamp(1 - (deathT - delay) / 0.12, 0, 1)
		selfBlue = 1
	end

	if selfAlpha and selfAlpha > 0 then
		local shader = getTintShader()

		if shader then
			love.graphics.push("all")
			love.graphics.setShader(shader)
			shader:send("u_color", {
				1,
				1,
				selfBlue,
				selfAlpha
			})
			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, ox or 0, oy or 0)
			love.graphics.pop()
		end
	end

	if require("src.ui.effects").frost_freeze.active(unit) then
		require("src.ui.effects").frost_freeze.draw(unit, image, quad, x, y, rot, scaleX, scaleY, ox, oy)
	end

	if unit and (unit.stunT or 0) > 0 and not rawget(unit, "_skyward") and not require("src.game.combat").drowned_scepter.held(unit) and not require("src.game.combat").brimstone_gust.pushing(unit) and not require("src.ui.effects").frost_freeze.active(unit) then
		local savedR, savedG, savedB, savedA = love.graphics.getColor()
		local sox = ox or 0
		local soy = oy or 0

		love.graphics.setColor(0.55, 0.55, 0.7, 0.6 * savedA)
		love.graphics.draw(image, quad, x, y, rot or 0, scaleX, scaleY, sox, soy)

		local starTime = love.timer.getTime() * 5
		local qx, qy, qw, qh = quad:getViewport()
		local starW = qw or 32
		local absSY3 = math.abs(scaleY or 1)
		local starY = y - soy * scaleY - 6
		-- [?] 星星中心 X 的原始表达式被 ljd 损坏, 按语义还原。
		local starX = unit and unit.x and math.floor(unit.x + (unit and (unit.subclass == "플레어" or unit.subclassName == "플레어") and -2 or 0) + 0.5) or x - sox * scaleX + starW * 0.5 * scaleX

		love.graphics.setColor(1, 0.9, 0.2, savedA)

		local starRX = 14
		local starRY = 5

		for i = 0, 2 do
			local ang = starTime + i * math.pi * 2 / 3
			local sx2 = starX + math.cos(ang) * starRX
			local sy2 = starY + math.sin(ang) * starRY

			love.graphics.polygon("fill", sx2, sy2 - 3, sx2 + 2, sy2, sx2, sy2 + 3, sx2 - 2, sy2)
		end

		love.graphics.setColor(savedR, savedG, savedB, savedA)
	end

	if unit.sym ~= "W" or not unit.invuln or unit.dying or not unitHasImprint(unit, "amplify") then
		unit._amplifyShieldStampStart = nil
	else
		local isSword = unit.subclassName == "기사" or unit.subclass == "MiniSwordMan03" or unit.subclassKey == "MiniSwordMan03"

		if not unit._amplifyShieldStampStart then
			unit._amplifyShieldStampStart = love.timer.getTime()
		end

		local qx, qy, qw, qh = quad.getViewport(quad)
		local now = love.timer.getTime()
		local elapsed = now - unit._amplifyShieldStampStart
		local pulse = 1

		if elapsed < 0.35 then
			pulse = 1 + math.exp(-(elapsed / 0.35) * 8) * 0.7
		end

		local fade = 0

		if elapsed < 0.55 then
			fade = (1 - elapsed / 0.55) * 0.65
		end

		local shimmer = 0.55 + 0.2 * math.sin(now * 6)
		local soy = oy or 0
		-- [?] 印记尺寸基准(qw/qh)待核对。
		local stampCX = x + (qw * 0.5 - (ox or 0)) * scaleX + (scaleX >= 0 and 1 or -1) * qw * absSX * 0.12
		local stampCY = y + (qh * 0.42 - soy) * scaleY + qh * absSY * 0.42
		local ampLevel = 1

		if unit.imprints or unit.imps or unit.unit and (unit.unit.imprints or unit.unit.imps) then
			local imprints = unit.imprints or unit.imps or unit.unit.imprints or unit.unit.imps

			for _, imprint in pairs(imprints) do
				if imprint and imprint.id == "amplify" then
					ampLevel = tonumber(imprint.level) or 1

					break
				end
			end
		end

		local levelScale = 1 + (ampLevel - 1) * 0.1
		local halfW = qw * 0.05 * pulse * levelScale
		local halfH = qh * 0.24 * pulse * levelScale
		local shieldPts = {
			stampCX - halfW,
			stampCY - halfH,
			stampCX + halfW,
			stampCY - halfH,
			stampCX + halfW,
			stampCY + halfH * 0.65,
			stampCX - halfW,
			stampCY + halfH * 0.5
		}

		love.graphics.setBlendMode("alpha")

		if isSword then
			love.graphics.setColor(1, 0.78, 0.78, 0.75 + shimmer * 0.25)
			love.graphics.polygon("fill", {
				stampCX - halfW,
				stampCY - halfH,
				stampCX + halfW,
				stampCY - halfH,
				stampCX + halfW,
				stampCY + halfH * 0.6,
				stampCX,
				stampCY + halfH * 0.82,
				stampCX - halfW,
				stampCY + halfH * 0.6
			})

			if fade > 0 then
				love.graphics.setColor(1, 0.88, 0.88, fade)
				love.graphics.polygon("fill", {
					stampCX - halfW,
					stampCY - halfH,
					stampCX + halfW,
					stampCY - halfH,
					stampCX + halfW,
					stampCY + halfH * 0.6,
					stampCX,
					stampCY + halfH * 0.82,
					stampCX - halfW,
					stampCY + halfH * 0.6
				})
			end
		else
			love.graphics.setColor(1, 1, 1, 0.7 + shimmer * 0.3)
			love.graphics.polygon("fill", shieldPts)

			if fade > 0 then
				love.graphics.setColor(1, 1, 1, fade)
				love.graphics.polygon("fill", shieldPts)
			end
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	if not unit._useManualCleanup and unit._render2Pushed then
		love.graphics.pop()

		unit._render2Pushed = false
	end
end

-- 名册单位首次出场时, 按其品级在屏幕边缘绘制辉光(取辉光最强的单位)
function M.drawRosterSpawnScreenEdgeGlow(state, ui)
	if not state or not state.rosterUnits then
		return
	end

	local bestUnit = nil
	local bestScore = -1

	for _, unit in ipairs(state.rosterUnits) do
		if unit and unit.firstSpawnSheetFx then
			local fx = unit.firstSpawnSheetFx
			local score = math.sin(math.pi * clamp((fx.t or 0) / math.max(0.0001, (fx.frameDur or 0.0875) * math.max(1, fx.frames or 8)), 0, 1))

			if bestScore < score then
				bestScore = score
				bestUnit = unit
			end
		end
	end

	if not bestUnit or bestScore < 0.03 then
		return
	end

	local absorb = ui and ui.battle and ui.battle.absorb or ui and ui.absorb or {}
	local palette = gradeGlowPalette(bestUnit.grade)
	local cr = palette.hi[1] * 0.32 + palette.glow[1] * 0.68
	local cg = palette.hi[2] * 0.32 + palette.glow[2] * 0.68
	local cb = palette.hi[3] * 0.32 + palette.glow[3] * 0.68

	if bestUnit.grade == "prism" then
		cb = 1
		cg = 0.48
		cr = 0.74
	end

	local screenW = ui and ui.virtual and ui.virtual.W
	local screenH = ui and ui.virtual and ui.virtual.H

	if not ui or not ui.virtual or not ui.virtual.W or not screenH then
		screenW, screenH = love.graphics.getDimensions()
	end

	local borderImage = getBorderFrameImage(math.floor(screenW + 0.5), math.floor(screenH + 0.5))

	if not borderImage then
		return
	end

	if borderImage.getWidth(borderImage) <= 0 or borderImage.getHeight(borderImage) <= 0 then
		return
	end

	local pad = 2
	local drawX = -pad
	local drawY = -pad
	local scaleX = (screenW + pad * 2) / screenW
	local scaleY = (screenH + pad * 2) / screenH
	local glowAlpha = (absorb.glowAlpha or 0.9) * bestScore * 1.12
	local falloff = math.max(1.5, (absorb.glowFalloff or 1) * 1.55)
	local innerAlpha = (absorb.innerTintAlpha or 0.25) * bestScore * 1.1
	local ringImage = getRingFadeImage(screenW, screenH, (absorb.glowMaxRadiusPx or 15) + 16, falloff)

	if not ringImage then
		return
	end

	local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setShader()
	love.graphics.setColor(cr, cg, cb, innerAlpha)
	love.graphics.draw(borderImage, drawX, drawY, 0, scaleX, scaleY)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.setBlendMode("add", "alphamultiply")

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0
	local pulse = 0.6 + 0.4 * (math.sin(2 * math.pi * (absorb.glowPulseHz or 1.2) * now) * 0.5 + 0.5)
	-- [?] 辉光着色器的启用条件(原稿 slot5)待核对。
	local shader = exportPrismGlowShader()

	if shader then
		love.graphics.setShader(shader)
		shader.send(shader, "u_time", now % 10000)
		shader.send(shader, "baseAlpha", glowAlpha)
		shader.send(shader, "pulse", pulse)
		love.graphics.setColor(1, 1, 1, 1)
	else
		love.graphics.setShader()
		love.graphics.setColor(cr, cg, cb, glowAlpha * pulse)
	end

	love.graphics.draw(ringImage, drawX, drawY, 0, scaleX, scaleY)
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.setShader()

	if savedBlendAlpha == nil then
		love.graphics.setBlendMode(savedBlend)
	else
		love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
	end
end

-- 绘制主特效列表(按 type 分发)与敌人血迹拖尾; 末尾顺带定义 drawItemEffectsBehind(与原稿一致的惰性定义)
function M.drawOverdriveState(state, bf, ctx)
	if not bf or not bf.allies then
		return
	end

	for _, effect in ipairs(effectListA) do
		if effect.type == "slice" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.9 * (1 - k * k)
			local len = 24 + k * 12
			local wid = 7 * (1 - k)

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.setBlendMode("add")

			local function slash(angle)
				love.graphics.push()
				love.graphics.rotate(angle)
				love.graphics.setColor(0.5, 0.05, 0.8, alpha * 0.4)
				love.graphics.polygon("fill", -len / 2, 0, 0, -wid / 1.2, len / 2, 0, 0, wid / 1.2)
				love.graphics.setColor(0.7, 0.15, 0.95, alpha)
				love.graphics.polygon("fill", -len / 2.2, 0, 0, -wid / 2.5, len / 2.2, 0, 0, wid / 2.5)
				love.graphics.setColor(1, 1, 1, alpha * 0.9)
				love.graphics.rectangle("fill", math.floor(-len / 2 + 0.5), -0.5, math.floor(len + 0.5), 1)
				love.graphics.pop()
			end

			slash(-math.pi * 0.25)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "soul_extract" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 - k * k
			local env = k < 0.2 and k / 0.2 or (1 - (k - 0.2) / 0.8) ^ 2
			local w = math.floor(20 * env + 0.5)
			local h = math.floor(4 * env + 0.5)

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.5, 0.05, 0.8, alpha * 0.4)
			love.graphics.polygon("fill", -w * 1.2, 0, 0, -h * 1.5, w * 1.2, 0, 0, h * 1.5)
			love.graphics.setColor(0.75, 0.25, 1, alpha)
			love.graphics.polygon("fill", -w, 0, 0, -h, w, 0, 0, h)
			love.graphics.polygon("fill", -h, 0, 0, -w * 0.6, h, 0, 0, w * 0.6)
			love.graphics.setColor(1, 1, 1, alpha * 0.9)

			local core = math.floor(3 * env + 0.5)

			love.graphics.rectangle("fill", -core, 0, core * 2, 1)
			love.graphics.rectangle("fill", 0, -core, 1, core * 2)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "knockback" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.9 * (1 - k)
			local size = math.floor(1 + k * 10 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.5, 0.7, 1, alpha)
			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)

			local inner = math.floor(size * 0.4 + 0.5)

			love.graphics.setColor(1, 1, 1, alpha)
			love.graphics.rectangle("fill", px - inner, py, inner * 2, 1)
			love.graphics.rectangle("fill", px, py - inner, 1, inner * 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "bash" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 * (1 - k)
			local size = math.floor(1 + k * 8 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 0.9, 0.3, alpha)
			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)
			love.graphics.rectangle("fill", px - size + 2, py - size + 2, 1, 1)
			love.graphics.rectangle("fill", px + size - 2, py - size + 2, 1, 1)
			love.graphics.rectangle("fill", px - size + 2, py + size - 2, 1, 1)
			love.graphics.rectangle("fill", px + size - 2, py + size - 2, 1, 1)
			love.graphics.setColor(1, 1, 1, alpha)
			love.graphics.rectangle("fill", px - 1, py - 1, 2, 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "bleed_slash" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.9 * (1 - k * k)
			local len = 24 + k * 12
			local wid = 7 * (1 - k)

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.setBlendMode("add")

			local function slash(angle)
				love.graphics.push()
				love.graphics.rotate(angle)
				love.graphics.setColor(1, 0.05, 0.15, alpha * 0.4)
				love.graphics.polygon("fill", -len / 2, 0, 0, -wid / 1.2, len / 2, 0, 0, wid / 1.2)
				love.graphics.setColor(1, 0.15, 0.25, alpha)
				love.graphics.polygon("fill", -len / 2.2, 0, 0, -wid / 2.5, len / 2.2, 0, 0, wid / 2.5)
				love.graphics.setColor(1, 1, 1, alpha * 0.9)
				love.graphics.rectangle("fill", math.floor(-len / 2 + 0.5), -0.5, math.floor(len + 0.5), 1)
				love.graphics.pop()
			end

			slash(math.pi * 0.25)
			slash(-math.pi * 0.25)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "bleed_tick" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 * (1 - k)
			local size = math.floor(2 + k * 5 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + k * 3 + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 0.05, 0.1, alpha * 0.9)
			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)
			love.graphics.setColor(1, 0.6, 0.6, alpha)
			love.graphics.rectangle("fill", px - 1, py - 1, 2, 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "poison_tick" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 * (1 - k)
			local size = math.floor(3 + k * 6 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(0, 1, 0, alpha * 0.9)
			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)
			love.graphics.setColor(0.9, 1, 0.9, alpha)
			love.graphics.rectangle("fill", px - 1, py - 1, 2, 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "blood_surge_hit" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.95 * (1 - k * k)
			local len = 10 + k * 8
			local wid = 5 * (1 - k)

			love.graphics.push()
			love.graphics.translate(math.floor(effect.x + 0.5), math.floor(effect.y + 0.5))
			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 0.05, 0.1, 0.95 * (1 - k * k) * 0.5)
			love.graphics.polygon("fill", -len / 2, 0, 0, -wid / 1.5, len / 2, 0, 0, wid / 1.5)

			for _, angle in ipairs({
				math.pi * 0.22,
				-math.pi * 0.22
			}) do
				love.graphics.push()
				love.graphics.rotate(angle)
				love.graphics.setColor(1, 0.12, 0.18, alpha)
				love.graphics.polygon("fill", -len / 2.2, 0, 0, -wid / 2.8, len / 2.2, 0, 0, wid / 2.8)
				love.graphics.setColor(1, 0.85, 0.85, alpha * 0.85)
				love.graphics.rectangle("fill", math.floor(-len / 2 + 0.5), -0.5, math.floor(len + 0.5), 1)
				love.graphics.pop()
			end

			love.graphics.setColor(1, 1, 1, alpha * 0.9)
			love.graphics.rectangle("fill", -1, -1, 2, 2)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "blood_price_tick" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.95 * (1 - k)
			local size = math.floor(4 + k * 7 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.65, 0.02, 0.06, alpha * 0.85)
			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)
			love.graphics.setColor(1, 0.1, 0.14, alpha * 0.55)
			love.graphics.rectangle("fill", px - size + 1, py - size + 1, 1, 1)
			love.graphics.rectangle("fill", px + size - 1, py - size + 1, 1, 1)
			love.graphics.rectangle("fill", px - size + 1, py + size - 1, 1, 1)
			love.graphics.rectangle("fill", px + size - 1, py + size - 1, 1, 1)
			love.graphics.setColor(0.9, 0.08, 0.1, alpha * 0.35)
			love.graphics.circle("line", px, py, 4 + k * 6)
			love.graphics.setColor(1, 0.85, 0.85, alpha * 0.9)
			love.graphics.rectangle("fill", px - 1, py - 1, 2, 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "blood_mist" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = (1 - k) ^ 1.6
			local s = effect.s or 1
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.45, 0.01, 0.03, alpha * 0.85)
			love.graphics.circle("fill", px, py, (10 + 18 * k) * s)
			love.graphics.setColor(1, 0.1, 0.14, alpha * 0.55)
			love.graphics.circle("fill", px, py, (6 + 10 * k) * s)
			love.graphics.setColor(1, 0.18, 0.2, alpha * 0.55)

			local cross = (14 + 22 * k) * s

			love.graphics.rectangle("fill", px - cross, py, cross * 2, 1)
			love.graphics.rectangle("fill", px, py - cross, 1, cross * 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "blood_axe_trail" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.95 * (1 - k * k)

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.setBlendMode("add")

			local len = 64 + k * 18
			local wid = 18 * (1 - k) + 6

			love.graphics.rotate(((effect.dir or 1) >= 0 and 1 or -1) * -math.pi * 0.33)
			love.graphics.setColor(0.2, 0, 0.02, alpha * 0.55)
			love.graphics.polygon("fill", -len / 2, 0, 0, -wid, len / 2, 0, 0, wid)
			love.graphics.setColor(0.65, 0.02, 0.06, alpha * 0.7)
			love.graphics.polygon("fill", -len / 2.2, 0, 0, -wid / 1.8, len / 2.2, 0, 0, wid / 1.8)
			love.graphics.setColor(1, 0.12, 0.16, alpha * 0.4)
			love.graphics.rectangle("fill", math.floor(-len / 2 + 0.5), -1, math.floor(len + 0.5), 2)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "blood_price_hit_x" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 0.98 * (1 - k * k)
			local s = effect.s or 1

			love.graphics.push()
			love.graphics.translate(math.floor(effect.x + 0.5), math.floor(effect.y + 0.5))
			love.graphics.setBlendMode("add")

			local len = (30 + k * 10) * s
			local wid = 10 * (1 - k) * s + 2

			for _, angle in ipairs({
				math.pi * 0.25,
				-math.pi * 0.25
			}) do
				love.graphics.push()
				love.graphics.rotate(angle)
				love.graphics.setColor(0.25, 0, 0.02, alpha * 0.45)
				love.graphics.polygon("fill", -len / 2, 0, 0, -wid, len / 2, 0, 0, wid)
				love.graphics.setColor(1, 0.06, 0.1, alpha * 0.75)
				love.graphics.polygon("fill", -len / 2.2, 0, 0, -wid / 1.8, len / 2.2, 0, 0, wid / 1.8)
				love.graphics.setColor(1, 0.85, 0.85, alpha * 0.65)
				love.graphics.rectangle("fill", math.floor(-len / 2 + 0.5), -1, math.floor(len + 0.5), 2)
				love.graphics.pop()
			end

			love.graphics.setColor(1, 1, 1, alpha * 0.85)
			love.graphics.rectangle("fill", -2, -2, 4, 4)
			love.graphics.setBlendMode("alpha")
			love.graphics.pop()
		elseif effect.type == "ruin_tick" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 * (1 - k)
			local size = math.floor(4 + k * 8 + 0.5)
			local px = math.floor(effect.x + 0.5)
			local py = math.floor(effect.y + 0.5)

			love.graphics.setBlendMode("add")
			love.graphics.setColor(0.7, 0.1, 1, 1 * (1 - k) * 0.9)

			for dx = -1, 1, 2 do
				for dy = -1, 1, 2 do
					love.graphics.rectangle("fill", px + size * 0.3 * dx - 1, py + size * 0.3 * dy - 1, 2, 2)
				end
			end

			love.graphics.rectangle("fill", px - size, py, size * 2, 1)
			love.graphics.rectangle("fill", px, py - size, 1, size * 2)
			love.graphics.setColor(1, 0.4, 0.8, alpha)
			love.graphics.rectangle("fill", px - 1, py - 1, 2, 2)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "explosion" then
			require("src.ui.effects").self_destruct.draw(effect)
			love.graphics.setBlendMode("alpha")
		elseif effect.type == "fire_cone" then
			if assets and assets.projectiles and assets.projectiles.FireCone then
				local cfg = assets.projectiles.FireCone
				local frame = math.floor(effect.t / effect.dur * cfg.frames) + 1

				if frame < 1 then
					frame = 1
				end

				if cfg.frames < frame then
					frame = cfg.frames
				end

				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(cfg.image, cfg.quads[frame], math.floor(effect.x), math.floor(effect.y + 1), 0, 2, 2, cfg.frameW / 2, cfg.frameH / 2)
			end
		elseif effect.type == "skyward" then
			require("src.ui.effects").skyward_strike.draw(effect, true)
		elseif effect.type == "meteor" then
			if not effect._drewDepth then
				require("src.ui.effects").meteor.draw(effect, true)
			else
				effect._drewDepth = nil
			end
		elseif effect.type == "chain" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local alpha = 1 - k
			local x1 = math.floor(effect.x1 + 0.5)
			local y1 = math.floor(effect.y1 + 0.5)
			local x2 = math.floor(effect.x2 + 0.5)
			local y2 = math.floor(effect.y2 + 0.5)
			local savedBlend, savedBlendAlpha = love.graphics.getBlendMode()
			local savedLineWidth = love.graphics.getLineWidth()
			local savedR, savedG, savedB, savedA = love.graphics.getColor()

			love.graphics.setBlendMode("add")

			local head = clamp(k / 0.35, 0, 1)
			local tail = clamp((k - 0.15) / 0.35, 0, 1)
			local hx = x1 + (x2 - x1) * head
			local hy = y1 + (y2 - y1) * head
			local tx = x1 + (x2 - x1) * tail
			local ty = y1 + (y2 - y1) * tail
			local now = love.timer.getTime()
			local seed = effect.x1 + effect.y1 + math.floor(k * 15)
			local jx = math.sin(now * 70 + seed) * 1.5
			local jy = math.cos(now * 75 + seed) * 1.5

			love.graphics.setColor(1, 0.85, 0.1, alpha * 0.7)
			love.graphics.setLineWidth(4)
			love.graphics.line(tx, ty, hx + jx, hy + jy)
			love.graphics.setColor(1, 1, 1, alpha)
			love.graphics.setLineWidth(1.8)
			love.graphics.line(tx, ty, hx + jx, hy + jy)

			if head > 0 and head < 1 then
				local box = 4.5

				love.graphics.setColor(1, 1, 1, alpha)
				love.graphics.rectangle("fill", hx - 1.7 + jx, hy - 1.7 + jy, box, box)
				love.graphics.setColor(1, 0.8, 0, alpha * 0.5)
				love.graphics.rectangle("fill", hx - 0.7 + jx * 0.5, hy - 0.7 + jy * 0.5, 3, 3)
			end

			local burstK = clamp((k - 0.35) / 0.5, 0, 1)

			if head >= 1 and burstK < 1 then
				local ease = 1 - (1 - burstK) * (1 - burstK)

				love.graphics.setColor(1, 1, 1, (1 - ease) * alpha)

				local burstSize = math.floor((1 - ease) * 12 + 0.5)

				if burstSize > 0 then
					love.graphics.rectangle("fill", x2 - burstSize / 2, y2 - burstSize / 2, burstSize, burstSize)
				end

				local crossSize = math.floor((1 - ease) * 8 + 0.5)

				if crossSize > 0 then
					love.graphics.line(x2 - crossSize, y2 - crossSize, x2 + crossSize, y2 + crossSize)
					love.graphics.line(x2 + crossSize, y2 - crossSize, x2 - crossSize, y2 + crossSize)
				end
			end

			if savedBlendAlpha == nil then
				love.graphics.setBlendMode(savedBlend)
			else
				love.graphics.setBlendMode(savedBlend, savedBlendAlpha)
			end

			love.graphics.setLineWidth(savedLineWidth or 1)
			love.graphics.setColor(savedR, savedG, savedB, savedA)
		elseif effect.type == "execute" then
			if effect.icon then
				love.graphics.setColor(1, 1, 1, 1)

				local dur = effect.dur
				local t = effect.t
				local baseScale = 2
				local alpha = 0.5
				local scale = nil
				local rise = -15 * t / dur

				if t < 0.15 then
					scale = baseScale * (0.5 + t / 0.15 * 0.7)
				elseif t < 0.25 then
					scale = baseScale * (1.2 - (t - 0.15) / 0.1 * 0.2)
				else
					scale = baseScale
				end

				if t > dur - 0.3 then
					alpha = 0.5 * (1 - (t - (dur - 0.3)) / 0.3)
				end

				love.graphics.setColor(1, 1, 1, alpha)

				local iw, ih = effect.icon:getDimensions()

				love.graphics.draw(effect.icon, math.floor(effect.x - 6), math.floor(effect.y + rise - 25), 0, scale, scale, math.floor(iw / 2), math.floor(ih / 2))
				love.graphics.setColor(1, 1, 1, 1)
			end
		elseif effect.type == "lifesteal" then
			require("src.ui.effects").lifesteal.draw(effect)
		elseif effect.type == "arcane_core" then
			if not _G._arcaneCoreLogged then
				print("[ARCANE_CORE] Rendering at", effect.x, effect.y, "State:", effect.state)

				_G._arcaneCoreLogged = true
			end

			if effect.state == nil then
				effect.state = "spawn"
				effect.stateT = 0
			end

			effect.stateT = effect.stateT + love.timer.getDelta()

			local frame = 1

			if effect.state == "spawn" then
				if math.floor(effect.stateT / 0.08) >= 5 then
					effect.state = "idle"
					effect.stateT = 0
				else
					frame = 1 + math.floor(effect.stateT / 0.08)
				end
			elseif effect.state == "idle" then
				frame = 11 + math.floor(effect.stateT / 0.12) % 5
				effect.canDamage = true

				if effect.stateT >= (effect.dur or 2) then
					effect.state = "explode"
					effect.stateT = 0
					effect.canDamage = false
				end
			elseif effect.state == "explode" then
				if math.floor(effect.stateT / 0.08) < 5 then
					frame = 6 + math.floor(effect.stateT / 0.08)
				else
					effect.alive = false
				end
			end

			love.graphics.setBlendMode("alpha")

			if assets and assets.projectiles and assets.projectiles.ArcaneCore then
				local cfg = assets.projectiles.ArcaneCore

				if cfg.quads[frame] then
					love.graphics.draw(cfg.image, cfg.quads[frame], math.floor(effect.x), math.floor(effect.y), 0, 2, 2, 8, 8)
				end
			end
		elseif effect.type == "shadow_suck" then
			local k = clamp(effect.t / effect.dur, 0, 1)

			love.graphics.setBlendMode("alpha")

			local colorDark = {
				0.25,
				0.08,
				0.4
			}
			local colorMid = {
				0.7,
				0.25,
				0.9
			}
			local colorLight = {
				0.95,
				0.8,
				1
			}
			local particles = effect.pData or {}

			for _, p in ipairs(particles) do
				local progress = (effect.t - (p.delay or 0)) / (effect.dur * 0.7 * (p.speedOffset or 1))

				if progress > 0 and progress < 1.1 then
					local e = clamp(progress, 0, 1)
					local ease = e * e * (3 - 2 * e)
					local dx = effect.x2 - effect.x1
					local dy = effect.y2 - effect.y1
					local len = math.sqrt(dx * dx + dy * dy + 1)
					local perpX = -dy / len
					local perpY = dx / len

					for j = 0, 5 do
						local te = clamp(e - j * 0.04, 0, 1)
						local teEase = te * te * (3 - 2 * te)
						local sway = math.sin(te * math.pi + (p.seed or 0)) * (p.curve or 30)
						local px = math.floor(effect.x1 + dx * teEase + perpX * sway + (p.spreadX or 0) + 0.5)
						local py = math.floor(effect.y1 + dy * teEase + perpY * sway + (p.spreadY or 0) + 0.5)
						local fade = clamp(1 - j / 5, 0, 1) * clamp(1.1 - progress, 0, 1)

						if j == 0 then
							love.graphics.setColor(colorDark[1], colorDark[2], colorDark[3], fade * 0.5)
							love.graphics.rectangle("fill", px - 1, py - 2, 3, 5)
							love.graphics.rectangle("fill", px - 2, py - 1, 5, 3)
							love.graphics.setColor(colorMid[1], colorMid[2], colorMid[3], fade)
							love.graphics.rectangle("fill", px, py - 1, 1, 3)
							love.graphics.rectangle("fill", px - 1, py, 3, 1)
							love.graphics.setColor(colorLight[1], colorLight[2], colorLight[3], fade * 0.9)
							love.graphics.rectangle("fill", px, py, 1, 1)
						else
							love.graphics.setColor(colorMid[1], colorMid[2], colorMid[3], fade * 0.6)
							love.graphics.rectangle("fill", px, py, 1, 1)
						end
					end
				end
			end

			local burstK = clamp((k - 0.7) / 0.3, 0, 1)

			if burstK > 0 and burstK < 1 then
				local remain = 1 - burstK
				local radius = math.floor(8 * burstK + 0.5)

				love.graphics.setColor(colorMid[1], colorMid[2], colorMid[3], remain * 0.5)
				love.graphics.rectangle("line", math.floor(effect.x2 - radius), math.floor(effect.y2 - radius), radius * 2, radius * 2)
				love.graphics.setColor(colorLight[1], colorLight[2], colorLight[3], remain)
				love.graphics.rectangle("fill", math.floor(effect.x2 - 1), math.floor(effect.y2 - 1), 3, 3)
			end

			love.graphics.setBlendMode("alpha")
		elseif effect.type == "arcane_orb" then
			local k = clamp(effect.t / effect.dur, 0, 1)
			local px = effect.x1 + (effect.x2 - effect.x1) * k
			local py = effect.y1 + (effect.y2 - effect.y1) * k

			love.graphics.setBlendMode("alpha")

			if assets and assets.projectiles and assets.projectiles.ArcaneOrb then
				local cfg = assets.projectiles.ArcaneOrb
				local angle = math.atan2(effect.y2 - effect.y1, effect.x2 - effect.x1)
				local frame = nil

				if effect.t > 0.15 then
					frame = 3 + math.floor((effect.t - 0.15) / 0.08) % 3
				else
					frame = math.min(5, math.floor(effect.t / 0.03) + 1)
				end

				if cfg.quads[frame] then
					love.graphics.draw(cfg.image, cfg.quads[frame], math.floor(px), math.floor(py), angle + math.pi / 2, 2, 2, 8, 8)
				end
			end
		elseif effect.type == "arcane_explode" then
			local k = clamp(effect.t / effect.dur, 0, 1)

			love.graphics.setBlendMode("alpha")

			if assets and assets.projectiles and assets.projectiles.ArcaneOrb then
				local cfg = assets.projectiles.ArcaneOrb
				local quad = cfg.quads[5 + math.min(2, math.floor(k * 2 + 1))]

				if quad then
					love.graphics.draw(cfg.image, quad, math.floor(effect.x - 16), math.floor(effect.y - 16), 0, 2, 2)
				end
			end
		end
	end

	if bf and bf.enemies then
		for _, enemy in ipairs(bf.enemies) do
			local trailAlpha = enemy._bloodTrailAlpha or 0

			if isBloodAssassinUnit(enemy) and trailAlpha > 0 then
				local target = enemy.target

				if not enemy.target or not target.alive or not not target.dying then
					target = pickWeakestTarget(enemy, bf.allies)
				end

				if target and target.x and target.y then
					local sx = enemy.x
					local sy = enemy.y

					if not enemy._trailEndX then
						enemy._trailEndX = target.x
						enemy._trailEndY = target.y
					else
						local lerp = love.timer.getDelta() * 10

						enemy._trailEndX = enemy._trailEndX + (target.x - enemy._trailEndX) * math.min(1, lerp)
						enemy._trailEndY = enemy._trailEndY + (target.y - enemy._trailEndY) * math.min(1, lerp)
					end

					local ex = enemy._trailEndX
					local ctrlY = (sy + enemy._trailEndY) * 0.5 - math.min(80, math.abs(sx - ex) * 0.2)
					local ctrlX = (sx + ex) * 0.5

					love.graphics.push("all")
					love.graphics.setBlendMode("add")

					local now = love.timer.getTime()

					local function drawTrail(widthBase, widthVar, r, g, b, alphaScale, wobbleFreq, wobbleAmp, phase)
						local dx = ex - sx
						local dy = enemy._trailEndY - sy
						local segments = math.max(24, math.min(56, math.ceil(math.sqrt(dx * dx + dy * dy) / 4)))
						local oldCount = #impTrailPoints
						local total = (segments + 1) * 2

						for i = 0, segments do
							local u = i / segments
							local idx = i * 2 + 1

							impTrailPoints[idx] = (1 - u) ^ 2 * sx + 2 * (1 - u) * u * ctrlX + u ^ 2 * ex + math.sin(u * math.pi) * math.cos(now * wobbleFreq * 0.8 + u * (wobbleAmp - 1) + phase) * 1.2
							impTrailPoints[idx + 1] = (1 - u) ^ 2 * sy + 2 * (1 - u) * u * ctrlY + u ^ 2 * enemy._trailEndY + math.sin(u * math.pi) * math.sin(now * wobbleFreq + u * wobbleAmp + phase) * 2.4
						end

						for i = total + 1, oldCount do
							impTrailPoints[i] = nil
						end

						if #impTrailPoints >= 4 then
							love.graphics.setLineStyle("smooth")
							love.graphics.setLineJoin("none")
							love.graphics.setLineWidth((widthBase + widthVar * 0.72) * 2)
							love.graphics.setColor(r, g, b, trailAlpha * alphaScale * 0.42)
							love.graphics.line(impTrailPoints)
						end

						for i = 0, segments do
							local idx = i * 2 + 1
							local glow = math.sin(i / segments * math.pi)

							glow = glow * (0.7 + 0.3 * glow)

							love.graphics.setColor(r, g, b, trailAlpha * alphaScale * glow)
							love.graphics.circle("fill", impTrailPoints[idx], impTrailPoints[idx + 1], widthBase + glow * widthVar, 12)
						end
					end

					drawTrail(6.8, 5.8, 0.42, 0, 0.01, 0.02, 2.5, 5, 0)
					drawTrail(4.6, 3.8, 0.68, 0, 0.01, 0.03, 3.2, 7, 2)
					drawTrail(2.6, 1.8, 0.95, 0.04, 0.05, 0.036, 4, 9, 4)
					love.graphics.setLineWidth(1)
					love.graphics.pop()
				end
			end
		end
	end

	M.drawItemEffectsBehind = function (a, bf2)
		if not bf2 or not bf2.allies then
			return
		end

		for _, effect in ipairs(effectListB) do
			if effect.type == "meteor_ground" then
				require("src.ui.effects").meteor.draw(effect, false)
			elseif effect.type == "skyward_ground" then
				require("src.ui.effects").skyward_strike.draw(effect, false)
			elseif effect.type == "slam_hit" then
				local k = clamp(effect.t / effect.dur, 0, 1)

				love.graphics.setBlendMode("add")

				local radius = k * 35

				love.graphics.setColor(0.95, 0.85, 0.65, (1 - k * k) * 1)
				love.graphics.setLineWidth(2 + (1 - k) * 1.8)
				love.graphics.ellipse("line", math.floor(effect.x), math.floor(effect.y), radius, radius * 0.4)
				love.graphics.setBlendMode("alpha")
				love.graphics.setColor(1, 1, 1, 1)
			elseif effect.type == "shockwave_hit" then
				local k = clamp(effect.t / effect.dur, 0, 1)

				love.graphics.setBlendMode("add")

				local radius = k * 35

				love.graphics.setColor(0.95, 0.85, 0.65, (1 - k * k) * 1)
				love.graphics.setLineWidth(2 + (1 - k) * 1.8)
				love.graphics.ellipse("line", math.floor(effect.x), math.floor(effect.y), radius, radius * 0.4)
				love.graphics.setBlendMode("alpha")
				love.graphics.setColor(1, 1, 1, 1)
			elseif effect.type == "crushing_slam_hit" or effect.type == "crushing_shockwave_hit" then
				local k = clamp(effect.t / effect.dur, 0, 1)
				local alpha = 1 - k * k

				love.graphics.setBlendMode("add")

				local radius = k * 35

				love.graphics.setColor(1, 0.9, 0.5, alpha * 0.6)
				love.graphics.setLineWidth(5 + (1 - k) * 3)
				love.graphics.ellipse("line", math.floor(effect.x), math.floor(effect.y), radius, radius * 0.4)
				love.graphics.setColor(1, 1, 1, alpha * 1)
				love.graphics.setLineWidth(2 + (1 - k) * 2)
				love.graphics.ellipse("line", math.floor(effect.x), math.floor(effect.y), radius, radius * 0.4)
				love.graphics.setBlendMode("alpha")
				love.graphics.setColor(1, 1, 1, 1)
			end
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

function M.getSynergyFactionCounts(state)
	return faction.countUniqueTypes(state and state.rosterUnits or {})
end

function M.getVisibleSynergyFactionIds(counts)
	local ids = {}
	local order = {}
	local info = {}

	for i, factionId in ipairs(faction.ids) do
		if (tonumber(counts and counts[factionId]) or 0) >= 1 then
			ids[#ids + 1] = factionId
			order[factionId] = i

			local progress, tiers = faction.getTierProgress(factionId, counts[factionId])

			info[factionId] = {
				tiers = tiers,
				progress = progress
			}
		end
	end

	table.sort(ids, function (a, b)
		if info[a].tiers ~= info[b].tiers then
			return info[b].tiers < info[a].tiers
		end

		if info[a].progress ~= info[b].progress then
			return info[b].progress < info[a].progress
		end

		return order[a] < order[b]
	end)

	return ids
end

function M.getSynergyBarSegmentFill(count, index, factionId)
	local thresholds = faction.getThresholds(factionId) or {
		2,
		4,
		6
	}
	local n = math.max(0, tonumber(count) or 0)

	if math.floor(tonumber(index) or 0) < 1 or index > #thresholds then
		return 0
	end

	local prev = thresholds[index - 1] or 0

	return clamp((n - prev) / math.max(1, thresholds[index] - prev), 0, 1)
end

function M.getSynergyFactionCountText(count, factionId)
	local maxThreshold = math.max(1, faction.getMaxThreshold(factionId))
	local shown = clamp(math.floor(tonumber(count) or 0), 0, maxThreshold)

	return string.format("%d/%d", shown, faction.getNextThreshold(factionId, shown) or maxThreshold)
end

-- [?] w 分量中 max 的第一项(原稿 slot11)待核对。
function M.getSynergyFactionIconHoverRect(x, y, size, iconH, scale, yOffset, pad)
	local scaleV = math.max(0.25, tonumber(scale) or 1)
	local padV = tonumber(pad) or 2
	local hBase = math.max(0, tonumber(iconH) or 0) * scaleV
	local drawY = math.floor((tonumber(y) or 0) - hBase * 0.5 + (tonumber(yOffset) or 0) + 0.5)

	return {
		x = (tonumber(x) or 0) - padV,
		y = drawY - padV,
		w = math.max(drawY, tonumber(size) or 0) * scaleV + padV * 2,
		h = hBase + padV * 2,
		drawY = drawY
	}
end

function M.updateSynergyFactionHover(ui, factionId, rect, mx, my, count)
	if not faction.isEnabled() or not ui or not factionId or not rect or ui._synergyFactionHoverDisabled then
		return false
	end

	mx = tonumber(mx)

	if not tonumber(my) or not mx then
		return false
	end

	if mx < rect.x or mx > rect.x + rect.w or my < rect.y or my > rect.y + rect.h then
		return false
	end

	ui._synergyHoveredFaction = {
		factionId = factionId,
		unitCount = math.max(0, math.floor(tonumber(count) or 0)),
		anchor = {
			source = "synergyFaction",
			x = rect.x,
			y = rect.y,
			w = rect.w,
			h = rect.h
		}
	}

	return true
end

function M.synergyListMetrics(cfg, count)
	cfg = cfg or {}

	local viewTop = tonumber(cfg.viewTop or 46) or 46
	local viewH = math.max(1, tonumber(cfg.viewH or 143) or 143)

	return viewTop, viewH, math.max(0, (tonumber(cfg.y or 52) or 52) + math.max(0, (tonumber(count) or 0) - 1) * (tonumber(cfg.rowGap or 27) or 27) + (tonumber(cfg.rowH or 16) or 16) + (tonumber(cfg.bottomAir or 6) or 6) - (viewTop + viewH))
end

M.DPS_HEAL_TARGET_ROWS = 6

-- 最大余数法分摊整数总量(保持总和精确)
function M.dpsSplitRound(values, total)
	local floors = {}
	local order = {}
	local sum = 0

	for i, v in ipairs(values) do
		floors[i] = math.floor(math.max(0, tonumber(v) or 0))
		sum = sum + floors[i]
		order[i] = i
	end

	table.sort(order, function (a, b)
		if values[a] - floors[a] ~= values[b] - floors[b] then
			return values[a] - floors[a] > values[b] - floors[b]
		end

		return a < b
	end)

	local remaining = math.max(0, math.floor((tonumber(total) or 0) + 0.5) - sum)
	local idx = 1

	while remaining > 0 and #order > 0 do
		floors[order[idx]] = floors[order[idx]] + 1
		remaining = remaining - 1
		idx = idx % #order + 1
	end

	return floors
end

function M.dpsSkillName(unit, lang)
	if type(unit) ~= "table" then
		return nil
	end

	local ok, skillData = pcall(require, "src.data.skill")
	local skills = ok and skillData.getSkillsForUnit and skillData.getSkillsForUnit(unit) or {}
	local kind = unit.skill and unit.skill.kind
	local found = nil

	for _, def in ipairs(skills) do
		if kind and def and def.runtime and def.runtime.kind == kind then
			found = def

			break
		end
	end

	local chosen = found or unit.primarySkillDef or unit.skillDefs and unit.skillDefs[1] or skills[1]

	if chosen and chosen.name and chosen.name ~= "" and chosen.name ~= "전직 특성" then
		return language.getSkillName(chosen.id, chosen.name, lang)
	end

	return nil
end

function M.dpsHealSourceName(source, unit, lang)
	local kind, rest = tostring(source or ""):match("^([^:]*):?(.*)$")

	if kind == "item" then
		local entry = require("src.game.item").getById(rest)

		return language.getItemName(entry and entry.id or rest, entry and entry.name or rest, lang)
	elseif kind == "lifesteal" then
		return language.getImprintName("lifesteal", "흡혈", lang)
	elseif kind == "basic" then
		return language.getText("dps_heal_basic", lang)
	elseif kind == "skill" then
		return M.dpsSkillName(unit, lang) or language.getText("dps_heal_skill", lang)
	elseif kind == "awakening" then
		local catalog = type(unit) == "table" and require("src.game.awakening").catalog(unit) or nil

		if rest ~= "" and catalog and catalog.candidates and catalog.candidates[rest] then
			return language.getAwakeningText(catalog, catalog.candidates[rest], "name", nil, lang)
		end

		return language.getText("dps_heal_awakening", lang)
	elseif kind == "synergy" and rest ~= "" then
		return language.getText("synergy." .. rest .. ".effect_name", lang)
	elseif kind == "option" and rest ~= "" then
		return language.getImprintName(rest, nil, lang)
	end

	return language.getText("dps_heal_others", lang)
end

function M.dpsUnitName(unit, lang)
	if type(unit) ~= "table" then
		return ""
	end

	if unit.isShadowMinion then
		return language.translateUnitName(language.normalizeUnitName(language.getEnemyName(unit.kind, unit.displayName, lang)), lang)
	elseif unit.isColossus then
		return language.translateUnitName("거신", lang)
	elseif unit.subclassName then
		return language.translateUnitName(tostring(unit.subclassName), lang)
	elseif unit.name then
		return language.translateUnitName(tostring(unit.name), lang)
	elseif type(_G.classNameBy) == "function" then
		return _G.classNameBy(unit.sym, unit.rank or unit.star or 1, unit.grade)
	end

	return tostring(unit.sym or "")
end

function M.dpsHealRows(entries, total)
	table.sort(entries, function (a, b)
		if (a.last == true) ~= (b.last == true) then
			return b.last == true
		end

		if a.raw ~= b.raw then
			return b.raw < a.raw
		end

		return a.name < b.name
	end)

	local raws = {}

	for i, entry in ipairs(entries) do
		raws[i] = entry.raw
	end

	local amounts = M.dpsSplitRound(raws, total)
	local pctValues = {}

	for i, amount in ipairs(amounts) do
		pctValues[i] = total > 0 and amount * 100 / total or 0
	end

	local pcts = M.dpsSplitRound(pctValues, total > 0 and 100 or 0)
	local rows = {}

	for i, entry in ipairs(entries) do
		if amounts[i] > 0 then
			rows[#rows + 1] = {
				name = entry.name,
				amount = tostring(amounts[i]),
				pct = tostring(pcts[i]) .. "%"
			}
		end
	end

	return rows
end

function M.dpsHealBreakdown(row, lang)
	local total = math.max(0, math.floor((tonumber(row and row.damage) or 0) + 0.5))
	local unit = row and (row.battleUnit or row.unit)
	local result = {
		columns = true,
		text = language.getText("dps_heal_amount", lang),
		total = tostring(total),
		sections = {}
	}

	if total <= 0 then
		return result
	end

	local sources = {}

	for key, value in pairs(row.healSrc or {}) do
		if (tonumber(value) or 0) > 0 then
			sources[#sources + 1] = {
				name = M.dpsHealSourceName(key, unit, lang),
				raw = tonumber(value)
			}
		end
	end

	if #sources == 0 then
		sources[1] = {
			name = language.getText("dps_heal_others", lang),
			raw = total
		}
	end

	result.sections[1] = {
		rows = M.dpsHealRows(sources, total)
	}

	local targets = {}
	local hasOther = false

	for targetUnit, value in pairs(row.healTo or {}) do
		if (tonumber(value) or 0) > 0 then
			targets[#targets + 1] = {
				name = M.dpsUnitName(targetUnit, lang),
				raw = tonumber(value)
			}

			if targetUnit ~= row.battleUnit and targetUnit ~= row.unit then
				hasOther = true
			end
		end
	end

	if hasOther then
		if M.DPS_HEAL_TARGET_ROWS < #targets then
			table.sort(targets, function (a, b)
				if a.raw ~= b.raw then
					return b.raw < a.raw
				end

				return a.name < b.name
			end)

			local rest = 0

			for i = #targets, M.DPS_HEAL_TARGET_ROWS + 1, -1 do
				rest = rest + targets[i].raw
				targets[i] = nil
			end

			targets[#targets + 1] = {
				last = true,
				name = language.getText("dps_heal_others", lang),
				raw = rest
			}
		end

		result.sections[2] = {
			title = language.getText("dps_heal_targets", lang),
			rows = M.dpsHealRows(targets, total)
		}
	end

	return result
end

function M.dpsShieldSourceName(source, unit, lang)
	local kind = tostring(source or ""):match("^([^:]*)")

	if kind == "skill" then
		return M.dpsSkillName(unit, lang) or language.getText("dps_heal_others", lang)
	elseif kind == "awakening" or kind == "item" or kind == "synergy" then
		local name = M.dpsHealSourceName(source, unit, lang)

		if name ~= language.getText("dps_heal_awakening", lang) then
			return name
		end
	end

	return language.getText("dps_heal_others", lang)
end

function M.dpsTakenBreakdown(row, lang)
	local total = math.max(0, math.floor((tonumber(row and row.damage) or 0) + 0.5))
	local shield = math.min(total, math.max(0, math.floor((tonumber(row and row.skillDamage) or 0) + 0.5)))
	local unit = row and (row.battleUnit or row.unit)
	local result = {
		columns = true,
		text = language.getText("dps_tab_taken", lang),
		total = tostring(total),
		sections = {}
	}

	if total <= 0 then
		return result
	end

	result.sections[1] = {
		rows = M.dpsHealRows({
			{
				name = language.getText("dps_taken_hp", lang),
				raw = total - shield
			},
			{
				name = language.getText("dps_taken_shield", lang),
				raw = shield
			}
		}, total)
	}

	if shield <= 0 then
		return result
	end

	local sources = {}

	for key, value in pairs(row.shieldSrc or {}) do
		if (tonumber(value) or 0) > 0 then
			sources[#sources + 1] = {
				name = M.dpsShieldSourceName(key, unit, lang),
				raw = tonumber(value)
			}
		end
	end

	for fromUnit, value in pairs(row.shieldFrom or {}) do
		if (tonumber(value) or 0) > 0 then
			sources[#sources + 1] = {
				name = M.dpsUnitName(fromUnit, lang),
				raw = tonumber(value)
			}
		end
	end

	if #sources == 0 then
		sources[1] = {
			name = language.getText("dps_heal_others", lang),
			raw = shield
		}
	end

	if M.DPS_HEAL_TARGET_ROWS < #sources then
		table.sort(sources, function (a, b)
			if a.raw ~= b.raw then
				return b.raw < a.raw
			end

			return a.name < b.name
		end)

		local rest = 0

		for i = #sources, M.DPS_HEAL_TARGET_ROWS + 1, -1 do
			rest = rest + sources[i].raw
			sources[i] = nil
		end

		sources[#sources + 1] = {
			last = true,
			name = language.getText("dps_heal_others", lang),
			raw = rest
		}
	end

	result.sections[2] = {
		title = language.getText("dps_shield_sources", lang),
		rows = M.dpsHealRows(sources, shield)
	}

	return result
end

-- 绘制治疗/承伤明细悬浮窗(右对齐数值列)
-- [?] 数值列右界与标题行距的个别像素量待核对。
function M.drawDpsHealTip(ui, tip)
	local font = ui.tooltip and ui.tooltip.font or ui.font

	if not font then
		return
	end

	local mx = tonumber(tip.mx or 0) or 0
	local my = tonumber(tip.my or 0) or 0
	local padX = 4
	local gapY = 4
	local colGap = 8
	local sectionGap = 4
	local savedFont = love.graphics.getFont()
	local savedR, savedG, savedB, savedA = love.graphics.getColor()

	love.graphics.setFont(font)

	local titleW = font:getWidth(tip.text)
	local pctW = 0
	local amountW = font:getWidth(tip.total or "")
	local lineCount = 1
	local sectionBreaks = 0

	for i, section in ipairs(tip.sections or {}) do
		if i > 1 then
			sectionBreaks = sectionBreaks + 1
		end

		if section.title then
			titleW = math.max(titleW, font.getWidth(font, section.title))
			lineCount = lineCount + 1
		end

		for _, row in ipairs(section.rows) do
			titleW = math.max(titleW, font.getWidth(font, row.name))
			pctW = math.max(pctW, font.getWidth(font, row.pct))
			amountW = math.max(amountW, font.getWidth(font, row.amount))
			lineCount = lineCount + 1
		end
	end

	local linePitch = font:getHeight() + 1 + 4
	local boxW = nil

	if pctW > 0 then
		boxW = math.floor(padX + titleW + colGap + pctW + colGap + amountW + padX + 0.5)
	else
		boxW = math.floor(padX + titleW + colGap + amountW + padX + 0.5)
	end

	local boxH = math.floor(font:getHeight() + linePitch * (lineCount - 1) + sectionGap * sectionBreaks + padX * 2 + (lineCount > 1 and 1 or 0) + 0.5)
	local boxX = math.floor(mx + gapY + 0.5)
	local boxY = math.floor(my - boxH - gapY + 0.5)
	local screenW = ui.virtual and ui.virtual.W or 640
	local screenH = ui.virtual and ui.virtual.H or 360

	if screenW < math.floor(mx + gapY + 0.5) + boxW then
		boxX = math.floor(mx - boxW - gapY + 0.5)
	end

	if boxY < 0 then
		boxY = math.floor(my + gapY + 0.5)
	end

	boxX = clamp(boxX, 0, math.max(0, screenW - boxW))
	boxY = clamp(boxY, 0, math.max(0, screenH - boxH))

	if not ui.tooltip or not ui.tooltip.drawPixelRoundedRect then
		love.graphics.setColor(0, 0, 0, 0.95)
		love.graphics.rectangle("fill", boxX, boxY, boxW, boxH)
	else
		ui.tooltip:drawPixelRoundedRect(boxX, boxY, boxW, boxH, {
			0,
			0,
			0,
			0.95
		}, nil)
	end

	local function printRight(text, rightX, y)
		love.graphics.print(text, rightX - font:getWidth(text), y)
	end

	local curY = boxY + padX - 1

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.print(tip.text, boxX + padX, curY)
	printRight(tip.total or "", boxX + boxW - padX + 1, curY)

	for i, section in ipairs(tip.sections or {}) do
		if i > 1 then
			curY = curY + sectionGap
		end

		if section.title then
			curY = curY + linePitch

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.print(section.title, boxX + padX, curY)
		end

		for _, row in ipairs(section.rows) do
			curY = curY + linePitch

			love.graphics.setColor(0.88, 0.82, 0.73, 1)
			love.graphics.print(row.name, boxX + padX, curY)
			printRight(row.amount, boxX + boxW - padX + 1 - (pctW > 0 and pctW + colGap or 0), curY)
			love.graphics.setColor(0.6, 0.56, 0.5, 1)
			printRight(row.pct, boxX + boxW - padX + 1, curY)
		end
	end

	if savedFont then
		love.graphics.setFont(savedFont)
	end

	love.graphics.setColor(savedR, savedG, savedB, savedA)
end

-- DPS 行的数字滚动/条形跟随/排序动画推进
function M.updateDpsRowAnimations(ui, rows, bf, dt)
	if type(rows) ~= "table" then
		return rows
	end

	local cfg = ui and ui.dpsWindow and ui.dpsWindow.slotList or {}
	local countUpDur = math.max(0.05, tonumber(cfg.countUpDur or 0.65) or 0.65)
	local barFollowSpeed = math.max(0.1, tonumber(cfg.barFollowSpeed or 9) or 9)
	local orderFollowSpeed = math.max(0.1, tonumber(cfg.orderFollowSpeed or 8) or 8)
	local step = math.max(0, math.min(0.1, tonumber(dt) or 0))
	local inBattle = bf and bf.mode == "battle"
	local maxDamage = 0

	for _, row in ipairs(rows) do
		maxDamage = math.max(maxDamage, math.max(0, tonumber(row and row.damage) or 0))
	end

	local function animateValue(unit, prefix, target)
		local valueKey = prefix .. "Value"
		local startKey = prefix .. "Start"
		local targetKey = prefix .. "Target"
		local timeKey = prefix .. "Time"
		local current = tonumber(unit[valueKey])

		if current == nil then
			current = inBattle and 0 or target
		end

		if tonumber(unit[targetKey]) ~= target then
			unit[startKey] = current
			unit[targetKey] = target
			unit[timeKey] = 0
		end

		if target < current then
			current = target
			unit[startKey] = target
			unit[timeKey] = countUpDur
		elseif current < target then
			local t = math.min(countUpDur, (tonumber(unit[timeKey]) or 0) + step)
			local start = tonumber(unit[startKey]) or current

			current = start + (target - start) * t / countUpDur
			unit[timeKey] = t

			if countUpDur <= t then
				current = target
			end
		end

		unit[valueKey] = current

		return math.max(0, math.floor(current + 0.0001))
	end

	local barK = 1 - math.exp(-barFollowSpeed * step)
	local orderK = 1 - math.exp(-orderFollowSpeed * step)

	for i, row in ipairs(rows) do
		local unit = row.battleUnit or row
		local damage = math.max(0, math.floor((tonumber(row.damage) or 0) + 0.5))
		local skillDamage = math.min(damage, math.max(0, math.floor((tonumber(row.skillDamage) or 0) + 0.5)))

		row.displayDamage = animateValue(unit, "_dpsDisplayDamage", damage)
		row.displaySkillDamage = animateValue(unit, "_dpsDisplaySkillDamage", skillDamage)

		local damageFrac = maxDamage > 0 and clamp(damage / maxDamage, 0, 1) or 0
		local skillFrac = maxDamage > 0 and clamp(skillDamage / maxDamage, 0, 1) or 0
		local bar = tonumber(unit._dpsDisplayBar)

		if bar == nil then
			bar = inBattle and 0 or damageFrac
		end

		local skillBar = tonumber(unit._dpsDisplaySkillBar)

		if skillBar == nil then
			skillBar = inBattle and 0 or skillFrac
		end

		skillBar = skillBar + (skillFrac - skillBar) * barK
		bar = bar + (damageFrac - bar) * barK

		if math.abs(bar - damageFrac) < 0.0005 then
			bar = damageFrac
		end

		if math.abs(skillBar - skillFrac) < 0.0005 then
			skillBar = skillFrac
		end

		unit._dpsDisplayBar = bar
		unit._dpsDisplaySkillBar = skillBar
		row.displayBar = clamp(bar, 0, 1)
		row.displaySkillBar = clamp(skillBar, 0, row.displayBar)

		local itemFrac = maxDamage > 0 and clamp(math.min(damage - skillDamage, math.max(0, math.floor((tonumber(row.itemDamage) or 0) + 0.5))) / maxDamage, 0, 1) or 0
		local itemBar = tonumber(unit._dpsDisplayItemBar)

		if itemBar == nil then
			itemBar = inBattle and 0 or itemFrac
		end

		itemBar = itemBar + (itemFrac - itemBar) * barK

		if math.abs(itemBar - itemFrac) < 0.0005 then
			itemBar = itemFrac
		end

		unit._dpsDisplayItemBar = itemBar
		row.displayItemBar = clamp(itemBar, 0, math.max(0, row.displayBar - row.displaySkillBar))

		local order = tonumber(unit._dpsDisplayOrder)

		if order == nil then
			order = i
		end

		order = order + (i - order) * orderK

		if math.abs(order - i) < 0.001 then
			order = i
		end

		unit._dpsDisplayOrder = order
		row.displayOrder = order
	end

	return rows
end

M.DPS_ITEM_COLOR = {
	0.8784313725490196,
	0.6588235294117647,
	0.22745098039215686,
	1
}

function M.dpsItemShareWidth(row, maxDamage, barW, limit, used)
	if not row then
		return 0
	end

	return math.min(math.max(0, limit - used), math.floor(barW * (row.displayItemBar or maxDamage > 0 and clamp(math.max(0, math.floor((tonumber(row.itemDamage) or 0) + 0.5)) / maxDamage, 0, 1) or 0) + 0.5))
end

M.DPS_TABS = {
	{
		id = "damage",
		nameKey = "dps_tab_damage"
	},
	{
		id = "taken",
		nameKey = "dps_tab_taken"
	},
	{
		id = "heal",
		nameKey = "dps_tab_heal"
	},
	{
		id = "kills",
		nameKey = "dps_tab_kills"
	}
}

M.DPS_TAB_TOP = 228

M.DPS_BAR_COLORS = {
	damage = {
		base = {
			0.788235294117647,
			0.35294117647058826,
			0.21176470588235294,
			1
		},
		shadow = {
			0.4235294117647059,
			0.14901960784313725,
			0.058823529411764705,
			1
		}
	},
	taken = {
		base = {
			0.7529411764705882,
			0.2196078431372549,
			0.2196078431372549,
			1
		},
		shadow = {
			0.3607843137254902,
			0.10588235294117647,
			0.10588235294117647,
			1
		},
		second = {
			0.5843137254901961,
			0.6784313725490196,
			0.7058823529411765,
			1
		}
	},
	heal = {
		base = {
			0.30980392156862746,
			0.6588235294117647,
			0.35294117647058826,
			1
		},
		shadow = {
			0.14901960784313725,
			0.3137254901960784,
			0.16862745098039217,
			1
		}
	},
	kills = {
		base = {
			0.5843137254901961,
			0.6784313725490196,
			0.7058823529411765,
			1
		},
		shadow = {
			0.30980392156862746,
			0.37254901960784315,
			0.40784313725490196,
			1
		}
	}
}

M.DPS_PANEL_TONES = {
	light = {
		0.3843137254901961,
		0.3333333333333333,
		0.396078431372549,
		1
	},
	dark = {
		0.1803921568627451,
		0.13333333333333333,
		0.1843137254901961,
		1
	},
	body = {
		0.24313725490196078,
		0.20784313725490197,
		0.27450980392156865,
		1
	},
	hover = {
		0.21176470588235294,
		0.17254901960784313,
		0.23137254901960785,
		1
	}
}

function M.getDpsTab(ui)
	local window = ui and ui._dpsWindow

	return window and window.tab or "damage"
end

function M.dpsBarColors(ui, window)
	local entry = M.DPS_BAR_COLORS[window and window.tab or "damage"] or M.DPS_BAR_COLORS.damage

	return entry.base, entry.shadow, entry.second or ui and ui.skillDamageColor or {
		0.2901960784313726,
		0.5607843137254902,
		0.9058823529411765,
		1
	}
end

function M.dpsTabRows(rows, tab)
	if type(rows) ~= "table" or tab == nil or tab == "damage" then
		return rows
	end

	local mapped = {}

	for i, row in ipairs(rows) do
		local entry = {
			unit = row.unit,
			battleUnit = row.battleUnit,
			kind = row.kind,
			sym = row.sym,
			tab = tab,
			_order = i
		}

		if tab == "taken" then
			entry.damage = (tonumber(row.taken) or 0) + (tonumber(row.takenShield) or 0)
			entry.itemDamage = 0
			entry.skillDamage = tonumber(row.takenShield) or 0
			entry.shieldFrom = row.shieldFrom
			entry.shieldSrc = row.shieldSrc
		elseif tab == "kills" then
			entry.itemDamage = 0
			entry.skillDamage = 0
			entry.damage = tonumber(row.kills) or 0
			entry.runKills = tonumber(row.runKills) or 0
		else
			entry.skillDamage = 0
			entry.damage = tonumber(row.healed) or 0
			entry.itemDamageBy = row.healedItemBy
			entry.itemDamage = tonumber(row.healedItem) or 0
			entry.healTo = row.healTo
			entry.healSrc = row.healSrc
		end

		mapped[#mapped + 1] = entry
	end

	table.sort(mapped, function (a, b)
		if a.damage ~= b.damage then
			return b.damage < a.damage
		end

		return a._order < b._order
	end)

	return mapped
end

M.DPS_TAB_HANG = 28

function M.dpsTabRects(ui, panel)
	local cfg = ui and ui.dpsWindow and ui.dpsWindow.tabs or {}
	local x0 = panel.x + (tonumber(cfg.x) or 502)
	local y0 = panel.y + M.DPS_TAB_TOP
	local w = tonumber(cfg.w) or 30
	local gap = tonumber(cfg.gap) or 2
	local rects = {}

	for i, tab in ipairs(M.DPS_TABS) do
		rects[i] = {
			tab = tab,
			x = x0 + (i - 1) * (w + gap),
			y = y0,
			w = w,
			h = M.DPS_TAB_HANG
		}
	end

	return rects
end

function M.dpsTabIconPath(tab)
	return "src/sprites/icons/dpstab/" .. tab.id .. ".png"
end

M._dpsTabIcons = {}

function M.dpsTabIcon(path)
	if M._dpsTabIcons[path] == nil then
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img.setFilter(img, "nearest", "nearest")
		end

		M._dpsTabIcons[path] = ok and img or false
	end

	return M._dpsTabIcons[path] or nil
end

function M.dpsTabFill(x, y, w, h, color)
	if w <= 0 or h <= 0 then
		return
	end

	love.graphics.setColor(color)
	love.graphics.rectangle("fill", x, y, w, h)
end

function M.drawDpsTabs(ui, panel, ctx)
	if not ui or not panel then
		return
	end

	local tones = M.DPS_PANEL_TONES
	local fill = M.dpsTabFill
	local current = M.getDpsTab(ui)
	local hover = ui._dpsTabHover

	love.graphics.push("all")
	love.graphics.setShader()

	for _, rect in ipairs(M.dpsTabRects(ui, panel)) do
		local selected = rect.tab.id == current
		local rx = rect.x
		local right = rect.x + rect.w
		local w = rect.w
		local top = selected and rect.y - 6 or rect.y
		local bottom = rect.y + rect.h

		fill(rx + 4, top, w - 8, rect.y + rect.h - 6 - top, selected and tones.body or hover == rect.tab.id and tones.hover or tones.dark)
		fill(rx, top, 4, bottom - top, tones.light)
		fill(right - 4, top, 4, bottom - top, tones.light)
		fill(rx + 4, bottom - 2, 2, 2, tones.light)
		fill(right - 6, bottom - 2, 2, 2, tones.light)
		fill(rx, bottom, 2, 2, tones.dark)
		fill(rx + 2, bottom, w - 4, 2, tones.light)
		fill(right - 2, bottom, 2, 2, tones.dark)
		fill(rx + 2, bottom + 2, 2, 2, tones.dark)
		fill(rx + 4, bottom + 2, w - 8, 2, tones.light)
		fill(right - 4, bottom + 2, 2, 2, tones.dark)
		fill(rx + 4, bottom + 4, w - 8, 2, tones.dark)

		local icon = M.dpsTabIcon(M.dpsTabIconPath(rect.tab))

		if icon then
			local brightness = selected and 1 or hover == rect.tab.id and 0.82 or 0.55

			love.graphics.setColor(brightness, brightness, brightness, 1)
			love.graphics.draw(icon, rx + 4 + math.floor((w - 8 - icon:getWidth() * 2) * 0.5), rect.y + math.floor((bottom - rect.y - icon:getHeight() * 2) * 0.5), 0, 2, 2)
		end
	end

	love.graphics.pop()
end

function M.setDpsTab(ui, state, tab)
	if not getDpsWindow(ui) or M.getDpsTab(ui) == tab then
		return false
	end

	local window = getDpsWindow(ui)

	window.tab = tab

	for _, row in ipairs(getBattleDpsRows(state, ui) or {}) do
		local unit = row.battleUnit or row

		for _, prefix in ipairs({
			"_dpsDisplayDamage",
			"_dpsDisplaySkillDamage"
		}) do
			unit[prefix .. "Time"] = 0
			unit[prefix .. "Target"] = nil
			unit[prefix .. "Start"] = 0
			unit[prefix .. "Value"] = 0
		end

		unit._dpsDisplayItemBar = 0
		unit._dpsDisplaySkillBar = 0
		unit._dpsDisplayBar = 0
	end

	return true
end

function M.drawDpsItemShare(ui, row, maxDamage, x, y, barW, barH, stripH, limit, used)
	local width = M.dpsItemShareWidth(row, maxDamage, barW, limit, used)

	if width <= 0 then
		return 0
	end

	local color = ui and ui.itemDamageColor or M.DPS_ITEM_COLOR
	local ix = x + limit - used - width

	love.graphics.setColor(color[1] * 0.48, color[2] * 0.48, color[3] * 0.48, color[4] or 1)

	if stripH > 0 then
		love.graphics.rectangle("fill", ix, y + barH, width, stripH)
	end

	love.graphics.setColor(color[1], color[2], color[3], color[4] or 1)
	love.graphics.rectangle("fill", ix, y, width, barH)

	return width
end

function M.dpsListOffstage(ui, panel, ctx)
	if not ui or not ui._dpsWindow or not panel or not ui.virtual then
		return false
	end

	local window = ui._dpsWindow

	if window.open == true or (tonumber(window.progress) or 0) ~= 0 then
		return false
	end

	if ctx and ctx.gameOver == true then
		return false
	end

	local screenW = tonumber(ui.virtual.W) or 640

	if ui.tooltip and tonumber(ui.tooltip.mouseX) and screenW <= ui.tooltip.mouseX then
		return false
	end

	return math.floor(panel.x + (tonumber((ui.dpsWindow and ui.dpsWindow.slotList or {}).x or 476) or 476) + 0.5) >= screenW + 10
end

-- 标题自适应: 在给定宽度内求不溢出的缩放(内部辅助, 同时供 windowTitleTop 使用)
function M.windowTitleFit(ui, text, font, scale, x, extraTexts)
	font = font or love.graphics.getFont()

	local textFit = require("src.ui.widgets").text_fit
	local maxW = (ui and ui.virtual and ui.virtual.W or 640) - 4 - x

	local function fitAt(s, t)
		return textFit.fit(t, maxW, font, {
			maxLines = 2,
			maxH = 22,
			scale = s,
			steps = {
				1
			}
		})
	end

	local chosen = scale

	for _, extra in ipairs(extraTexts or {}) do
		local result = fitAt(scale, extra)

		if not result.small and not result.scroll then
			chosen = math.min(chosen, result.scale or chosen)
		end
	end

	return fitAt(chosen, text), maxW
end

-- [?] 第一返回值中的 slot5(按 fit.scale 还原)待核对。
function M.windowTitleTop(fit, font, scale, y, rect)
	local lineH = math.ceil(fit.font:getHeight() * (fit.scale or 1))
	local totalH = lineH + (#fit.lines - 1) * (lineH + 2)
	local fitScale = fit.scale

	if rect and (#fit.lines > 1 or fitScale ~= scale or fit.small or fit.scroll) then
		return math.floor(rect.y + rect.h * 0.5 - (fitScale + totalH - lineH + (fit.font:getHeight() + 2) * fitScale) * 0.5), totalH
	end

	return math.floor(y + font.getHeight(font) * scale * 0.5 - 12 + 0.5) + math.floor((24 - totalH) * 0.5 + 0.5), totalH
end

function M.drawWindowTitleFitted(ui, text, font, scale, x, y, fitX, rect, extraTexts)
	font = font or love.graphics.getFont()

	local fit, maxW = M.windowTitleFit(ui, text, font, scale, fitX or x, extraTexts)
	local top, totalH = M.windowTitleTop(fit, font, scale, y, rect)

	require("src.ui.widgets").text_fit.draw(fit, x, top, maxW, totalH, {
		lineGap = 2,
		key = "window_title:" .. text
	})

	return fit, top
end

drawWindowMessageFitted = function (ui, text, font, scale, cx, cy, fitX)
	local textFit = require("src.ui.widgets").text_fit
	local halfW = math.max(16, (ui and ui.virtual and ui.virtual.W or 640) - 4 - (fitX or cx))

	textFit.draw(textFit.fit(text, halfW * 2, font or love.graphics.getFont(), {
		maxLines = 2,
		scale = scale
	}), math.floor(cx - halfW + 0.5), math.floor(cy - 14 + 0.5), halfW * 2, 28, {
		align = "center",
		key = "window_message:" .. text
	})
end

M.drawWindowMessageFitted = drawWindowMessageFitted

function M.dpsWindowTitleText(ui, ctx, tab)
	local cfg = ui and ui.dpsWindow and ui.dpsWindow.title or {}
	local lang = _G.currentGameLang or "ko"
	local inBattle = ctx and ctx.mode == "battle"

	if tab and tab ~= "damage" then
		return tostring(language.getText((inBattle and "dps_window_title_current_" or "dps_window_title_") .. tab, lang))
	end

	local key = inBattle and "dps_window_title_current" or cfg.textKey or cfg.langKey
	local text = key and language.getText(key, lang) or nil
	local fallback = language.getText(inBattle and "dps_window_title_current" or "dps_window_title", lang)

	if lang == "ko" then
		fallback = inBattle and "현재 전투 피해량" or cfg.text or fallback
	end

	return tostring(text and text ~= key and text or fallback)
end

M.SIDE_WINDOW_BOX = {
	dps = {
		498,
		10,
		640,
		228
	},
	synergy = {
		498,
		10,
		640,
		195
	}
}

function M.overSideWindow(ui, ctx, mx, my)
	if not ui or not ctx or not mx or not my or ui._sectionShortcut then
		return false
	end

	if ui._shopMode or ui._stoneMode then
		return false
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	for _, kind in ipairs({
		"dps",
		"synergy"
	}) do
		local window = ui["_" .. kind .. "Window"]

		if window and (window.open or (window.progress or 0) > 0.01) then
			local progress = clamp(window.progress or 0, 0, 1)
			local eased = 1 - (1 - progress) ^ 3

			if kind == "synergy" and (ui.synergyWindow or {}).ease == "linear" then
				eased = progress
			end

			local panel = kind == "dps" and dpsWindowPanelRect(ui, ctx, eased) or synergyWindowPanelRect(ui, ctx, eased)

			if panel then
				local box = M.SIDE_WINDOW_BOX[kind]

				if mx >= panel.x + box[1] and mx < panel.x + box[3] and my >= panel.y + box[2] and my < panel.y + box[4] then
					return true
				end

				if kind == "dps" then
					local tabRects = M.dpsTabRects(ui, panel)
					local last = tabRects[#tabRects]
					local first = tabRects[1]

					if first and last and first.x <= mx and mx < last.x + last.w and first.y <= my and my < first.y + first.h then
						return true
					end
				end
			end
		end
	end

	return false
end

function M.hitTestDpsTab(ui, box, ctx, state, mx, my)
	if not (mx and my and dpsTabHitRects(ui, box, ctx, state)) then
		return nil
	end

	local rects = dpsTabHitRects(ui, box, ctx, state)

	for _, rect in ipairs(rects) do
		if rect.x <= mx and mx < rect.x + rect.w and rect.y <= my and my < rect.y + rect.h then
			return rect.tab, rect
		end
	end

	return nil
end

function M.battleReadyShiftX(ui, ctx, readyX)
	local window = ui and ui._dpsWindow
	local progress = window and clamp(tonumber(window.progress) or 0, 0, 1) or 0

	if progress <= 0 or not readyX then
		return 0
	end

	local panel = dpsWindowPanelRect(ui, ctx, 1)

	if not panel then
		return 0
	end

	local diff = readyX - (panel.x + (tonumber((ui.dpsButton or {}).panelLeftX or (ui.dpsWindow or {}).panelLeftX or 464) or 464) - (tonumber((ui.battle and ui.battle.readyIcon or {}).dpsWindowGap) or 0))

	if diff <= 0 then
		return 0
	end

	local eased = progress

	if ((ui.dpsWindow or {}).ease or "outCubic") ~= "linear" then
		eased = 1 - (1 - progress) * (1 - progress) * (1 - progress)
	end

	return -math.floor(diff * eased + 0.5)
end

function M.handleDpsTabClick(ui, box, ctx, state, mx, my)
	local tab = M.hitTestDpsTab(ui, box, ctx, state, mx, my)

	if not tab then
		return false
	end

	M.setDpsTab(ui, state, tab.id)

	return true
end

function M.hitTestDpsButton(ui, box, ctx, mx, my, state)
	if not ui or not box or not ctx or not mx or not my then
		return false
	end

	if state and state.gameOver == true then
		return false
	end

	if isTutorialOrStoneActive(ui, state) then
		return false
	end

	if ui._shopMode or ui._stoneMode then
		return false
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	local synergyWindow = faction.isEnabled() and getSynergyWindow(ui) or nil

	if synergyWindow and synergyWindow.open == true then
		return false
	end

	local window = getDpsWindow(ui)
	local progress = window and clamp(window.progress or 0, 0, 1) or 0
	local rect = dpsButtonRect(ui, box, ctx, 1 - (1 - progress) * (1 - progress) * (1 - progress))

	if not rect then
		return false
	end

	return rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h
end

function M.toggleDpsWindow(ui, ctx)
	if isTutorialOrStoneActive(ui, ctx) then
		return false
	end

	local window = getDpsWindow(ui)

	if not window then
		return false
	end

	if ctx and ctx.gameOver == true then
		window.open = true
		window.pressUntil = 0
		window.pressKind = nil

		return true
	end

	window.pressKind = window.open and "close" or "open"
	window.pressUntil = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + math.max(0, tonumber((ui and ui.dpsButton or {}).pressDur or 0.12) or 0.12)

	if not window.open then
		local synergyWindow = getSynergyWindow(ui)

		if synergyWindow then
			synergyWindow.open = false
		end
	end

	window.open = not window.open

	return true
end

function M.closeDpsWindow(ui, reset)
	local window = getDpsWindow(ui)

	if not window then
		return false
	end

	window.open = false

	if reset then
		window.progress = 0
		window.scroll = 0
		window.scrollTarget = 0
		window.pressUntil = 0
		window.pressKind = nil
	end

	return true
end

function M.hitTestSynergyButton(ui, box, ctx, mx, my, state)
	if not faction.isEnabled() then
		return false
	end

	if not ui or not box or not ctx or not mx or not my then
		return false
	end

	if state and state.gameOver == true then
		return false
	end

	if isInBattle(ui, state) then
		return false
	end

	if ui._shopMode or ui._stoneMode then
		return false
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	local dpsWindow = getDpsWindow(ui)

	if dpsWindow and dpsWindow.open == true then
		return false
	end

	local window = getSynergyWindow(ui)
	local progress = window and clamp(window.progress or 0, 0, 1) or 0
	local eased = progress

	if ((ui and ui.synergyWindow or {}).ease or "outCubic") ~= "linear" then
		eased = 1 - (1 - progress) * (1 - progress) * (1 - progress)
	end

	local rect = synergyButtonRect(ui, box, ctx, eased)

	if not rect then
		return false
	end

	return rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h
end

function M.addPadTargets(ui, box, ctx, state, targets)
	if not ui or not box or not ctx or not targets then
		return targets
	end

	local dpsWin = getDpsWindow(ui)
	local progress = dpsWin and clamp(dpsWin.progress or 0, 0, 1) or 0
	local rect = dpsButtonRect(ui, box, ctx, 1 - (1 - progress) * (1 - progress) * (1 - progress))

	if rect and M.hitTestDpsButton(ui, box, ctx, rect.x + rect.w * 0.5, rect.y + rect.h * 0.5, state) then
		targets[#targets + 1] = {
			action = "dps",
			group = "hud",
			id = "dps",
			x = rect.x,
			y = rect.y,
			w = rect.w,
			h = rect.h
		}
	end

	if faction.isEnabled() then
		local synWin = getSynergyWindow(ui)
		local synProgress = synWin and clamp(synWin.progress or 0, 0, 1) or 0
		local eased = synProgress

		if ((ui and ui.synergyWindow or {}).ease or "outCubic") ~= "linear" then
			eased = 1 - (1 - synProgress) * (1 - synProgress) * (1 - synProgress)
		end

		local rect2 = synergyButtonRect(ui, box, ctx, eased)

		if rect2 and M.hitTestSynergyButton(ui, box, ctx, rect2.x + rect2.w * 0.5, rect2.y + rect2.h * 0.5, state) then
			targets[#targets + 1] = {
				action = "synergy",
				group = "hud",
				id = "synergy",
				x = rect2.x,
				y = rect2.y,
				w = rect2.w,
				h = rect2.h
			}
		end
	end

	if M.addDpsRowPadTargets then
		M.addDpsRowPadTargets(ui, box, ctx, state, targets)
	end

	return targets
end

function M.toggleSynergyWindow(ui, ctx)
	if not faction.isEnabled() then
		M.closeSynergyWindow(ui, true)

		return false
	end

	if isInBattle(ui, ctx) then
		return false
	end

	local window = getSynergyWindow(ui)

	if not window then
		return false
	end

	window.pressKind = window.open and "close" or "open"
	window.pressUntil = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + math.max(0, tonumber((ui and ui.synergyButton or {}).pressDur or 0.12) or 0.12)

	if not window.open then
		local dpsWindow = getDpsWindow(ui)

		if dpsWindow then
			dpsWindow.open = false
		end
	end

	window.open = not window.open

	return true
end

function M.closeSynergyWindow(ui, reset)
	local window = getSynergyWindow(ui)

	if not window then
		return false
	end

	window.open = false

	if reset then
		window.progress = 0
		window.pressUntil = 0
		window.pressKind = nil
	end

	return true
end

function M.hitTestBattleSidePanel(ui, ctx, mx, my)
	if not ui or not ctx or not mx or not my then
		return false
	end

	for _, kind in ipairs({
		"dps",
		"synergy"
	}) do
		local window = ui["_" .. kind .. "Window"]

		if window and (window.open or (window.progress or 0) > 0.01) and (kind ~= "synergy" or faction.isEnabled()) then
			local progress = clamp(window.progress or 0, 0, 1)
			local cfg = ui[kind .. "Window"] or {}
			local buttonCfg = ui[kind .. "Button"] or {}
			local eased = 1 - (1 - progress) ^ 3

			if kind == "synergy" and cfg.ease == "linear" then
				eased = progress
			end

			local panelLeftX = tonumber(buttonCfg.panelLeftX or cfg.panelLeftX or 464) or 464
			local panel = (kind == "dps" and dpsWindowPanelRect(ui, ctx, eased) or synergyWindowPanelRect(ui, ctx, eased))

			if panel and mx >= panel.x + panelLeftX and mx <= panel.x + panel.w and panel.y <= my and my <= panel.y + panel.h then
				return true
			end
		end
	end

	return false
end

M.SIDE_TAB_HOLD = 0.5

function M.noteSideTabPress(ui, box, ctx, kind)
	if not ui then
		return
	end

	local getRect = kind == "dps" and dpsButtonRect or synergyButtonRect
	local rectFull = getRect(ui, box, ctx, 1)
	local rectZero = getRect(ui, box, ctx, 0)

	if not rectFull or not rectZero then
		ui._sideTabHold = nil

		return
	end

	ui._sideTabHold = {
		x0 = math.min(rectFull.x, rectZero.x),
		x1 = math.max(rectFull.x + rectFull.w, rectZero.x + rectZero.w),
		y0 = math.min(rectFull.y, rectZero.y),
		y1 = math.max(rectFull.y + rectFull.h, rectZero.y + rectZero.h),
		untilT = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + M.SIDE_TAB_HOLD
	}
end

function M.sideTabHolds(ui, mx, my)
	if not ui or not ui._sideTabHold or not mx or not my then
		return false
	end

	local hold = ui._sideTabHold

	if hold.untilT <= (love.timer and love.timer.getTime and love.timer.getTime() or 0) then
		ui._sideTabHold = nil

		return false
	end

	return hold.x0 <= mx and mx <= hold.x1 and hold.y0 <= my and my <= hold.y1
end

function M.pointerOnSideInfo(ui, box, ctx, state, mx, my)
	if not ui or not box or not ctx or not mx or not my then
		return false
	end

	if M.sideTabHolds(ui, mx, my) then
		return true
	end

	if M.hitTestSynergyButton(ui, box, ctx, mx, my, state) then
		return true
	end

	if M.hitTestDpsButton(ui, box, ctx, mx, my, state) then
		return true
	end

	return M.overSideWindow(ui, ctx, mx, my)
end

function M.handleClassSelectionSideWindowClick(ui, box, ctx, state, mx, my, button)
	if button == 1 then
		if M.sideTabHolds(ui, mx, my) then
			return true, false
		end

		if M.hitTestSynergyButton(ui, box, ctx, mx, my, state) then
			local toggled = M.toggleSynergyWindow(ui, state)

			if toggled then
				M.noteSideTabPress(ui, box, ctx, "synergy")
			end

			return true, toggled
		end

		if M.hitTestDpsButton(ui, box, ctx, mx, my, state) then
			local toggled = M.toggleDpsWindow(ui, state)

			if toggled then
				M.noteSideTabPress(ui, box, ctx, "dps")
			end

			return true, toggled
		end

		if M.handleDpsTabClick(ui, box, ctx, state, mx, my) then
			return true, true
		end

		if M.hitTestDpsSlotList(ui, box, ctx, state, mx, my) then
			return true
		end
	end

	return M.hitTestBattleSidePanel(ui, ctx, mx, my)
end

function M.closeBattleSideWindows(ui, reset)
	if not ui then
		return false
	end

	local closedDps = M.closeDpsWindow(ui, reset)
	local closedSynergy = M.closeSynergyWindow(ui, reset)

	if ui._dpsWindow then
		ui._dpsWindow.pressUntil = 0
		ui._dpsWindow.pressKind = nil
	end

	if ui._synergyWindow then
		ui._synergyWindow.pressUntil = 0
		ui._synergyWindow.pressKind = nil
	end

	return closedDps or closedSynergy
end

function M.resetDpsWindow(ui, state)
	if ui then
		M.closeDpsWindow(ui, true)
		M.closeSynergyWindow(ui, true)

		ui._lastBattleUnitCount = nil
		ui._lastBattleDpsRows = nil
		ui._currentBattleUnitCount = nil
		ui._dpsHoverUnit = nil
		ui._dpsHoverRow = nil
		ui._dpsHoverRowIndex = nil
		ui._dpsHoverTarget = nil
		ui._dpsDamageHoverTip = nil
		ui._dpsTabHover = nil

		if ui._dpsWindow then
			ui._dpsWindow.tab = nil
		end

		ui._dpsTitleOverlayPanelRect = nil
		ui._dpsEmptyOverlayPanelRect = nil
		ui._dpsEmptyOverlayVisible = false
	end

	if state then
		state._lastBattleUnitCount = nil
		state._lastBattleDpsRows = nil
		state._currentBattleUnitCount = nil
	end

	return true
end

function M.handleDpsWheel(ui, box, ctx, state, mx, my, dy)
	if not ui or not box or not ctx or not mx or not my or not dy or dy == 0 then
		return false
	end

	if isTutorialOrStoneActive(ui, state) then
		return false
	end

	if ui._shopMode or ui._stoneMode then
		return false
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	local window = getDpsWindow(ui)

	if not window or window.open ~= true and (window.progress or 0) <= 0.01 then
		return false
	end

	local progress = clamp(window.progress or 0, 0, 1)
	local panel = dpsWindowPanelRect(ui, ctx, 1 - (1 - progress) * (1 - progress) * (1 - progress))

	if not panel then
		return false
	end

	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local listX = panel.x + (tonumber(cfg.x or 476) or 476)
	local listY = panel.y + (tonumber(cfg.y or 52) or 52)
	local slotImage = ctx and ctx.ui and ctx.ui.dpsSlot
	local wheelW = math.max(slotImage and slotImage:getWidth() * math.max(1, math.floor(tonumber(cfg.scale or 2) or 2)) or 32, tonumber(cfg.wheelW or 150) or 150)
	local viewH = math.max(1, tonumber(cfg.viewH or 156) or 156)
	local maxScroll = dpsScrollMetrics(ui, state, ctx)

	if maxScroll <= 0 then
		return false
	end

	if mx < listX or mx > listX + wheelW or my < listY or my > listY + viewH then
		return false
	end

	window.scrollTarget = clamp((window.scrollTarget or window.scroll or 0) - dy * (tonumber(cfg.scrollSpeed or 18) or 18), 0, maxScroll)

	return true
end

function M.handleSynergyWheel(ui, box, ctx, state, mx, my, dy)
	if not ui or not box or not ctx or not mx or not my or not dy or dy == 0 then
		return false
	end

	if not faction.isEnabled() or isInBattle(ui, state) then
		return false
	end

	if ui._shopMode or ui._stoneMode then
		return false
	end

	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	local window = getSynergyWindow(ui)

	if not window or window.open ~= true and (window.progress or 0) <= 0.01 then
		return false
	end

	local windowCfg = ui.synergyWindow or {}
	local progress = clamp(window.progress or 0, 0, 1)
	local eased = progress

	if (windowCfg.ease or "outCubic") ~= "linear" then
		eased = 1 - (1 - progress) * (1 - progress) * (1 - progress)
	end

	local panel = synergyWindowPanelRect(ui, ctx, eased)

	if not panel then
		return false
	end

	local viewTop, viewH, maxScroll = M.synergyListMetrics(windowCfg.factionList or {}, #M.getVisibleSynergyFactionIds(M.getSynergyFactionCounts(state)))

	if maxScroll <= 0 then
		return false
	end

	local listCfg = windowCfg.factionList or {}
	local wheelX = tonumber(listCfg.wheelX or 498) or 498
	local listTop = panel.y + viewTop

	if mx < panel.x + wheelX or my < listTop or my > listTop + viewH then
		return false
	end

	window.scrollTarget = clamp((window.scrollTarget or window.scroll or 0) - dy * (tonumber(listCfg.scrollSpeed or 18) or 18), 0, maxScroll)

	return true
end

function M.addDpsRowPadTargets(ui, box, ctx, state, targets)
	if not ui or not box or not ctx or not targets then
		return targets
	end

	if isTutorialOrStoneActive(ui, state) or ui._shopMode or ui._stoneMode then
		return targets
	end

	local window = getDpsWindow(ui)

	if not window or window.open ~= true or (window.progress or 0) <= 0.98 then
		return targets
	end

	local panel = dpsWindowPanelRect(ui, ctx, 1)

	if not panel then
		return targets
	end

	for i, rect in ipairs(M.dpsTabRects(ui, panel)) do
		targets[#targets + 1] = {
			order = 40,
			group = "hud",
			id = "dpstab" .. i,
			x = rect.x,
			y = rect.y,
			w = rect.w,
			h = rect.h
		}
	end

	local rows = getBattleDpsRows(state, ui)

	if not rows or #rows <= 0 then
		return targets
	end

	local cfg = ui.dpsWindow and ui.dpsWindow.slotList or {}
	local slotImage = ctx.ui and ctx.ui.dpsSlot
	local scale = tonumber(cfg.scale or 2) or 2
	local imgW = slotImage and slotImage:getWidth() or 17
	local imgH = slotImage and slotImage:getHeight() or 18
	local listX = panel.x + (tonumber(cfg.x or 476) or 476)
	local listY = panel.y + (tonumber(cfg.y or 52) or 52)
	local viewH = math.max(1, tonumber(cfg.viewH or 156) or 156)
	local pitch = math.max(1, imgH * math.max(1, math.floor(scale)) + (tonumber(cfg.gap or 4) or 4))

	for i, row in ipairs(rows) do
		local rowY = listY + (dpsDisplayOrder(row, i) - 1) * pitch - (window.scroll or 0)

		if listY <= rowY + imgH * scale * 0.5 and rowY + imgH * scale <= listY + viewH then
			targets[#targets + 1] = {
				group = "hud",
				id = "dpsrow" .. i,
				x = listX,
				y = rowY,
				w = imgW * scale,
				h = imgH * scale,
				order = 40 + i
			}
		end
	end

	return targets
end

function M.updateDpsHoverUnit(ui, box, ctx, state, mx, my)
	if not ui then
		return nil
	end

	local row = nil

	row, ui._dpsHoverRowIndex = dpsRowHover(ui, box, ctx, state, mx, my)
	ui._dpsHoverUnit = row and row.unit or nil
	ui._dpsHoverRow = row or nil

	local tab = M.hitTestDpsTab(ui, box, ctx, state, mx, my)

	ui._dpsTabHover = tab and tab.id or nil
	ui._dpsDamageHoverTip = tab and {
		text = language.getText(tab.nameKey, _G.currentGameLang or "ko"),
		mx = mx,
		my = my
	} or dpsRowTooltip(ui, box, ctx, state, mx, my)

	if row then
		local battleUnit = row.battleUnit
		local unit = row.unit
		local gameOver = state and state.gameOver == true
		local chosen = (gameOver and unit or not gameOver and battleUnit and battleUnit.alive ~= false and state and state.mode == "battle" and battleUnit or unit or battleUnit)

		ui._dpsHoverTarget = chosen and {
			kind = chosen == battleUnit and "ally" or row.kind or "roster",
			ref = chosen,
			sym = row.sym or chosen.sym,
			x = chosen.x or mx,
			y = chosen.y or my
		} or nil
	else
		ui._dpsHoverTarget = nil
	end

	return ui._dpsHoverUnit
end

function M.hitTestDpsSlotList(ui, box, ctx, state, mx, my)
	return dpsRowHover(ui, box, ctx, state, mx, my) ~= nil
end

function M.handleDpsSandboxTuningMousePressed(ui, box, ctx, state, mx, my, button)
	if button ~= 1 then
		return false
	end

	if not dpsWindowSandboxOpen(ui, ctx) then
		return false
	end

	local window = getDpsWindow(ui)
	local progress = clamp(window.progress or 0, 0, 1)
	local panel = dpsWindowPanelRect(ui, ctx, 1 - (1 - progress) * (1 - progress) * (1 - progress))
	local layout = panel and dpsScrollEditorLayout(ui, panel)
	local editor = getDpsScrollEditor(ui)

	if not panel or not layout or not editor then
		return false
	end

	if pointInRect2(mx, my, layout.adjust) then
		editor.active = not editor.active
		editor.drag = nil

		return true
	end

	if not editor.active then
		return false
	end

	if pointInRect2(mx, my, layout.save) then
		if saveDpsScrollTuning(ui) then
			editor.savedUntil = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + 1.25
		end

		return true
	end

	local boxRect = layout.box

	if pointInRect2(mx, my, boxRect) then
		local mode = "move"

		if mx >= boxRect.x + boxRect.w - 8 and my >= boxRect.y + boxRect.h - 8 then
			mode = "resizeBoth"
		elseif mx >= boxRect.x + boxRect.w - 8 then
			mode = "resizeW"
		elseif my >= boxRect.y + boxRect.h - 8 then
			mode = "resizeH"
		end

		editor.drag = {
			mode = mode,
			startX = mx,
			startY = my,
			boxX = boxRect.x,
			boxY = boxRect.y,
			boxW = boxRect.w,
			boxH = boxRect.h
		}

		return true
	end

	return false
end

function M.handleDpsSandboxTuningMouseMoved(ui, box, ctx, state, mx, my)
	if not dpsWindowSandboxOpen(ui, ctx) then
		return false
	end

	local editor = getDpsScrollEditor(ui)

	if not editor or not editor.active or not editor.drag then
		return false
	end

	local window = getDpsWindow(ui)
	local progress = clamp(window.progress or 0, 0, 1)
	local panel = dpsWindowPanelRect(ui, ctx, 1 - (1 - progress) * (1 - progress) * (1 - progress))

	if not panel then
		return false
	end

	local drag = editor.drag
	local dx = mx - (drag.startX or mx)
	local dy = my - (drag.startY or my)
	local newBox = {
		x = drag.boxX,
		y = drag.boxY,
		w = drag.boxW,
		h = drag.boxH
	}

	if drag.mode == "move" then
		newBox.x = drag.boxX + dx
		newBox.y = drag.boxY + dy
	elseif drag.mode == "resizeW" then
		newBox.w = drag.boxW + dx
	elseif drag.mode == "resizeH" then
		newBox.h = drag.boxH + dy
	elseif drag.mode == "resizeBoth" then
		newBox.w = drag.boxW + dx
		newBox.h = drag.boxH + dy
	end

	newBox.x = clamp(newBox.x, panel.x, panel.x + panel.w - 24)
	newBox.y = clamp(newBox.y, panel.y, panel.y + panel.h - 24)
	newBox.w = clamp(newBox.w, 24, panel.x + panel.w - newBox.x)
	newBox.h = clamp(newBox.h, 24, panel.y + panel.h - newBox.y)

	applyDpsScrollEditorBox(ui, panel, newBox)

	return true
end

function M.handleDpsSandboxTuningMouseReleased(ui)
	local editor = getDpsScrollEditor(ui)

	if editor and editor.drag then
		editor.drag = nil

		return true
	end

	return false
end

-- [?] 两个进度读取辅助(原稿 uv5/uv6)的确切定义待探针核对, 暂按窗口 progress 字段。
local function dpsDisplayProgress(ui)
	local window = getDpsWindow(ui)

	return window and window.progress or 0
end

local function synergyDisplayProgress(ui)
	local window = getSynergyWindow(ui)

	return window and window.progress or 0
end

-- 绘制 DPS 侧边按钮与展开的 DPS 面板(并按进度决定协同按钮的绘制顺序)
-- [?] 第 4/5 参数与标题跳过标志(原稿 slot25)的确切语义待核对。
function M.drawDpsButton(ui, box, ctx, arg3, arg4, state)
	local synergyEnabled = faction.isEnabled()

	if ui then
		ui._dpsHoverTipLate = nil
		ui._dpsTitleOverlayPanelRect = nil
		ui._dpsEmptyOverlayPanelRect = nil
		ui._dpsEmptyOverlayVisible = false
		ui._synergyTitleOverlayPanelRect = nil
		ui._synergyEmptyOverlayPanelRect = nil
		ui._synergyEmptyOverlayVisible = false
		ui._synergyFactionOverlayPanelRect = nil
		ui._synergyFactionOverlayCounts = nil
		ui._synergyHoveredFaction = nil
		ui._synergyFactionHoverDisabled = not synergyEnabled or isInBattle(ui, state)
	end

	if not synergyEnabled then
		M.closeSynergyWindow(ui, true)
	end

	if arg3 or arg4 then
		return
	end

	local window = getDpsWindow(ui)

	if window and state and state.gameOver == true then
		window.open = true

		local synergyWindow = getSynergyWindow(ui)

		if synergyWindow then
			synergyWindow.open = false
		end
	end

	local dpsProgress = dpsDisplayProgress(ui)
	local synProgress = synergyEnabled and synergyDisplayProgress(ui) or 0
	local synWindow = synergyEnabled and getSynergyWindow(ui) or nil
	local gameOver = state and state.gameOver == true
	local synergyFirst = false

	if not (window and window.open == true) and (not synWindow or synWindow.open ~= true) then
		synergyFirst = synProgress < dpsProgress
	end

	local rect = dpsButtonRect(ui, box, ctx, dpsProgress)

	if not rect then
		return
	end

	local img = dpsButtonImage(ui, ctx) or rect.img
	local rx = rect.x
	local ry = rect.y
	local rscale = rect.scale
	local iw = rect.iw
	local ih = rect.ih
	local cfg = ui and ui.dpsButton or {}

	if synergyEnabled and synergyFirst and not gameOver then
		drawSynergyButton(ui, box, ctx, state, synProgress)
	end

	local hover = false

	if cfg.hover ~= false and not isTutorialOrStoneActive(ui, state) and (not state or state.gameOver ~= true) and (not ui or not ui.pauseOverlayState or not ui.pauseOverlayState.active) then
		local mx = ui and ui.tooltip and ui.tooltip.mouseX
		local my = ui and ui.tooltip and ui.tooltip.mouseY

		if ui and ui.tooltip and mx and my then
			hover = rx <= mx and mx <= rx + iw * rscale and ry <= my and my <= ry + ih * rscale
		end
	end

	if hover then
		local shader = getOutlineShader()

		if shader then
			love.graphics.setShader(shader)
			shader:send("texelStep", {
				1 / math.max(1, iw),
				1 / math.max(1, ih)
			})
			shader:send("outlineColor", cfg.outlineColor or {
				0.9294117647058824,
				0.9019607843137255,
				0.9529411764705882,
				1
			})
			shader:send("threshold", cfg.outlineThreshold or 0.5)
			shader:send("radiusPx", cfg.outlineRadiusPx or 2)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(img, rx, ry, 0, rscale, rscale)
			love.graphics.setShader()
		end
	end

	local panel = dpsWindowPanelRect(ui, ctx, dpsProgress)

	if panel and ui and ui.virtual and box then
		local windowCfg = ui.dpsWindow or {}
		local titleCfg = windowCfg.title

		if titleCfg and titleCfg.highRes == false then
			ui._dpsTitleOverlayPanelRect = nil
		else
			ui._dpsTitleOverlayPanelRect = panel
		end

		love.graphics.setColor(1, 1, 1, windowCfg.alpha or 1)
		love.graphics.draw(panel.img, panel.x, panel.y, 0, panel.sx, panel.sy)
		love.graphics.setColor(1, 1, 1, 1)

		-- [?] 原稿 slot25 为真时跳过标题绘制, 该标志来源待核对。
		local skipTitle = nil

		if not skipTitle then
			drawDpsWindowTitle(ui, panel, state)
		end

		drawDpsSlotList(ui, panel, ctx, state)
		M.drawDpsTabs(ui, panel, state)
		drawDpsScrollEditor(ui, panel, state)
	end

	if ctx and ctx.ui and ctx.ui.dpsShadow then
		local shadow = ctx.ui.dpsShadow

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(shadow, math.floor(rx + (iw * rscale - shadow:getWidth() * rscale) * 0.5 + tonumber(cfg.shadowOffsetX or 0) + 0.5), math.floor(ry + (ih * rscale - shadow:getHeight() * rscale) * 0.5 + tonumber(cfg.shadowOffsetY or 0) + 0.5), 0, rscale, rscale)
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(img, rx, ry, 0, rscale, rscale)
	love.graphics.setColor(1, 1, 1, 1)

	if Controller and Controller.badge and not isTutorialOrStoneActive(ui, state) and (not state or state.gameOver ~= true) then
		Controller.badge("dps", img, rx, ry, rscale, rscale, {
			corner = "tr"
		})
	end

	if synergyEnabled and not synergyFirst and not gameOver then
		drawSynergyButton(ui, box, ctx, state, synProgress)
	end

	if panel and ui and ui.virtual and box then
		ui._dpsHoverTipLate = ui._dpsDamageHoverTip
	end
end

-- 中奖线特效: 按品级生成火花/彩带/金币/闪光/浮动文字并加入老虎机特效列表
function M.triggerSlotWinEffects(a, grid, lineIndex, grade, opts)
	local lines = {
		{
			{
				1,
				1
			},
			{
				1,
				2
			},
			{
				1,
				3
			}
		},
		{
			{
				2,
				1
			},
			{
				2,
				2
			},
			{
				2,
				3
			}
		},
		{
			{
				3,
				1
			},
			{
				3,
				2
			},
			{
				3,
				3
			}
		},
		{
			{
				1,
				1
			},
			{
				2,
				2
			},
			{
				3,
				3
			}
		},
		{
			{
				1,
				3
			},
			{
				2,
				2
			},
			{
				3,
				1
			}
		},
		{
			{
				1,
				1
			},
			{
				2,
				1
			},
			{
				3,
				1
			}
		},
		{
			{
				1,
				2
			},
			{
				2,
				2
			},
			{
				3,
				2
			}
		},
		{
			{
				1,
				3
			},
			{
				2,
				3
			},
			{
				3,
				3
			}
		}
	}
	local line = lines[lineIndex]

	if not line or not grid then
		return
	end

	local gridX = grid.x
	local gridY = grid.y
	local gridW = grid.w
	local gridH = grid.h
	local cellW = gridW / 3
	local cellH = gridH / 3
	local groundY = gridY + gridH + 40
	local confettiCount = 6
	local sparkleCount = 1
	local coinCount = 0
	local flashAlpha = 0
	local mainColor = {
		1,
		1,
		1
	}
	-- 原稿此处有一个恒为 nil 的局部量(疑似已移除的浮动文字), 因此从不生成 floatText。
	local floatText = nil
	local sparkColor = {
		1,
		0.9,
		0.3
	}
	local prism = false

	if grade == "advanced" then
		confettiCount = 12
		sparkleCount = 3
		flashAlpha = 0.08
		mainColor = {
			0.5,
			1,
			0.5
		}
		sparkColor = {
			0.5,
			1,
			0.5
		}
	elseif grade == "rare" then
		confettiCount = 20
		sparkleCount = 5
		flashAlpha = 0.18
		mainColor = {
			0.3,
			0.6,
			1
		}
		sparkColor = {
			0.3,
			0.7,
			1
		}
	elseif grade == "special" then
		confettiCount = 20
		sparkleCount = 5
		flashAlpha = 0.18
		mainColor = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118
		}
		sparkColor = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118
		}
	elseif grade == "legendary" then
		confettiCount = 35
		sparkleCount = 8
		coinCount = 0
		flashAlpha = 0.35
		mainColor = {
			1,
			0.75,
			0.15
		}
		sparkColor = {
			1,
			0.75,
			0.1
		}
	elseif grade == "prism" then
		confettiCount = 75
		sparkleCount = 15
		coinCount = 0
		flashAlpha = 0.6
		mainColor = {
			1,
			0.95,
			1
		}
		prism = true
	end

	if opts and opts.noFlash then
		flashAlpha = 0
	end

	if opts and opts.confettiMul then
		confettiCount = math.max(1, math.floor(confettiCount * opts.confettiMul + 0.5))
	end

	if opts and opts.sparkleMul then
		sparkleCount = math.floor(sparkleCount * opts.sparkleMul + 0.5)
	end

	local centers = {}

	for _, cell in ipairs(line) do
		table.insert(centers, {
			x = math.floor(gridX + (cell[2] - 1) * cellW + cellW / 2 + 0.5),
			y = math.floor(gridY + (cell[1] - 0.5) * cellH + 0.5)
		})
	end

	for _, center in ipairs(centers) do
		for _ = 1, sparkleCount do
			local angle = math.random() * math.pi * 2
			local dist = math.random(5, 25)

			table.insert(slotWinEffects, {
				type = "sparkle",
				t = 0,
				x = center.x + math.cos(angle) * dist,
				y = center.y + math.sin(angle) * dist,
				size = math.random(10, 20),
				angle = math.random() * math.pi * 2,
				vangle = (math.random() > 0.5 and 1 or -1) * (2 + math.random() * 4),
				r = sparkColor[1],
				g = sparkColor[2],
				b = sparkColor[3],
				dur = 0.4 + math.random() * 0.3
			})
		end

		for _ = 1, confettiCount do
			local angle = math.random() * math.pi * 2
			local speedMin = 60
			local speedMax = 150

			if grade == "advanced" then
				speedMax = 200
				speedMin = 80
			elseif grade == "rare" or grade == "special" then
				speedMax = 260
				speedMin = 100
			elseif grade == "legendary" then
				speedMax = 340
				speedMin = 120
			elseif grade == "prism" then
				speedMax = 480
				speedMin = 150
			end

			local speed = math.random(speedMin, speedMax)
			local r = sparkColor[1]
			local g = sparkColor[2]
			local b = sparkColor[3]

			if grade == "prism" then
				r, g, b = hsvToRgb(math.random(), 0.9, 1)
			elseif math.random() < 0.38 then
				r, g, b = hsvToRgb(math.random(), 0.78, 1)
			elseif grade == "normal" then
				local gray = 0.55 + math.random() * 0.15

				b = gray
				g = gray
				r = gray
			else
				local jitter = (math.random() * 2 - 1) * 0.15

				r = clamp(r + jitter, 0, 1)
				g = clamp(g + jitter, 0, 1)
				b = clamp(b + jitter, 0, 1)
			end

			table.insert(slotWinEffects, {
				type = "confetti",
				t = 0,
				x = center.x,
				y = center.y,
				vx = math.cos(angle) * speed,
				vy = math.sin(angle) * speed - 150,
				size = math.random(6, 12),
				angle = math.random() * math.pi * 2,
				vangle = (math.random() * 2 - 1) * (10 + math.random() * 15),
				r = r,
				g = g,
				b = b,
				dur = 1 + math.random() * 0.8
			})
		end
	end

	if coinCount > 0 then
		local cx = gridX + gridW / 2
		local cy = gridY + gridH - 15

		for _ = 1, coinCount do
			table.insert(slotWinEffects, {
				type = "coin",
				t = 0,
				x = cx + math.random() * 60 - 30,
				y = cy,
				vx = math.random() * 320 - 160,
				vy = -(350 + math.random() * 350),
				angle = math.random() * math.pi * 2,
				vangle = (math.random() * 2 - 1) * (8 + math.random() * 12),
				groundY = groundY,
				dur = 1.8 + math.random() * 0.6,
				volume = grade == "prism" and 0.5 or 0.35
			})
		end
	end

	if flashAlpha > 0 then
		table.insert(slotWinEffects, {
			type = "screenFlash",
			t = 0,
			dur = 0.35,
			r = mainColor[1],
			g = mainColor[2],
			b = mainColor[3],
			maxAlpha = flashAlpha
		})
	end

	if floatText then
		local cx = gridX + gridW / 2
		local cy = gridY + gridH / 2

		if #centers == 3 then
			cx = centers[2].x
			cy = centers[2].y
		end

		table.insert(slotWinEffects, {
			type = "floatText",
			dur = 1.1,
			t = 0,
			vy = -90,
			text = floatText,
			x = cx,
			y = cy - 20,
			r = sparkColor[1],
			g = sparkColor[2],
			b = sparkColor[3],
			rainbow = prism
		})
	end

	if assets and assets.audio then
		local sound = nil

		if grade == "normal" or grade == "advanced" then
			sound = assets.audio.custom_win
		end

		if sound then
			if grade == "advanced" and sound.setPitch then
				sound.setPitch(sound, 1.15)
			elseif sound.setPitch then
				sound.setPitch(sound, 1)
			end

			if sound.isPlaying(sound) then
				sound.stop(sound)
			end

			sound.play(sound)
		end
	end
end

function M.updateSlotWinEffects(dt)
	dt = dt or 0

	for i = #slotWinEffects, 1, -1 do
		local effect = slotWinEffects[i]

		effect.t = effect.t + dt

		if effect.dur > effect.t then
			if effect.type == "confetti" then
				effect.x = effect.x + effect.vx * dt
				effect.y = effect.y + effect.vy * dt
				effect.vy = effect.vy + 750 * dt
				effect.vx = effect.vx * math.pow(0.96, dt * 60)
				effect.angle = effect.angle + effect.vangle * dt
			elseif effect.type == "coin" then
				effect.x = effect.x + effect.vx * dt
				effect.y = effect.y + effect.vy * dt
				effect.vy = effect.vy + 1100 * dt
				effect.angle = effect.angle + effect.vangle * dt

				if effect.groundY <= effect.y and effect.vy > 0 then
					effect.y = effect.groundY
					effect.vy = -effect.vy * 0.45
					effect.vx = effect.vx * 0.65
					effect.vangle = effect.vangle * 0.5

					local clink = assets and assets.audio and assets.audio.coinClink

					if math.abs(effect.vy) > 35 and clink then
						clink:setPitch(0.85 + math.random() * 0.3)
						clink:setVolume(effect.volume or 0.3)

						if clink:isPlaying() then
							clink.stop(clink)
						end

						clink.play(clink)
					end
				end
			elseif effect.type == "sparkle" then
				effect.angle = effect.angle + effect.vangle * dt
			elseif effect.type == "floatText" then
				effect.y = effect.y + effect.vy * dt
				effect.vy = effect.vy * math.pow(0.9, dt * 60)
			end
		else
			table.remove(slotWinEffects, i)
		end
	end
end

function M.drawSlotWinEffects(ui, enabled)
	if not enabled then
		return
	end

	if #slotWinEffects == 0 then
		return
	end

	love.graphics.push("all")

	local screenW, screenH = love.graphics.getDimensions()

	for _, effect in ipairs(slotWinEffects) do
		if effect.type == "screenFlash" then
			love.graphics.setColor(effect.r, effect.g, effect.b, math.max(0, 1 - effect.t / effect.dur) * effect.maxAlpha)
			love.graphics.rectangle("fill", 0, 0, screenW, screenH)
		end
	end

	for _, effect in ipairs(slotWinEffects) do
		if effect.type == "sparkle" then
			local k = effect.t / effect.dur
			local size = effect.size * math.sin(k * math.pi)

			love.graphics.setColor(effect.r, effect.g, effect.b, 0.9 * (1 - k))
			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.rotate(effect.angle)
			love.graphics.setLineWidth(2.5)
			love.graphics.line(-size, 0, size, 0)
			love.graphics.line(0, -size, 0, size)
			love.graphics.rectangle("fill", -size * 0.25, -size * 0.25, size * 0.5, size * 0.5)
			love.graphics.pop()
		end
	end

	for _, effect in ipairs(slotWinEffects) do
		if effect.type == "confetti" then
			love.graphics.setColor(effect.r, effect.g, effect.b, math.max(0, 1 - effect.t / effect.dur))
			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.rotate(effect.angle)
			love.graphics.rectangle("fill", -effect.size / 2, -effect.size / 4, effect.size, effect.size / 2)
			love.graphics.pop()
		end
	end

	for _, effect in ipairs(slotWinEffects) do
		if effect.type == "coin" then
			local alpha = math.max(0, 1 - effect.t / effect.dur)

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.rotate(effect.angle)
			love.graphics.setColor(1, 0.85, 0.15, alpha)
			love.graphics.circle("fill", 0, 0, 7)
			love.graphics.setColor(0.85, 0.65, 0, alpha)
			love.graphics.setLineWidth(1.5)
			love.graphics.circle("line", 0, 0, 7)
			love.graphics.setColor(0.2, 0.2, 0.2, alpha * 0.8)
			love.graphics.rectangle("fill", -2, -2, 4, 4)
			love.graphics.pop()
		end
	end

	local font = getNameFont(ui) or love.graphics.getFont()

	love.graphics.setFont(font)

	for _, effect in ipairs(slotWinEffects) do
		if effect.type == "floatText" then
			local k = effect.t / effect.dur
			local scale = 1
			local alpha = 1

			if k < 0.15 then
				scale = k / 0.15 * 1.5
			elseif k < 0.8 then
				scale = 1.5 - (k - 0.15) * 0.77 * 0.5
			else
				scale = 1.11
				alpha = math.max(0, 1 - (k - 0.8) / 0.2)
			end

			love.graphics.push()
			love.graphics.translate(effect.x, effect.y)
			love.graphics.scale(scale, scale)
			love.graphics.setColor(0, 0, 0, alpha * 0.8)
			love.graphics.print(effect.text, -font.getWidth(font, effect.text) / 2 + 1.5, -font.getHeight(font) / 2 + 1.5)

			if effect.rainbow then
				local r, g, b = hsvToRgb((love.timer.getTime() * 1.5 + effect.x * 0.005) % 1, 0.9, 1)

				love.graphics.setColor(r, g, b, alpha)
			else
				love.graphics.setColor(effect.r, effect.g, effect.b, alpha)
			end

			love.graphics.print(effect.text, -font:getWidth(effect.text) / 2, -font:getHeight() / 2)
			love.graphics.pop()
		end
	end

	love.graphics.pop()
end

-- 叠加层绘制: 标题/空态/阵营列表/悬浮提示(在主绘制之后由外部调用)
function M.drawDpsTitleOverlay(ui)
	if not ui then
		return
	end

	if ui._dpsTitleOverlayPanelRect or ui._dpsEmptyOverlayPanelRect then
		local titleCfg = ui.dpsWindow and ui.dpsWindow.title

		if ui._dpsTitleOverlayPanelRect and titleCfg ~= false and (not titleCfg or titleCfg.highRes ~= false) then
			drawDpsWindowTitle(ui, ui._dpsTitleOverlayPanelRect, rawget(_G, "battlefield"))
		end

		if ui._dpsEmptyOverlayVisible and ui._dpsEmptyOverlayPanelRect then
			drawDpsEmptyText(ui, ui._dpsEmptyOverlayPanelRect)
		end
	end

	if faction.isEnabled() then
		local titleCfg = ui.synergyWindow and ui.synergyWindow.title

		if ui._synergyTitleOverlayPanelRect and titleCfg ~= false and (not titleCfg or titleCfg.highRes ~= false) then
			drawSynergyWindowTitle(ui, ui._synergyTitleOverlayPanelRect)
		end

		if ui._synergyEmptyOverlayVisible and ui._synergyEmptyOverlayPanelRect then
			drawSynergyEmptyText(ui, ui._synergyEmptyOverlayPanelRect)
		end

		if ui._synergyFactionOverlayPanelRect then
			drawSynergyFactionList(ui, ui._synergyFactionOverlayPanelRect, ui._synergyFactionOverlayCounts)
		end
	end

	if ui._dpsHoverTipLate then
		love.graphics.push("all")
		drawTooltipText(ui, ui._dpsHoverTipLate)
		love.graphics.pop()

		ui._dpsHoverTipLate = nil
	end
end

-- 释放瞬态图形资源(画布/缓存图片/特效列表等), 供场景切换时调用
-- [?] 若干单例资源的确切对应按上值顺序近似映射。
function M.releaseTransientResources()
	local function release(obj)
		if obj then
			pcall(obj.release, obj)
		end
	end

	release(bc.img)
	release(rc.img)
	release(sc.sunSprite)

	for _, img in pairs(synergyIconCache) do
		release(img)
	end

	for _, img in pairs(portraitImageCache) do
		release(img)
	end

	for _, sub in pairs(colorPixelCache) do
		if sub then
			for _, img in pairs(sub) do
				release(img)
			end
		end
	end

	colorPixelCache = {}

	release(dpsListCanvas)

	dpsListCanvas = nil
	release(fb.img)

	if auxImages[1] and auxImages[1] ~= fb.img then
		release(auxImages[1])
	end

	release(auxImages[2])
	release(auxImages[3])
	release(auxImages[4])
	release(auxImages[5])

	rc.img = nil
	sc.sunSprite = nil
	synergyIconCache = {}
	portraitImageCache = {}
	fb.img = nil
	dpsListQuad = nil
	auxImages[1] = nil
	bc.w = 0
	bc.h = 0
	bc.radius = 0
	auxImages[2] = nil
	rc.w = 0
	rc.h = 0
	rc.p2 = 0
	rc.p3 = 0
	auxImages[3] = nil
	auxImages[4] = nil
	auxImages[5] = nil
	bc.img = nil
	effectListA = {}
	effectListB = {}
	slotWinEffects = {}
end

-- DPS 列表头像: 按单位资源推导 _port 头像图并缓存(星光窃取时用原始星级信息)
-- [?] 缓存键与资源有效性判定(原稿 uv0)的确切定义待核对。
function M.dpsPortraitImage(ctx, state, row)
	if not ctx or not state or not row then
		return nil
	end

	local unit = (state.mode == "battle" and not state.gameOver and row.battleUnit) or row.unit or row.battleUnit

	if not unit then
		return nil
	end

	if type(unit._starlightTheft) == "table" then
		local theft = unit._starlightTheft
		local copy = {}

		for key, value in pairs(unit) do
			copy[key] = value
		end

		copy.star = theft.originalStar
		copy.rank = theft.originalRank
		copy.subclassKey = theft.originalSubclassKey
		copy.subclassName = theft.originalSubclassName
		copy.subclass = theft.originalSubclass
		copy._starlightTheft = nil
		unit = copy
	end

	local asset = nil

	if state.getUnitAssetForAlly then
		asset = state.getUnitAssetForAlly(state, unit)
	end

	if not asset then
		return nil
	end

	local key = asset

	if portraitImageCache[key] ~= nil then
		return portraitImageCache[key] or nil
	end

	local meta = ctx.unitsMeta and ctx.unitsMeta[key]

	if type(meta and meta.used) ~= "string" or meta.used == "" then
		return nil
	end

	local used = meta.used
	local portraitPath = used:gsub("%.png$", "_port.png")

	if portraitPath == used then
		return nil
	end

	local okInfo, info = pcall(love.filesystem.getInfo, portraitPath)

	if not okInfo or not info then
		return nil
	end

	local ok, img = pcall(function ()
		if portraitPath:gsub("\\", "/"):find("/05Prism/", 1, true) then
			local data = love.image.newImageData(portraitPath)

			require("src.ui.effects").prism_portrait.recolor(data)
			data:release()

			return love.graphics.newImage(data)
		end

		return love.graphics.newImage(portraitPath)
	end)

	if ok and img then
		img.setFilter(img, "nearest", "nearest")

		portraitImageCache[key] = img

		return img
	end

	return nil
end

M.getGradeGlowShader = exportGradeGlowShader
M.getPrismGlowShader = exportPrismGlowShader
M.getPrismFoilShader = exportPrismFoilShader
M.getLegendaryFoilShader = exportLegendaryFoilShader
M.getTintedFoilShader = exportTintedFoilShader
M.getLegendarySweepShader = exportLegendarySweepShader
M.getSilhouetteShader = exportSilhouetteShader
M.getUnitColorSwapShader = exportUnitColorSwapShader

return M
