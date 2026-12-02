-- src/ui/imprint.lua
-- Imprint (soul-split / absorb) panel UI: draws the unit imprint panel, the
-- absorb/upgrade/convert/confirm modal flows, the HUD gain tab and the
-- battlefield preview card. Owns all panel interaction state (hover, hold,
-- triggers) and lazily builds the fonts and shaders it needs.
-- Reconstructed from stripped LuaJIT bytecode; the disassembly listing was
-- treated as ground truth wherever the ljd draft was garbled.

if jit then
	jit.off(true, true)
end

local Const = require("src.data.constants")
local screenLayout = require("src.ui.screen").layout
local assets = require("src.data.assets")
local randomOption = require("src.data.randomoption")
local language = require("src.data.language")
local fontResolver = require("src.data.font_resolver")
local skillData = require("src.data.skill")
local factionData = require("src.data.faction")
local progressBar = require("src.ui.widgets").progress_bar

local CHINESE_FONT_PATH = "src/data/font/Chinese/arkpixel10.ttf"
local DEFAULT_FONT_SIZE = 10
local FONT_STYLE = "normal"

local M = {}
M._cancelTriggered = false
M._convertTriggered = false
M._upgradeTriggered = false
M._upgradeSlot = nil
M._confirmTriggered = false
M._confirmSlot = nil
M._confirmAction = nil
M._changeTriggered = false
M._changeSlot = nil

local function isChinese()
	return fontResolver.isChinese()
end

local function currentLang()
	return _G.currentGameLang or "ko"
end

-- If the host installed a Chinese/Latin fallback font factory, let it wrap
-- the given font; otherwise keep the font as-is.
local function applyChineseLatinFallback(font)
	local fallbackFn = rawget(_G, "getChineseLatinFallbackFont")

	if type(fallbackFn) == "function" then
		local result = fallbackFn(font)

		if result then
			return result
		end
	end

	return font
end

local function measureTextWidth(font, text)
	if not font then
		return 0
	end

	local measureFn = rawget(_G, "measureChineseMixedTextWidth")

	if type(measureFn) == "function" then
		local ok, width = pcall(measureFn, tostring(text or ""), font)

		if ok and type(width) == "number" then
			return width
		end
	end

	return font:getWidth(tostring(text or ""))
end

local function fontHeight(font, fallback)
	local alt = applyChineseLatinFallback(font)

	if alt then
		local h = alt:getHeight()

		if h then
			return h
		end
	end

	if font then
		local h = font:getHeight()

		if h then
			return h
		end
	end

	return fallback or 12
end

-- Full-featured font loader: swaps in the Chinese pixel font when the
-- language is Chinese, registers fallbacks and the Chinese shadow font.
local function loadFont(path, size)
	if isChinese() then
		path = CHINESE_FONT_PATH
		size = size or DEFAULT_FONT_SIZE
	end

	if type(path) ~= "string" or path == "" or not love.filesystem.getInfo(path) then
		return nil
	end

	local ok, font

	if not path:lower():match("%.ttf$") and not path:lower():match("%.otf$") then
		ok, font = pcall(love.graphics.newFont, path)
	else
		ok, font = pcall(love.graphics.newFont, path, size or DEFAULT_FONT_SIZE, FONT_STYLE)
	end

	if ok and font then
		font:setFilter("nearest", "nearest")
		fontResolver.attachFallbacks(font, path)

		if isChinese() and _G.registerChineseShadowFont then
			_G.registerChineseShadowFont(font)
		end

		return font
	end

	return nil
end

-- Minimal font loader (no fallback registration), used for fallback faces.
local function loadFontSimple(path, size)
	if type(path) ~= "string" or path == "" or not love.filesystem.getInfo(path) then
		return nil
	end

	local ok, font
	local lowerPath = tostring(path):lower()

	if lowerPath:match("%.ttf$") or lowerPath:match("%.otf$") then
		ok, font = pcall(love.graphics.newFont, path, size or DEFAULT_FONT_SIZE, FONT_STYLE)
	else
		ok, font = pcall(love.graphics.newFont, path)
	end

	if ok and font then
		font:setFilter("nearest", "nearest")

		return font
	end

	return nil
end

local function registerFontEffects(font, path, resolvedPath, lang)
	if _G.maybeRegisterSLineTtfTextEffect then
		_G.maybeRegisterSLineTtfTextEffect(font, path, resolvedPath, lang)
	end

	if isChinese() and _G.registerChineseLatinFallbackFont then
		_G.registerChineseLatinFallbackFont(font, loadFontSimple(_G.resolveChineseLatinFallbackPath and _G.resolveChineseLatinFallbackPath(path) or path, DEFAULT_FONT_SIZE))
	end

	return font
end

-- Returns the effective font path for the current language plus the language
-- code itself. Chinese always uses the bundled pixel font.
local function resolveFontPath(path)
	local lang = currentLang()
	local resolved

	if isChinese() and CHINESE_FONT_PATH then
		resolved = CHINESE_FONT_PATH
	else
		resolved = fontResolver.resolve(path, lang)
	end

	if type(resolved) ~= "string" or resolved == "" then
		resolved = path
	end

	return resolved, lang
end


local outlineShaderCache = nil

local function getOutlineShader()
	if outlineShaderCache then
		return outlineShaderCache
	end

	outlineShaderCache = love.graphics.newShader([[
    extern vec2 texelStep;      // texture coord offset equal to 1 screen pixel
    extern vec4 outlineColor;   // RGBA
    extern float threshold;     // alpha threshold
    extern float radiusPx;      // outline radius in px (1.0 to 2.0 for sub-pixel logic)
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold){
        vec2 s = texelStep;

        // Layer 1: Immediate cardinal neighbors (1px) -> Always Solid
        float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
        float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
        float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
        float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;
        
        if (max(max(aL, aR), max(aU, aD)) > threshold) {
            return outlineColor;
        }

        // Layer 2: Sub-pixel extension (Hard Cut)
        // If radius is 1.15, we draw 15% of the 2nd pixel layer solid, then cut off.
        if (radiusPx > 1.0) {
            float extra = radiusPx - 1.0;
            vec2 pos = tc / texelStep;
            vec2 f = fract(pos); // 0..1 within current texel

            // Left-Left Source (Expanding Right)
            float aLL = Texel(tex, tc + vec2(-s.x * 2.0, 0.0)).a;
            if (aLL > threshold && f.x < extra) return outlineColor;

            // Right-Right Source (Expanding Left)
            float aRR = Texel(tex, tc + vec2( s.x * 2.0, 0.0)).a;
            if (aRR > threshold && f.x > (1.0 - extra)) return outlineColor;

            // Up-Up Source (Expanding Down)
            float aUU = Texel(tex, tc + vec2(0.0, -s.y * 2.0)).a;
            if (aUU > threshold && f.y < extra) return outlineColor;

            // Down-Down Source (Expanding Up)
            float aDD = Texel(tex, tc + vec2(0.0,  s.y * 2.0)).a;
            if (aDD > threshold && f.y > (1.0 - extra)) return outlineColor;
        }
      }
      return vec4(0.0);
    }
  ]])

	return outlineShaderCache
end

local glowShaderCache = nil

local function getGlowShader()
	if glowShaderCache then
		return glowShaderCache
	end

	glowShaderCache = love.graphics.newShader([[
    extern vec4 glowColor;
    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
        vec2 uv = texture_coords - 0.5;
        vec2 d = abs(uv) - 0.22; // Slightly larger core
        float dist = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
        // Sharper transition for "less blurry" look
        float alpha = 1.0 - smoothstep(0.0, 0.12, dist);
        alpha = pow(alpha, 1.2);
        return glowColor * alpha;
    }
  ]])

	return glowShaderCache
end

local whitePixelCache = nil

local function getWhitePixel()
	if whitePixelCache then
		return whitePixelCache
	end

	local data = love.image.newImageData(1, 1)

	data:setPixel(0, 0, 1, 1, 1, 1)

	whitePixelCache = love.graphics.newImage(data)

	return whitePixelCache
end

local statInfoIconCache = nil

local function getStatInfoIcon()
	if statInfoIconCache == false then
		return nil
	end

	if not statInfoIconCache then
		local ok, img = pcall(love.graphics.newImage, "src/sprites/icons/sloticons/statinfo.png")

		if not ok or not img then
			statInfoIconCache = false
		else
			img:setFilter("nearest", "nearest")

			statInfoIconCache = img
		end
	end

	return statInfoIconCache or nil
end

local absorbLockIconsCache = nil

local function getAbsorbLockIcons()
	if absorbLockIconsCache == false then
		return nil
	end

	if not absorbLockIconsCache then
		local icons = {}

		for key, path in pairs({
			unlocked = "src/sprites/icons/sloticons/absorbunlock.png",
			locked = "src/sprites/icons/sloticons/absorblock.png"
		}) do
			local ok, img = pcall(love.graphics.newImage, path)

			if not ok or not img then
				absorbLockIconsCache = false

				return nil
			end

			img:setFilter("nearest", "nearest")

			icons[key] = img
		end

		absorbLockIconsCache = icons
	end

	return absorbLockIconsCache
end

-- Panel interaction/animation state (hover, press, preview, hold, scales).
local state = {
	replaceHoveringNext = false,
	replaceHovering = false,
	v = 0,
	changeBtnTimer = 0,
	confirmBtnTimer = 0,
	upgradeBtnTimer = 0,
	convertBtnTimer = 0,
	cancelBtnTimer = 0,
	changeBtnPressed = false,
	confirmBtnPressed = false,
	upgradeBtnPressed = false,
	convertBtnPressed = false,
	cancelBtnPressed = false,
	changeBtnScale = 1,
	confirmBtnScale = 1,
	upgradeBtnScale = 1,
	convertBtnScale = 1,
	cancelBtnScale = 1,
	previewScale = 1,
	previewTargetY = 0,
	previewAlpha = 0,
	previewY = -100,
	convertHovering = false,
	blinkTimer = 0,
	holdTimer = 0,
	slotScales = {
		1,
		1,
		1,
		1,
		1
	},
	impactScales = {
		0,
		0,
		0,
		0,
		0
	},
	floatOffsets = {
		0,
		0,
		0,
		0,
		0
	},
	actionBtnScales = {
		1,
		1,
		1,
		1,
		1
	}
}

local nameFontKey = nil
local nameFontCache = nil

-- BMFont used for unit names on the panel (Galmuri), cached per language.
local function loadNameFont()
	local resolvedPath, lang = resolveFontPath("src/data/font/Galmuri9WS.fnt")
	local key = tostring(lang) .. "|" .. tostring(resolvedPath)

	if nameFontKey ~= key then
		local font = loadFont(resolvedPath, isChinese() and DEFAULT_FONT_SIZE or nil)

		if font then
			registerFontEffects(font, "src/data/font/Galmuri9WS.fnt", resolvedPath, lang)
		end

		nameFontCache = font or nil
		nameFontKey = key
	end

	return nameFontCache
end

-- Second Galmuri name-font getter with its own key/cache cells, used by the
-- battlefield preview; reloadLanguageFonts resets both getters' cells.
local nameFontKeyA = nil
local nameFontCacheA = nil

local function loadNameFontA()
	local resolvedPath, lang = resolveFontPath("src/data/font/Galmuri9WS.fnt")
	local key = tostring(lang) .. "|" .. tostring(resolvedPath)

	if nameFontKeyA ~= key then
		local font = loadFont(resolvedPath, isChinese() and DEFAULT_FONT_SIZE or nil)

		if font then
			registerFontEffects(font, "src/data/font/Galmuri9WS.fnt", resolvedPath, lang)
		end

		nameFontCacheA = font or nil
		nameFontKeyA = key
	end

	return nameFontCacheA
end

local specialShaderCache = nil

local function getSpecialShader()
	if specialShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 u_old1; extern vec3 u_new1;
      extern vec3 u_old2; extern vec3 u_new2;
      extern vec3 u_old3; extern vec3 u_new3;

      vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
          vec4 texColor = Texel(texture, texture_coords);
          vec3 rgb = texColor.rgb;
          float tol = 0.05;
          if (distance(rgb, u_old1) < tol) {
              rgb = u_new1;
          } else if (distance(rgb, u_old2) < tol) {
              rgb = u_new2;
          } else if (distance(rgb, u_old3) < tol) {
              rgb = u_new3;
          }
          return vec4(rgb, texColor.a) * color;
      }
    ]])

		if not ok or not shader then
			specialShaderCache = false
		else
			specialShaderCache = shader

			shader:send("u_old1", {
				0.3843137254901961,
				0.3333333333333333,
				0.396078431372549
			})
			shader:send("u_new1", {
				0.6509803921568628,
				0.37254901960784315,
				0.6039215686274509
			})
			shader:send("u_old2", {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961
			})
			shader:send("u_new2", {
				0.25882352941176473,
				0.13333333333333333,
				0.23529411764705882
			})
			shader:send("u_old3", {
				0.24313725490196078,
				0.20784313725490197,
				0.27450980392156865
			})
			shader:send("u_new3", {
				0.44313725490196076,
				0.20392156862745098,
				0.3843137254901961
			})
		end
	end

	return specialShaderCache or nil
end

local advancedShaderCache = nil

local function getAdvancedShader()
	if advancedShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 u_old1; extern vec3 u_new1;
      extern vec3 u_old2; extern vec3 u_new2;
      extern vec3 u_old3; extern vec3 u_new3;

      vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
          vec4 texColor = Texel(texture, texture_coords);
          vec3 rgb = texColor.rgb;
          float tol = 0.05; // Increased tolerance for robust color matching
          if (distance(rgb, u_old1) < tol) {
              rgb = u_new1;
          } else if (distance(rgb, u_old2) < tol) {
              rgb = u_new2;
          } else if (distance(rgb, u_old3) < tol) {
              rgb = u_new3;
          }
          return vec4(rgb, texColor.a) * color;
      }
    ]])

		if ok and shader then
			advancedShaderCache = shader

			shader:send("u_old1", {
				0.3843137254901961,
				0.3333333333333333,
				0.396078431372549
			})
			shader:send("u_new1", {
				0.41568627450980394,
				0.5490196078431373,
				0.4470588235294118
			})
			shader:send("u_old2", {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961
			})
			shader:send("u_new2", {
				0.17647058823529413,
				0.23921568627450981,
				0.19215686274509805
			})
			shader:send("u_old3", {
				0.24313725490196078,
				0.20784313725490197,
				0.27450980392156865
			})
			shader:send("u_new3", {
				0.25882352941176473,
				0.3607843137254902,
				0.28627450980392155
			})
		else
			advancedShaderCache = false
		end
	end

	return advancedShaderCache or nil
end

local rareShaderCache = nil

local function getRareShader()
	if rareShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 u_old1; extern vec3 u_new1;
      extern vec3 u_old2; extern vec3 u_new2;
      extern vec3 u_old3; extern vec3 u_new3;

      vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
          vec4 texColor = Texel(texture, texture_coords);
          vec3 rgb = texColor.rgb;
          float tol = 0.05; // Increased tolerance for robust color matching
          if (distance(rgb, u_old1) < tol) {
              rgb = u_new1;
          } else if (distance(rgb, u_old2) < tol) {
              rgb = u_new2;
          } else if (distance(rgb, u_old3) < tol) {
              rgb = u_new3;
          }
          return vec4(rgb, texColor.a) * color;
      }
    ]])

		if ok and shader then
			rareShaderCache = shader

			shader:send("u_old1", {
				0.3843137254901961,
				0.3333333333333333,
				0.396078431372549
			})
			shader:send("u_new1", {
				0.3607843137254902,
				0.4549019607843137,
				0.5725490196078431
			})
			shader:send("u_old2", {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961
			})
			shader:send("u_new2", {
				0.13725490196078433,
				0.17647058823529413,
				0.23921568627450981
			})
			shader:send("u_old3", {
				0.24313725490196078,
				0.20784313725490197,
				0.27450980392156865
			})
			shader:send("u_new3", {
				0.20784313725490197,
				0.29411764705882354,
				0.4196078431372549
			})
		else
			rareShaderCache = false
		end
	end

	return rareShaderCache or nil
end

local legendaryShaderCache = nil

local function getLegendaryShader()
	if legendaryShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 u_old1; extern vec3 u_new1;
      extern vec3 u_old2; extern vec3 u_new2;
      extern vec3 u_old3; extern vec3 u_new3;

      vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
          vec4 texColor = Texel(texture, texture_coords);
          vec3 rgb = texColor.rgb;
          float tol = 0.05;
          if (distance(rgb, u_old1) < tol) {
              rgb = u_new1;
          } else if (distance(rgb, u_old2) < tol) {
              rgb = u_new2;
          } else if (distance(rgb, u_old3) < tol) {
              rgb = u_new3;
          }
          return vec4(rgb, texColor.a) * color;
      }
    ]])

		if not ok or not shader then
			legendaryShaderCache = false
		else
			legendaryShaderCache = shader

			shader:send("u_old1", {
				0.3843137254901961,
				0.3333333333333333,
				0.396078431372549
			})
			shader:send("u_new1", {
				0.6274509803921569,
				0.5294117647058824,
				0.35294117647058826
			})
			shader:send("u_old2", {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961
			})
			shader:send("u_new2", {
				0.21568627450980393,
				0.16470588235294117,
				0.11764705882352941
			})
			shader:send("u_old3", {
				0.24313725490196078,
				0.20784313725490197,
				0.27450980392156865
			})
			shader:send("u_new3", {
				0.43137254901960786,
				0.3333333333333333,
				0.19607843137254902
			})
		end
	end

	return legendaryShaderCache or nil
end

local prismShaderCache = nil

local function getPrismShader()
	if prismShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern number u_time;
      extern vec3   u_uiBase;   // #3e3546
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
        vec4 base = Texel(tex, tc); // The slot background image
        if (base.a <= 0.001) return vec4(0.0);
        
        vec2 dir = u_dir;
        if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
        else dir = normalize(dir);
        vec2 ortho = vec2(-dir.y, dir.x); 
        
        float u = dot(tc, dir) * u_scale + (u_time / max(u_cycle, 0.001));
        float v = dot(tc, ortho) * u_scale;
        
        // Use grain uniforms as requested to match the tooltip filter perfectly
        float grainLine = abs(sin(dot(tc, ortho) * u_grainScale));
        float grainNoise = hash(tc * 97.0);
        float grain = mix(grainLine, grainNoise, 0.25);
        
        float film = u_filmAmp * (0.5 + 0.5 * sin(6.28318 * (u * u_filmFreq + grainNoise * 0.15)));
        float x = u + film;
        
        // Rainbow palettes matching the tooltip specifically (Substantially increased brightness)
        vec3 colBP = palette(x, vec3(0.75, 0.70, 0.78), vec3(0.25, 0.20, 0.28), vec3(1.00, 1.00, 1.00), vec3(0.10, 0.43, 0.78));
        vec3 colWide = palette(u, vec3(0.72), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66));
        vec3 foil = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));
        
        float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
        float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
        float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.15;
        
        // Apply grain multiplier like in tooltip foil
        float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
        vec3 outRGB = foil * grainMul + spec;
        
        // Harmonize with UI Base (#3e3546) - Reduced UI base weight to let rainbow shine through much more
        outRGB = mix(u_uiBase, outRGB, 0.82);
        
        // Saturation & Gain
        float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
        outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));
        
        // Apply to base slot lighting with massive gain multiplier to prevent "darkening" the slot
        float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
        outRGB *= (luma * u_colorGain * 1.5);
        
        return vec4(outRGB, base.a) * color;
      }
    ]])

		if not ok or not shader then
			prismShaderCache = false
		else
			prismShaderCache = shader
		end
	end

	return prismShaderCache or nil
end

local factionShaderCache = nil

-- Recolor shader that shifts the absorb-all portrait tint to green.
local function getFactionShader()
	if factionShaderCache == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec3 u_old1; extern vec3 u_new1;
      extern vec3 u_old2; extern vec3 u_new2;

      vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
          vec4 texColor = Texel(texture, texture_coords);
          vec3 rgb = texColor.rgb;
          float tol = 0.05;
          if (distance(rgb, u_old1) < tol) {
              rgb = u_new1;
          } else if (distance(rgb, u_old2) < tol) {
              rgb = u_new2;
          }
          return vec4(rgb, texColor.a) * color;
      }
    ]])

		if not ok or not shader then
			factionShaderCache = false
		else
			factionShaderCache = shader

			shader:send("u_old1", {
				0.5411764705882353,
				0.35294117647058826,
				0.41568627450980394
			})
			shader:send("u_new1", {
				0.43137254901960786,
				0.5411764705882353,
				0.43529411764705883
			})
			shader:send("u_old2", {
				0.30980392156862746,
				0.20392156862745098,
				0.23921568627450981
			})
			shader:send("u_new2", {
				0.24313725490196078,
				0.35294117647058826,
				0.24705882352941178
			})
		end
	end

	return factionShaderCache or nil
end

local function clamp01(value)
	if value < 0 then
		return 0
	end

	if value > 1 then
		return 1
	end

	return value
end

local function romanNumeral(n)
	return ({
		"I",
		"II",
		"III",
		"IV",
		"V"
	})[tonumber(n) or 1] or tostring(n)
end

local function roundHalf(value)
	return math.floor((value or 0) + 0.5)
end

-- Truncates text with an ellipsis until it fits maxWidth (UTF-8 aware tail
-- chopping, matching the original byte-pattern gsub).
local function fitTextToWidth(font, text, maxWidth)
	if not font or not text then
		return text
	end

	if maxWidth <= 0 then
		return ""
	end

	if measureTextWidth(font, text) <= maxWidth then
		return text
	end

	local out = text

	while #out > 0 and maxWidth < measureTextWidth(font, out .. "…") do
		out = out:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
	end

	if #out == 0 then
		return ""
	end

	return out .. "…"
end


-- Prints text wrapped to width, preferring the rich-text/stat-icon path and
-- the text_fit block path when a line limit applies.
local function printWrapped(font, text, x, y, width, lineH, maxLines)
	if not font then
		love.graphics.printf(text or "", x, y, width, "left")

		return
	end

	local str = tostring(text or "")

	if str == "" or width <= 0 then
		return
	end

	if str:find("{[%w_]+%.png}") and _G.__slotWrapRichTextWithStatIcons and _G.__slotDrawRichTextWithStatIcons then
		local textFit = require("src.ui.widgets").text_fit
		local blockH = (math.max(1, maxLines or #_G.__slotWrapRichTextWithStatIcons(str, width, {
			font = font
		})) - 1) * lineH + font:getHeight()

		textFit.drawBlock(textFit.fitBlock(str, width, blockH, font, {
			lineH = lineH,
			wrap = _G.__slotWrapRichTextWithStatIcons
		}), x, y, width, blockH, {
			key = "imprint:" .. str,
			draw = _G.__slotDrawRichTextWithStatIcons
		})

		return
	end

	local _, lines = font:getWrap(str, width)

	if not lines or #lines == 0 then
		return
	end

	if maxLines and maxLines > 0 and maxLines < #lines then
		local textFit = require("src.ui.widgets").text_fit

		if maxLines == 1 then
			textFit.draw(textFit.fit(str, width, font, {}), x, y, width, font:getHeight(), {
				key = "imprint:" .. str
			})

			return
		end

		local blockH = (maxLines - 1) * lineH + font:getHeight()

		textFit.drawBlock(textFit.fitBlock(str, width, blockH, font, {
			lineH = lineH
		}), x, y, width, blockH, {
			key = "imprint:" .. str
		})

		return
	end

	for i = 1, #lines do
		love.graphics.print(lines[i], x, y + (i - 1) * lineH)
	end
end

M._printFitted = function (font, text, x, y, width)
	local textFit = require("src.ui.widgets").text_fit
	local fitted = textFit.fit(text, width, font, {})

	textFit.draw(fitted, x, y, width, font:getHeight(), {
		key = "imprint_name:" .. tostring(text)
	})

	return fitted.width, fitted.font, fitted.scale or 1
end

M._buttonTextW = function (hasIcon, width)
	return math.max(16, (hasIcon and width - 6 or width) - 16)
end

M.GAIN_TAB_INNER_W = 49
M.GAIN_TAB_MAX_EXTRA = 70

-- Draws the HUD gain tab plate, stretching its middle slice by `extra` px
-- using a cached set of quads.
M._drawGainPlate = function (img, x, y, extra)
	if not extra or extra <= 0 then
		love.graphics.draw(img, x, y)

		return
	end

	local imgW, imgH = img:getDimensions()

	extra = math.min(extra, M.GAIN_TAB_MAX_EXTRA)

	local tabW = 41
	local tabH = 20
	local lipH = 8
	local cornerW = 24
	local quads = M._gainPlateQuads

	if not quads or quads.w ~= imgW or quads.h ~= imgH or quads.extra ~= extra then
		quads = {
			w = imgW,
			h = imgH,
			extra = extra,
			tabLeft = love.graphics.newQuad(0, 0, tabW, tabH, imgW, imgH),
			tabMid = love.graphics.newQuad(tabW - 1, 0, 1, tabH, imgW, imgH),
			tabRight = love.graphics.newQuad(tabW, 0, imgW - tabW, tabH, imgW, imgH),
			lipLeft = love.graphics.newQuad(0, tabH, tabW, lipH, imgW, imgH),
			lipMid = love.graphics.newQuad(tabW - 1, tabH, 1, lipH, imgW, imgH),
			lipRight = love.graphics.newQuad(tabW, tabH, imgW - cornerW - extra - tabW, lipH, imgW, imgH),
			lipCorner = love.graphics.newQuad(imgW - cornerW, tabH, cornerW, lipH, imgW, imgH),
			body = love.graphics.newQuad(0, tabH + lipH, imgW, imgH - tabH - lipH, imgW, imgH)
		}
		M._gainPlateQuads = quads
	end

	love.graphics.draw(img, quads.tabLeft, x, y)
	love.graphics.draw(img, quads.tabMid, x + tabW, y, 0, extra, 1)
	love.graphics.draw(img, quads.tabRight, x + tabW + extra, y)
	love.graphics.draw(img, quads.lipLeft, x, y + tabH)
	love.graphics.draw(img, quads.lipMid, x + tabW, y + tabH, 0, extra, 1)
	love.graphics.draw(img, quads.lipRight, x + tabW + extra, y + tabH)
	love.graphics.draw(img, quads.lipCorner, x + imgW - cornerW, y + tabH)
	love.graphics.draw(img, quads.body, x, y + tabH + lipH)
end

-- How many lines of lineH fit into height (at least 1).
local function countFitLines(height, lineH)
	if not height or not lineH or lineH <= 0 then
		return 1
	end

	return math.max(1, math.floor(height / lineH))
end

local function countWrappedLines(font, text, width)
	if not text then
		return 1
	end

	if not font or not font.getWrap then
		return 1
	end

	if not width or width <= 0 then
		return 1
	end

	if tostring(text):find("{hp.png}", 1, true) and _G.__slotWrapRichTextWithStatIcons then
		return math.max(1, #_G.__slotWrapRichTextWithStatIcons(text, width, {
			font = font
		}))
	end

	local _, lines = font:getWrap(tostring(text), width)

	if not lines or #lines == 0 then
		return 1
	end

	return #lines
end

local function unitDisplayName(unit)
	if not unit then
		return language.getText("unit.name.유닛", _G.currentGameLang or "ko")
	end

	local sym = unit.sym or unit.role == "archer" and "A" or unit.role == "spear" and "S" or "W"
	local rank = unit.rank or unit.star or 1
	local lang = _G.currentGameLang or "ko"
	local className = nil

	if type(_G.classNameBy) == "function" then
		local ok, result = pcall(_G.classNameBy, sym, rank)

		if ok then
			className = result
		end
	end

	if unit.subclassName then
		return language.translateUnitName(tostring(unit.subclassName), lang)
	end

	if unit.name then
		return language.translateUnitName(tostring(unit.name), lang)
	end

	if className then
		return language.translateUnitName(tostring(className), lang)
	end

	if unit.subclass then
		return language.translateUnitName(tostring(unit.subclass), lang)
	end

	return tostring(sym)
end

local function unitSymbolIcon(unit)
	if not unit then
		return "⚔"
	end

	local sym = unit.sym

	if unit.role == "archer" or sym == "A" then
		return "🏹"
	end

	if unit.role == "spear" or sym == "S" then
		return "🔱"
	end

	if sym == "M" then
		return "✨"
	end

	if sym == "H" then
		return "🐎"
	end

	if sym == "D" then
		return "🗡"
	end

	return "⚔"
end

local function nameWithIcon(unit)
	return tostring(unitSymbolIcon(unit)) .. " " .. tostring(unitDisplayName(unit))
end

local function normalizeGrade(grade)
	if not grade then
		return "normal"
	end

	local g = tostring(grade):lower()

	if g == "normal" or g == "common" then
		return "normal"
	end

	if g == "special" then
		return "special"
	end

	if g == "advanced" then
		return "advanced"
	end

	if g == "rare" or g == "r" then
		return "rare"
	end

	if g == "legendary" or g == "legend" or g == "l" then
		return "legendary"
	end

	if g == "prism" or g == "p" then
		return "prism"
	end

	return "normal"
end

-- The imprint a unit carries is fully determined by its symbol and grade:
-- each symbol has one imprint per grade tier (normal tier = the else case).
function M.getImprintFromUnit(unit)
	if not unit then
		return nil
	end

	local definitions = Const.imprint and Const.imprint.definitions

	if not definitions then
		return nil
	end

	local def = nil
	local grade = normalizeGrade(unit.grade)
	local sym = unit.sym

	if sym == "Joker" or sym == "J" then
		if grade == "special" then
			def = definitions.shrink
		end
	elseif sym == "W" then
		if grade == "prism" then
			def = definitions.majesty
		elseif grade == "legendary" then
			def = definitions.earthquake
		elseif grade == "rare" then
			def = definitions.self_destruct
		elseif grade == "advanced" then
			def = definitions.bash
		else
			def = definitions.brace
		end
	elseif sym == "S" then
		if grade == "prism" then
			def = definitions.undying_soul
		elseif grade == "legendary" then
			def = definitions.soul_split
		elseif grade == "rare" then
			def = definitions.fear
		elseif grade == "advanced" then
			def = definitions.knockback
		else
			def = definitions.pierce
		end
	elseif sym == "A" then
		if grade == "prism" then
			def = definitions.timeless
		elseif grade == "legendary" then
			def = definitions.skyward_strike
		elseif grade == "rare" then
			def = definitions.chain
		elseif grade == "advanced" then
			def = definitions.blind
		else
			def = definitions.volley
		end
	elseif sym == "M" then
		if grade == "prism" then
			def = definitions.colossus_descent
		elseif grade == "legendary" then
			def = definitions.meteor
		elseif grade == "rare" then
			def = definitions.chill
		elseif grade == "advanced" then
			def = definitions.poison
		else
			def = definitions.transfer
		end
	elseif sym == "H" then
		if grade == "prism" then
			def = definitions.ruin
		elseif grade == "legendary" then
			def = definitions.revival
		elseif grade == "rare" then
			def = definitions.enlarge
		elseif grade == "advanced" then
			def = definitions.block
		else
			def = definitions.overdrive
		end
	elseif sym == "D" then
		if grade == "prism" then
			def = definitions.overlord
		elseif grade == "legendary" then
			def = definitions.shadow_clone
		elseif grade == "rare" then
			def = definitions.execute
		elseif grade == "advanced" then
			def = definitions.lifesteal
		else
			def = definitions.relentless
		end
	end

	if not def then
		return nil
	end

	local rarity = grade

	if unit.jackpot5th == true then
		rarity = "prism"
	end

	local out = {}

	for k, v in pairs(def) do
		out[k] = v
	end

	out.rarity = rarity

	return out
end

-- Fills missing display fields of an imprint def from the random-option
-- definition table (after running the soul-split migration).
local function fillImprintDef(def)
	require("src.game.combat").soul_split.migrate(def)

	if not def or not def.id then
		return def
	end

	if def.name and def.desc and def.shortDesc and def.icon then
		return def
	end

	local definitions = Const.imprint and Const.imprint.definitions

	if not (definitions and definitions[def.id]) then
		return def
	end

	local src = definitions[def.id]

	def.name = def.name or src.name
	def.icon = def.icon or src.icon
	def.maxLevel = def.maxLevel or src.maxLevel or 5

	local levelDef = src.levels and src.levels[tonumber(def.level) or 1]

	if not def.desc then
		def.desc = levelDef and levelDef.desc or src.desc
	end

	if not def.shortDesc then
		def.shortDesc = levelDef and levelDef.shortDesc or src.shortDesc
	end

	if not def.desc and src.levels and src.levels[1] then
		def.desc = src.levels[1].desc
	end

	if not def.shortDesc and src.levels and src.levels[1] then
		def.shortDesc = src.levels[1].shortDesc
	end

	return def
end

local function shallowCopy(t)
	if not t then
		return nil
	end

	local out = {}

	for k, v in pairs(t) do
		out[k] = v
	end

	return out
end

local function getBgImage()
	if M._bgImage == nil then
		local ok, img = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/Imprintbackground.png")

		if not ok or not img then
			M._bgImage = false
		else
			img:setFilter("nearest", "nearest")

			M._bgImage = img

			local okData, data = pcall(love.image.newImageData, "src/sprites/background/mainbackground/Imprintbackground.png")

			if okData and data then
				local imgW, imgH = data:getDimensions()
				local minX = imgW
				local minY = imgH
				local maxX = -1
				local maxY = -1

				for y = 0, imgH - 1 do
					for x = 0, imgW - 1 do
						local _, _, _, a = data:getPixel(x, y)

						if a > 0 then
							if x < minX then
								minX = x
							end

							if y < minY then
								minY = y
							end

							if maxX < x then
								maxX = x
							end

							if maxY < y then
								maxY = y
							end
						end
					end
				end

				if minX <= maxX and minY <= maxY then
					M._bgVisibleBounds = {
						x = minX,
						y = minY,
						w = maxX - minX + 1,
						h = maxY - minY + 1
					}
				end
			end
		end
	end

	return M._bgImage or nil
end

local function getIconImage(icon)
	if not icon then
		return nil
	end

	if type(icon) == "userdata" then
		return icon
	end

	if type(icon) ~= "string" then
		return nil
	end

	if not M._iconCache then
		M._iconCache = {}
	end

	local cached = M._iconCache[icon]

	if cached ~= nil then
		return cached or nil
	end

	local ok, img = pcall(love.graphics.newImage, icon)

	if ok and img then
		img:setFilter("nearest", "nearest")

		M._iconCache[icon] = img

		return img
	end

	M._iconCache[icon] = false

	return nil
end

local function getIconData(icon)
	if not icon then
		return nil
	end

	if type(icon) ~= "string" then
		return nil
	end

	if not M._iconDataCache then
		M._iconDataCache = {}
	end

	local cached = M._iconDataCache[icon]

	if cached ~= nil then
		return cached or nil
	end

	local ok, data = pcall(love.image.newImageData, icon)

	if ok and data then
		M._iconDataCache[icon] = data

		return data
	end

	M._iconDataCache[icon] = false

	return nil
end

-- Alpha bounds (threshold 0.05) of an icon image, cached per path.
local function getIconBounds(icon)
	if not icon or type(icon) ~= "string" then
		return nil
	end

	if not M._iconBounds then
		M._iconBounds = {}
	end

	if M._iconBounds[icon] ~= nil then
		return M._iconBounds[icon] or nil
	end

	if not love or not love.image or not love.image.newImageData then
		M._iconBounds[icon] = false

		return nil
	end

	local ok, data = pcall(love.image.newImageData, icon)

	if not ok or not data then
		M._iconBounds[icon] = false

		return nil
	end

	local imgW, imgH = data:getDimensions()
	local minX = imgW
	local minY = imgH
	local maxX = -1
	local maxY = -1

	for y = 0, imgH - 1 do
		for x = 0, imgW - 1 do
			local _, _, _, a = data:getPixel(x, y)

			if a and a > 0.05 then
				if x < minX then
					minX = x
				end

				if y < minY then
					minY = y
				end

				if maxX < x then
					maxX = x
				end

				if maxY < y then
					maxY = y
				end
			end
		end
	end

	if minX > maxX or minY > maxY then
		M._iconBounds[icon] = false
	else
		M._iconBounds[icon] = {
			minX = minX,
			minY = minY,
			maxX = maxX,
			maxY = maxY
		}
	end

	return M._iconBounds[icon] or nil
end

function M.getShortIconImage(self, id)
	if not id then
		return nil
	end

	if not M._shortIconCache then
		M._shortIconCache = {}
	end

	local cached = M._shortIconCache[id]

	if cached ~= nil then
		return cached or nil
	end

	local path = nil

	if id == "fortify" then
		path = "src/sprites/icons/imprinticons/shortsicons/shield.png"
	elseif id == "pierce" then
		path = "src/sprites/icons/imprinticons/shortsicons/multihit.png"
	elseif id == "volley" then
		path = "src/sprites/icons/imprinticons/shortsicons/swordplus.png"
	elseif id == "brace" then
		path = "src/sprites/icons/imprinticons/shortsicons/swordupgrade.png"
	elseif id == "relentless" then
		path = "src/sprites/icons/imprinticons/shortsicons/mad.png"
	elseif id == "transfer" then
		path = "src/sprites/icons/imprinticons/shortsicons/diffusion.png"
	elseif id == "overdrive" then
		path = "src/sprites/icons/imprinticons/shortsicons/hit.png"
	elseif id == "bash" then
		path = "src/sprites/icons/imprinticons/shortsicons/dizzy.png"
	elseif id == "knockback" then
		path = "src/sprites/icons/imprinticons/shortsicons/fist.png"
	elseif id == "blind" then
		path = "src/sprites/icons/imprinticons/shortsicons/blindx.png"
	elseif id == "noskill" then
		path = "src/sprites/icons/imprinticons/shortsicons/noskill.png"
	elseif id == "poison" then
		path = "src/sprites/icons/imprinticons/shortsicons/poison.png"
	elseif id == "block" then
		path = "src/sprites/icons/imprinticons/shortsicons/blockshield.png"
	elseif id == "lifesteal" then
		path = "src/sprites/icons/imprinticons/shortsicons/teeth.png"
	elseif id == "self_destruct" then
		path = "src/sprites/icons/imprinticons/shortsicons/explosion.png"
	elseif id == "earthquake" then
		path = "src/sprites/icons/imprinticons/shortsicons/earthquake.png"
	elseif id == "fear" then
		path = "src/sprites/icons/imprinticons/shortsicons/fireskeleton.png"
	elseif id == "chain" then
		path = "src/sprites/icons/imprinticons/shortsicons/multihit.png"
	elseif id == "chill" then
		path = "src/sprites/icons/imprinticons/shortsicons/ice.png"
	elseif id == "shrink" then
		path = "src/sprites/icons/imprinticons/shortsicons/shrink.png"
	elseif id == "enlarge" then
		path = "src/sprites/icons/imprinticons/shortsicons/enlarge.png"
	elseif id == "execute" then
		path = "src/sprites/icons/imprinticons/shortsicons/execute.png"
	elseif id == "meteor" then
		path = "src/sprites/icons/imprinticons/shortsicons/meteor.png"
	elseif id == "shadow_clone" then
		path = "src/sprites/icons/imprinticons/shortsicons/shadowclone.png"
	elseif id == "soul_split" then
		path = "src/sprites/icons/imprinticons/shortsicons/soul.png"
	elseif id == "revival" then
		path = "src/sprites/icons/imprinticons/shortsicons/cross.png"
	elseif id == "majesty" then
		path = "src/sprites/icons/imprinticons/shortsicons/angry.png"
	elseif id == "ruin" then
		path = "src/sprites/icons/imprinticons/shortsicons/eye.png"
	elseif id == "colossus_descent" then
		path = "src/sprites/icons/imprinticons/shortsicons/golem.png"
	elseif id == "overlord" then
		path = "src/sprites/icons/imprinticons/shortsicons/fear.png"
	elseif id == "undying_soul" then
		path = "src/sprites/icons/imprinticons/shortsicons/holy.png"
	elseif id == "timeless" then
		path = "src/sprites/icons/imprinticons/shortsicons/hourglass.png"
	elseif id == "skyward_strike" then
		path = "src/sprites/icons/imprinticons/shortsicons/launch.png"
	elseif id == "amplify" then
		path = "src/sprites/icons/imprinticons/shortsicons/skillsizeupgrade.png"
	elseif id == "starlight_theft" then
		path = "src/sprites/icons/imprinticons/shortsicons/stardebuff.png"
	end

	if path then
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img:setFilter("nearest", "nearest")

			M._shortIconCache[id] = img

			return img
		end
	end

	M._shortIconCache[id] = false

	return nil
end

-- Draws an icon fitted into a size×size box over a dim backing square.
local function drawIconFit(icon, x, y, size, alpha)
	love.graphics.setColor(0, 0, 0, 0.5 * (alpha or 1))
	love.graphics.rectangle("fill", x, y, size, size)

	local img = getIconImage(icon)

	if not img then
		return
	end

	love.graphics.setColor(1, 1, 1, 1 * (alpha or 1))

	local imgW, imgH = img:getDimensions()

	if imgW <= 0 or imgH <= 0 then
		return
	end

	local fitScale = math.min(size / imgW, size / imgH)
	local drawScale = fitScale < 1 and fitScale or math.max(1, math.floor(fitScale))

	love.graphics.draw(img, math.floor(x + (size - imgW * drawScale) * 0.5 + 0.5), math.floor(y + (size - imgH * drawScale) * 0.5 + 0.5), 0, drawScale, drawScale)
end

local alphaShaderCache = nil

local function getAlphaShader()
	if alphaShaderCache ~= nil then
		return alphaShaderCache or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords){
      vec4 t = Texel(texture, texture_coords);
      return vec4(color.rgb, t.a * color.a);
    }
  ]])

	alphaShaderCache = ok and shader and shader or false

	return alphaShaderCache or nil
end

local prismOverlayShaderCache = nil

local function getPrismOverlayShader()
	if prismOverlayShaderCache then
		return prismOverlayShaderCache
	end

	prismOverlayShaderCache = love.graphics.newShader([[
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

	return prismOverlayShaderCache
end

local prismTextShaderCache = nil

local function getPrismTextShader()
	if prismTextShaderCache then
		return prismTextShaderCache
	end

	prismTextShaderCache = love.graphics.newShader([[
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

	return prismTextShaderCache
end

M.getNameFont = loadNameFont

function M.reloadLanguageFonts()
	nameFontKey = nil
	nameFontCache = nil
	nameFontKeyA = nil
	nameFontCacheA = nil
end

local function gradeColor(unit)
	if not unit then
		return {
			1,
			1,
			1,
			1
		}
	end

	local grade = unit.grade or "normal"

	if grade == "special" then
		return {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118,
			1
		}
	end

	if grade == "advanced" then
		return {
			0.6,
			0.85,
			0.65,
			1
		}
	end

	if grade == "rare" then
		return {
			0.6,
			0.75,
			1,
			1
		}
	end

	if grade == "legendary" then
		return {
			0.9215686274509803,
			0.5725490196078431,
			0.16862745098039217,
			1
		}
	end

	return {
		1,
		1,
		1,
		1
	}
end

M._hit = M._hit or {
	active = false
}
M._modalHit = M._modalHit or {
	active = false
}
M._hudHit = M._hudHit or {
	active = false
}


-- Draws the small imprint tab that hovers over the battlefield HUD when an
-- imprint is gained, plus its optional cancel button.
function M.drawHudTab(opts, imprint, extra)
	if not opts or not imprint then
		return
	end

	extra = extra or {}

	local scale = opts.scale or 1
	local font = opts.font

	if opts.font then
		love.graphics.setFont(font)
	end

	local layout = screenLayout.compute(opts)
	local virtualW = opts.virtual and opts.virtual.W or layout and layout.screen and layout.screen.W or 1280
	local virtualH = opts.virtual and opts.virtual.H or layout and layout.screen and layout.screen.H or 720
	local tabW = math.floor(200 * scale + 0.5)
	local tabH = math.floor(56 * scale + 0.5)
	local padTop = math.floor(4 * scale + 0.5)
	local padX = math.floor(6 * scale + 0.5)
	local padName = math.floor(4 * scale + 0.5)
	local padBottom = math.floor(4 * scale + 0.5)
	local iconSize = math.floor(22 * scale + 0.5)

	if iconSize < 12 then
		iconSize = 12
	end

	local baseFontH = fontHeight(font, math.floor(12 * scale + 0.5))
	local nameLineH = math.max(1, baseFontH)
	local gapLine = math.max(1, math.floor(7 * scale + 0.5))
	local descLineH = math.max(1, baseFontH + math.max(1, math.floor(5 * scale + 0.5)))
	local textW = tabW - padX * 3 - iconSize

	if textW < 10 then
		textW = 10
	end

	local contentH = math.max(tabH, padName + nameLineH + gapLine + countWrappedLines(font, imprint.desc or "", textW) * descLineH + padBottom, math.floor(iconSize + padName + padBottom + 0.5))
	local panelX, panelY

	if layout and layout.right then
		panelX = math.floor(layout.right.x + (layout.right.w - tabW) * 0.5 + 0.5)
		panelY = math.floor(layout.right.y - contentH - padTop + 0.5)
	else
		panelX = math.floor((virtualW - tabW) / 2 + 0.5)
		panelY = math.floor(2 * scale + 0.5)
	end

	local margin = opts.margin or 0

	if panelX < margin then
		panelX = margin
	end

	if panelX + tabW > virtualW - margin then
		panelX = virtualW - margin - tabW
	end

	if panelY < margin then
		panelY = margin
	end

	if panelY + contentH > virtualH - margin then
		panelY = virtualH - margin - contentH
	end

	love.graphics.setColor(0.1, 0.1, 0.1, 0.92)
	love.graphics.rectangle("fill", panelX, panelY, tabW, contentH)
	love.graphics.setColor(0.45, 0.45, 0.45, 1)
	love.graphics.rectangle("line", panelX + 0.5, panelY + 0.5, tabW - 1, contentH - 1)

	local iconX = panelX + padX

	drawIconFit(imprint.icon, iconX, panelY + math.floor((contentH - iconSize) / 2 + 0.5), iconSize, 1)

	local textX = iconX + iconSize + padX
	local nameW = panelX + tabW - textX - padX

	if nameW < 10 then
		nameW = 10
	end

	local nameY = panelY + padName

	love.graphics.setColor(0.65, 1, 0.65, 1)
	M._printFitted(love.graphics.getFont(), language.getImprintName(imprint.id, imprint.name or "New Imprint", _G.currentGameLang or "ko"), textX, nameY, nameW)
	love.graphics.setColor(0.9, 0.9, 0.9, 1)
	printWrapped(font, language.getImprintDesc(imprint.id, imprint.level, imprint.desc or "", _G.currentGameLang or "ko"), textX, nameY + nameLineH + gapLine, nameW, descLineH, nil)
	love.graphics.setColor(1, 1, 1, 1)

	if extra.showCancel then
		local btnX = panelX
		local btnH = math.floor(26 * scale + 0.5)
		local btnY = panelY + contentH + math.floor(6 * scale + 0.5)
		local btnW = tabW
		local label = extra.cancelLabel or language.getText("imprint_absorb_cancel", _G.currentGameLang or "ko")

		if btnY + btnH > virtualH - margin then
			M._hudHit = {
				active = false
			}
		else
			love.graphics.setColor(0.12, 0.12, 0.12, 0.94)
			love.graphics.rectangle("fill", btnX, btnY, btnW, btnH)
			love.graphics.setColor(0.55, 0.55, 0.55, 1)
			love.graphics.rectangle("line", btnX + 0.5, btnY + 0.5, btnW - 1, btnH - 1)
			love.graphics.setColor(0.95, 0.95, 0.95, 1)
			love.graphics.print(label, btnX + math.floor((btnW - measureTextWidth(font, label)) * 0.5 + 0.5), btnY + math.floor((btnH - fontHeight(font, math.floor(12 * scale + 0.5))) * 0.5 + 0.5))
			love.graphics.setColor(1, 1, 1, 1)

			M._hudHit = {
				active = true,
				cancelBtn = {
					kind = "cancel",
					x = btnX,
					y = btnY,
					w = btnW,
					h = btnH
				}
			}
		end
	else
		M._hudHit = {
			active = false
		}
	end
end

function M.hudHitTest(x, y)
	local hit = M._hudHit

	if not M._hudHit or not hit.active then
		return nil
	end

	local btn = hit.cancelBtn

	if btn and btn.x <= x and x <= btn.x + btn.w and btn.y <= y and y <= btn.y + btn.h then
		return {
			kind = "cancel"
		}
	end

	return nil
end

function M.triggerCancel()
	state.cancelBtnPressed = true
	state.cancelBtnTimer = 0.15
	M._cancelTriggered = false
end

function M.triggerConvert()
	state.convertBtnPressed = true
	state.convertBtnTimer = 0.15
	M._convertTriggered = false
end

function M.triggerUpgrade(slot)
	state.upgradeBtnPressed = true
	state.upgradeBtnTimer = 0.15
	M._upgradeSlot = slot
	M._upgradeTriggered = false
end

function M.triggerConfirm(slot, action)
	state.confirmBtnPressed = true
	state.confirmBtnTimer = 0.15
	M._confirmSlot = slot
	M._confirmAction = action
	M._confirmTriggered = false
end

function M.triggerChange(slot)
	state.changeBtnPressed = true
	state.changeBtnTimer = 0.15
	M._changeSlot = slot
	M._changeTriggered = false
end

local function pointInRect(x, y, rect)
	return rect and rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

function M.hitTest(x, y)
	local hit = M._hit

	if not M._hit or not hit.active then
		return nil
	end

	if hit.slots then
		for _, rect in ipairs(hit.slots) do
			if pointInRect(x, y, rect) then
				return {
					kind = "slot",
					slot = rect.slot
				}
			end
		end
	end

	if pointInRect(x, y, hit.replaceBtn) then
		return {
			kind = "mode",
			mode = "replace"
		}
	end

	if pointInRect(x, y, hit.keepBtn) then
		return {
			kind = "mode",
			mode = "keep"
		}
	end

	return nil
end

function M.modalHitTest(x, y)
	local hit = M._modalHit

	if not M._modalHit or not hit.active then
		return nil
	end

	if hit.buttons then
		for _, rect in ipairs(hit.buttons) do
			if pointInRect(x, y, rect) then
				return {
					kind = rect.kind,
					slot = rect.slot
				}
			end
		end
	end

	if hit.arrows then
		for _, rect in ipairs(hit.arrows) do
			if pointInRect(x, y, rect) then
				return {
					kind = "arrow",
					slot = rect.slot
				}
			end
		end
	end

	return nil
end

function M.padTargets(addTarget)
	local modalHit = M._modalHit

	if M._modalHit and modalHit.active then
		for i, btn in ipairs(modalHit.buttons or {}) do
			addTarget({
				group = "modal",
				id = "imprint_" .. tostring(btn.kind) .. "_" .. tostring(btn.slot or i),
				x = btn.x,
				y = btn.y,
				w = btn.w,
				h = btn.h,
				order = i
			})
		end
	end

	local hudHit = M._hudHit

	if M._hudHit and hudHit.active and hudHit.cancelBtn then
		local btn = hudHit.cancelBtn

		addTarget({
			order = 50,
			group = "modal",
			id = "imprint_cancel",
			x = btn.x,
			y = btn.y,
			w = btn.w,
			h = btn.h
		})
	end
end

function M.boardShortcut(action, a, b)
	if action == "absorb" then
		local key = type(b) == "string" and b:sub(1, 4) ~= "pad:" and b or nil

		require("src.game.combat").mass_absorb.press(a, key == nil, key)

		return
	end

	for _, btn in ipairs((M._modalHit or {}).buttons or {}) do
		if btn.kind == "convert" and _G.Controller then
			_G.Controller.clickAt(btn.x + btn.w * 0.5, btn.y + btn.h * 0.5)

			return
		end
	end
end

function M.panelPadTargets(addTarget)
	local panelRect = M._panelRect
	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if not M._panelRect or not panelRect.drawnAt or now - panelRect.drawnAt > 0.25 then
		return nil
	end

	if (panelRect.x or -1) < 0 then
		return nil
	end

	local function addRect(id, rect)
		if rect and rect.x and rect.y and rect.w and rect.h and rect.w > 0 and rect.h > 0 then
			addTarget({
				panel = true,
				group = "hud",
				id = id,
				x = rect.x,
				y = rect.y,
				w = rect.w,
				h = rect.h
			})
		end
	end

	addRect("panel_faction", M._padFactionRect)
	addRect("panel_level", M._absorbLvRect)

	if M._absorbLockUnit then
		addRect("panel_lock", M._absorbLockRect)
	end

	for i, rect in ipairs(M._padSlotRects or {}) do
		addRect("panel_imprint" .. i, rect)
	end

	for i, rect in ipairs(M._padOptionRects or {}) do
		addRect("panel_option" .. i, rect)
	end

	local skillRect = M._skillFrameRect

	if M._skillFrameRect and skillRect.drawnAt and now - skillRect.drawnAt <= 0.25 then
		addRect("panel_skill", skillRect)
	end

	local runeRect = M._awakeningRuneRect

	if M._awakeningRuneRect and runeRect.drawnAt and now - runeRect.drawnAt <= 0.25 then
		for i, stone in ipairs(runeRect.stones or {}) do
			addRect("panel_awakening" .. i, stone)
		end
	end

	return panelRect
end

function M.absorbLvHitTest(x, y)
	local rect = M._absorbLvRect

	if not M._absorbLvRect then
		return false
	end

	if rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h then
		return true
	end

	return false
end

function M.absorbLockHitTest(x, y)
	local rect = M._absorbLockRect

	if not M._absorbLockRect or not M._absorbLockUnit then
		return nil
	end

	if rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h then
		return M._absorbLockUnit
	end

	return nil
end

function M.getAbsorbLvStats(unit)
	local multipliers = Const.evolution.getAbsorbLvMultipliers(math.max(1, math.floor(tonumber(unit and unit.absorbLV or 1) or 1)) - 1, unit and unit.grade)

	return {
		atk = (multipliers.atk - 1) * 100,
		aspd = (multipliers.aspd - 1) * 100,
		hp = (multipliers.hp - 1) * 100
	}
end

function M.getAbsorbLvHoverText(unit)
	local stats = M.getAbsorbLvStats(unit)

	return string.format(language.getText("imprint_absorb_stat_fmt", _G.currentGameLang or "ko"), stats.atk, stats.aspd, stats.hp)
end

-- The absorb modal: lists the absorber's current imprint slots on the left
-- (each with an arrow button) and the pending imprint on the right.
function M.drawModal(opts, modal)
	if not opts or not modal or not modal.active or not modal.absorber or not modal.pending then
		M._modalHit = {
			active = false
		}

		return
	end

	local scale = opts.scale or 1
	local font = opts.font

	if opts.font then
		love.graphics.setFont(font)
	end

	local layout = screenLayout.compute(opts)
	local virtualW = opts.virtual and opts.virtual.W or layout and layout.screen and layout.screen.W or 1280
	local virtualH = opts.virtual and opts.virtual.H or layout and layout.screen and layout.screen.H or 720
	local panelW = math.floor(520 * scale + 0.5)
	local panelH = math.floor(190 * scale + 0.5)
	local panelX = math.floor((virtualW - panelW) / 2 + 0.5)
	local panelY = math.floor(math.max((opts.margin or 0) + 6 * scale, (layout and layout.right and layout.right.y or math.floor(40 * scale + 0.5)) - math.floor(26 * scale + 0.5)) + 0.5)

	if panelY + panelH > virtualH - (opts.margin or 0) then
		panelY = math.max(opts.margin or 0, virtualH - (opts.margin or 0) - panelH)
	end

	local bgImage = getBgImage()

	if bgImage then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(bgImage, 0, 0)
	else
		love.graphics.setColor(0.08, 0.08, 0.08, 0.96)
		love.graphics.rectangle("fill", panelX, panelY, panelW, panelH)
		love.graphics.setColor(0.55, 0.55, 0.55, 1)
		love.graphics.rectangle("line", panelX + 0.5, panelY + 0.5, panelW - 1, panelH - 1)
	end

	local pad = math.floor(10 * scale + 0.5)
	local contentTop = panelY + pad
	local innerW = panelW - pad * 2
	local contentH = panelH - pad * 2
	local leftW = math.floor(innerW * 0.62 + 0.5)
	local rightW = innerW - leftW - math.floor(10 * scale + 0.5)
	local leftX = panelX + pad
	local rightX = panelX + pad + leftW + math.floor(10 * scale + 0.5)
	local maxSlots = math.max(1, math.min(5, math.floor(tonumber(modal.maxSlots or 1) or 1)))
	local imprints = modal.absorber.imprints or {}
	local rowGap = math.floor(4 * scale + 0.5)
	local rowH = math.floor((panelH - pad * 2 - rowGap * (maxSlots - 1)) / maxSlots)

	if rowH < math.floor(24 * scale + 0.5) then
		rowH = math.floor(24 * scale + 0.5)
	end

	local baseFontH = fontHeight(font, math.floor(12 * scale + 0.5))
	local nameLineH = math.max(1, baseFontH)
	local gapLine = math.max(1, math.floor(7 * scale + 0.5))
	local descLineH = math.max(1, baseFontH + math.max(1, math.floor(5 * scale + 0.5)))
	local iconSize = math.floor(20 * scale + 0.5)

	if iconSize < 12 then
		iconSize = 12
	end

	local arrowW = math.floor(18 * scale + 0.5)

	if arrowW < 14 then
		arrowW = 14
	end

	local arrowH = math.floor(18 * scale + 0.5)

	if arrowH < 14 then
		arrowH = 14
	end

	M._modalHit = {
		active = true,
		arrows = {}
	}

	for i = 1, maxSlots do
		local rowY = contentTop + (i - 1) * (rowH + rowGap)

		love.graphics.setColor(0.14, 0.14, 0.14, 1)
		love.graphics.rectangle("fill", leftX, rowY, leftW, rowH)
		love.graphics.setColor(0.25, 0.25, 0.25, 1)
		love.graphics.rectangle("line", leftX + 0.5, rowY + 0.5, leftW - 1, rowH - 1)

		local imprint = imprints[i]
		local iconX = leftX + math.floor(4 * scale + 0.5)

		drawIconFit(imprint and imprint.icon, iconX, rowY + math.floor(4 * scale + 0.5), math.min(iconSize, rowH - math.floor(8 * scale + 0.5)), 1)

		local arrowX = leftX + leftW - math.floor(6 * scale + 0.5) - arrowW
		local arrowY = rowY + math.floor((rowH - arrowH) / 2 + 0.5)

		table.insert(M._modalHit.arrows, {
			x = arrowX,
			y = arrowY,
			w = arrowW,
			h = arrowH,
			slot = i
		})
		love.graphics.setColor(0.1, 0.1, 0.1, 1)
		love.graphics.rectangle("fill", arrowX, arrowY, arrowW, arrowH)
		love.graphics.setColor(0.55, 0.55, 0.55, 1)
		love.graphics.rectangle("line", arrowX + 0.5, arrowY + 0.5, arrowW - 1, arrowH - 1)
		love.graphics.setColor(0.9, 0.9, 0.9, 1)
		love.graphics.printf(">", arrowX, arrowY + math.floor((arrowH - baseFontH) / 2 + 0.5), arrowW, "center")

		local nameX = iconX + iconSize + math.floor(6 * scale + 0.5)
		local nameW = arrowX - math.floor(6 * scale + 0.5) - nameX

		if nameW < 10 then
			nameW = 10
		end

		local nameY = rowY + math.floor(3 * scale + 0.5)

		if not imprint then
			love.graphics.setColor(0.6, 0.6, 0.6, 1)
			love.graphics.print(language.getText("imprint_empty_slot", _G.currentGameLang or "ko"), nameX, nameY)
		else
			love.graphics.setColor(1, 0.9, 0.5, 1)

			local slotNameText = language.getImprintName(imprint.id, imprint.name or "Unknown", _G.currentGameLang or "ko") .. " " .. romanNumeral(imprint.level or 1)

			M._printFitted(love.graphics.getFont(), slotNameText, nameX, nameY, nameW)
			love.graphics.setColor(0.9, 0.9, 0.9, 1)
			printWrapped(font, language.getImprintDesc(imprint.id, imprint.level, imprint.desc or "", _G.currentGameLang or "ko"), nameX, nameY + nameLineH + gapLine, nameW, descLineH, countFitLines(rowY + rowH - (nameY + nameLineH + gapLine) - math.floor(3 * scale + 0.5), descLineH))
		end
	end

	love.graphics.setColor(0.14, 0.14, 0.14, 1)
	love.graphics.rectangle("fill", rightX, contentTop, rightW, contentH)
	love.graphics.setColor(0.25, 0.25, 0.25, 1)
	love.graphics.rectangle("line", rightX + 0.5, contentTop + 0.5, rightW - 1, contentH - 1)

	local pending = modal.pending
	local pIconX = rightX + math.floor(6 * scale + 0.5)
	local pIconY = contentTop + math.floor(6 * scale + 0.5)
	local pIconSize = math.floor(28 * scale + 0.5)

	if pIconSize < 14 then
		pIconSize = 14
	end

	drawIconFit(pending and pending.icon, pIconX, pIconY, pIconSize, 1)

	local pNameX = pIconX + pIconSize + math.floor(8 * scale + 0.5)
	local pNameW = rightX + rightW - pNameX - math.floor(6 * scale + 0.5)

	if pNameW < 10 then
		pNameW = 10
	end

	local pNameY = contentTop + math.floor(6 * scale + 0.5)

	love.graphics.setColor(0.65, 1, 0.65, 1)

	local pendingNameText = language.getImprintName(pending.id, pending.name or "New Imprint", _G.currentGameLang or "ko") .. " " .. romanNumeral(pending.level or 1)

	M._printFitted(love.graphics.getFont(), pendingNameText, pNameX, pNameY, pNameW)
	love.graphics.setColor(0.9, 0.9, 0.9, 1)
	printWrapped(font, language.getImprintDesc(pending.id, pending.level, pending.desc or "", _G.currentGameLang or "ko"), pNameX, pNameY + nameLineH + gapLine, pNameW, descLineH, countFitLines(contentTop + contentH - (pNameY + nameLineH + gapLine) - math.floor(6 * scale + 0.5), descLineH))
end

function M.notifyAbsorb(unit, slot)
	if not unit then
		return
	end

	state.lastUnit = unit
	state.holdTimer = 1.3

	if slot then
		state.blinkUnit = unit
		state.blinkSlot = slot
		state.blinkTimer = 1
		state.impactScales[slot] = 1
		state.floatOffsets[slot] = -8
	end
end

function M.isHoldActive()
	return (state.holdTimer or 0) > 0
end

function M.cancelHold()
	state.holdTimer = 0
	state.blinkTimer = 0
	state.blinkSlot = nil
	state.blinkUnit = nil

	for i = 1, 5 do
		state.impactScales[i] = 0
		state.floatOffsets[i] = 0
	end
end

function M.hidePanelImmediately()
	state.x = nil
	state.v = 0
	state.lastUnit = nil
	state.holdTimer = 0
	state.blinkTimer = 0
	state.blinkSlot = nil
	state.blinkUnit = nil
	state.previewImprint = nil
	state.lastPreviewImprint = nil
	state.previewAlpha = 0

	for i = 1, 5 do
		state.impactScales[i] = 0
		state.floatOffsets[i] = 0
	end

	M._panelRect = nil
	M._hit = {
		active = false
	}
	M._hoveredSlot = nil
	M._hoveredAbsorbIcon = nil
	M._awakeningRuneRect = nil
	ui._awakeningPanelRect = nil
	ui._awakeningInfo = nil
	M._hoveredFaction = nil
	M._hoveredRandomOption = nil
	M._hoveredSkill = nil
	M._absorbLockRect = nil
	M._absorbLockUnit = nil
	M._absorbLockDisplayUnit = nil
end

function M.showBattlefieldPreview(imprint)
	if imprint then
		fillImprintDef(imprint)
	end

	state.previewImprint = imprint
end

function M.hideBattlefieldPreview()
	state.previewImprint = nil
end


-- Animated preview card shown above the battlefield when an imprint is
-- gained, with convert / cancel / absorb-all buttons.
function M.drawBattlefieldPreview(opts, dt, interactive, mx, my)
	state.convertHovering = false

	local layout = screenLayout.compute(opts)

	if not (layout and layout.right) then
		return
	end

	local right = layout.right
	local scale = opts.scale or 1
	local shownY = right.y + math.floor(10 * scale + 0.5)
	local hiddenY = right.y - math.floor(80 * scale + 0.5)

	if not state.previewImprint then
		state.previewY = state.previewY + (hiddenY - state.previewY) * math.min(1, dt * 10)
		state.previewAlpha = math.max(0, state.previewAlpha - dt * 10)
	else
		if state.previewAlpha <= 0 or not state.lastPreviewImprint then
			state.previewY = hiddenY
			state.lastPreviewImprint = state.previewImprint
		elseif state.lastPreviewImprint.id ~= state.previewImprint.id then
			state.lastPreviewImprint = state.previewImprint
		end

		state.previewY = state.previewY + (shownY - state.previewY) * math.min(1, dt * 12)
		state.previewAlpha = math.min(1, state.previewAlpha + dt * 8)
	end

	if state.previewAlpha <= 0 and not state.previewImprint then
		state.lastPreviewImprint = nil
		state.previewScale = 1

		return
	end

	if not state.lastPreviewImprint then
		return
	end

	local imprint = state.lastPreviewImprint
	local bgImage = M._slotBgImage
	local bgH = bgImage and bgImage:getHeight() or 40
	local bgW = M._slotBgImage and bgImage:getWidth() or 160
	local cardW = bgW

	if opts.imprintPanel and opts.imprintPanel.slotW then
		cardW = math.floor(opts.imprintPanel.slotW * scale + 0.5)
	end

	local cardX = right.x + (right.w - cardW) / 2
	local previewOffX = 0
	local previewOffY = 0

	if opts.imprintPanel and opts.imprintPanel.preview then
		previewOffX = tonumber(opts.imprintPanel.preview.offsetX or 0) * scale
		previewOffY = tonumber(opts.imprintPanel.preview.offsetY or 0) * scale
	end

	cardX = cardX + previewOffX

	local cardY = math.floor(state.previewY + previewOffY + 0.5)

	M._hoveredSlot = M._hoveredSlot or nil

	local bgOffX = 0
	local bgOffY = 0

	if opts.imprintPanel and opts.imprintPanel.slotBg then
		bgOffX = tonumber(opts.imprintPanel.slotBg.offsetX or 0)
		bgOffY = tonumber(opts.imprintPanel.slotBg.offsetY or 0)
	end

	local hovering = false

	if state.previewImprint and state.previewAlpha > 0.5 then
		local hitX = cardX + bgOffX
		local hitY = cardY + bgOffY

		if hitX <= mx and mx <= hitX + bgW and hitY <= my and my <= hitY + bgH then
			hovering = true
		end
	end

	state.previewScale = state.previewScale + ((hovering and 1.15 or 1) - state.previewScale) * math.min(1, dt * 12)

	local currentScale = state.previewScale

	if hovering then
		local hoverScale = currentScale
		local centerX = cardX + bgOffX + bgW / 2
		local centerY = cardY + bgOffY + bgH / 2

		M._hoveredSlot = {
			index = -1,
			imprint = imprint,
			x = centerX + (cardX + bgOffX + (M._slotTrimmedOffsetX or 0) - centerX) * hoverScale,
			y = centerY + (cardY + bgOffY - centerY) * hoverScale,
			w = (M._slotTrimmedW or bgW) * hoverScale,
			h = bgH * hoverScale,
			scale = currentScale,
			tooltipScale = hoverScale
		}
	end

	local centerX = cardX + bgOffX + bgW / 2
	local centerY = cardY + bgOffY + bgH / 2

	if M._gainBgImage then
		local gainBg = M._gainBgImage
		local gainW, gainH = gainBg:getDimensions()
		local gainOffX = 0
		local gainOffY = -10

		if opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.gainBg then
			gainOffX = tonumber(opts.imprintPanel.preview.gainBg.offsetX or 0)
			gainOffY = tonumber(opts.imprintPanel.preview.gainBg.offsetY or -10)
		end

		local gainLabel = opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.gainLabel
		local labelText = gainLabel and gainLabel.text or language.getText("imprint_gained_label", _G.currentGameLang or "ko")
		local font = loadNameFontA() or opts.font
		local textW = font and measureTextWidth(font, labelText) or 0
		local extra = math.min(math.max(0, math.ceil(textW + 16 - M.GAIN_TAB_INNER_W)), M.GAIN_TAB_MAX_EXTRA)
		local plateX = math.floor(centerX - gainW / 2 + gainOffX + 0.5)
		local plateY = math.floor(centerY - gainH / 2 + gainOffY + 0.5)

		love.graphics.setColor(1, 1, 1, state.previewAlpha)
		M._drawGainPlate(gainBg, plateX, plateY, extra)

		if font then
			local prevFont = love.graphics.getFont()

			love.graphics.setFont(font)

			local fitW = math.min(textW, M.GAIN_TAB_INNER_W + extra - 16)
			local innerX = fitW - extra
			local labelOffX = -42
			local labelOffY = 5

			if gainLabel then
				labelOffX = tonumber(gainLabel.offsetX or -42)
				labelOffY = tonumber(gainLabel.offsetY or 5)
			end

			love.graphics.setColor(1, 0.95, 0.8, state.previewAlpha)

			local textFit = require("src.ui.widgets").text_fit

			textFit.draw(textFit.fit(labelText, fitW, font, {}), math.floor(centerX - innerX / 2 + labelOffX + 0.5), plateY + math.floor(labelOffY + 0.5), fitW, font:getHeight(), {
				key = "imprint_gain:" .. labelText
			})
			love.graphics.setFont(prevFont)
		end
	end

	love.graphics.push()
	love.graphics.translate(centerX, centerY)
	love.graphics.scale(currentScale, currentScale)
	love.graphics.translate(-centerX, -centerY)

	local iconImage = imprint.icon and getIconImage(imprint.icon)

	if iconImage then
		local _, iconH = iconImage:getDimensions()
		local iconOffX = 4
		local iconOffY = 0

		if opts.imprintPanel and opts.imprintPanel.iconOffset then
			iconOffX = tonumber(opts.imprintPanel.iconOffset.x) or 4
			iconOffY = tonumber(opts.imprintPanel.iconOffset.y) or 0
		end

		love.graphics.setColor(1, 1, 1, state.previewAlpha)
		love.graphics.draw(iconImage, cardX + math.floor(iconOffX * scale + 0.5), cardY + math.floor((bgH - iconH) / 2) + math.floor(iconOffY * scale + 0.5))
	end

	if bgImage then
		local rarity = imprint and tostring(imprint.rarity or ""):lower()
		local shader = rarity == "special" and getSpecialShader() or rarity == "advanced" and getAdvancedShader() or (rarity == "rare" or rarity == "r") and getRareShader() or (rarity == "legendary" or rarity == "legend" or rarity == "l") and getLegendaryShader() or (rarity == "prism" or rarity == "p") and getPrismShader()

		if shader then
			local isPrism = rarity == "prism" or rarity == "p"

			if isPrism and shader:hasUniform("u_time") then
				local sendShader = shader

				local function sendIf(name, value)
					if sendShader:hasUniform(name) then
						sendShader:send(name, value)
					end
				end

				sendIf("u_time", love.timer.getTime() % 10000)
				sendIf("u_uiBase", {
					0.24313725490196078,
					0.20784313725490197,
					0.27450980392156865
				})
				sendIf("u_dir", {
					1,
					0.4
				})
				sendIf("u_cycle", 4)
				sendIf("u_scale", 2)
				sendIf("u_grainScale", 3)
				sendIf("u_grainAmp", 0.2)
				sendIf("u_filmFreq", 2)
				sendIf("u_filmAmp", 0.25)
				sendIf("u_specular", 0.5)
				sendIf("u_fresnelPow", 2.5)
				sendIf("u_colorGain", 1.8)
				sendIf("u_saturation", 1.5)
				sendIf("u_mixBP", 0.32)
			end

			love.graphics.setShader(shader)
		end

		love.graphics.setColor(1, 1, 1, state.previewAlpha)
		love.graphics.draw(bgImage, cardX + bgOffX, cardY + bgOffY, 0, 1, 1)

		if shader then
			love.graphics.setShader()
		end
	end

	local nameFont = loadNameFontA()
	local prevFont = love.graphics.getFont()

	if nameFont then
		love.graphics.setFont(nameFont)
	end

	local nameFontH = fontHeight(nameFont or opts and opts.font, 12)
	local nameBaseW = 32
	local iconImage2 = imprint.icon and getIconImage(imprint.icon)

	if iconImage2 then
		nameBaseW = iconImage2:getWidth()
	end

	local nameOffX = 8
	local nameOffY = 3
	local descOffX = 8
	local descGapY = 4

	if opts.imprintPanel then
		if opts.imprintPanel.imprintName then
			nameOffX = tonumber(opts.imprintPanel.imprintName.offsetX) or 8
			nameOffY = tonumber(opts.imprintPanel.imprintName.offsetY) or 3
		end

		if opts.imprintPanel.imprintDesc then
			descOffX = tonumber(opts.imprintPanel.imprintDesc.offsetX) or 8
			descGapY = tonumber(opts.imprintPanel.imprintDesc.gapY) or 4
		end
	end

	local nameX = cardX + nameBaseW + math.floor(nameOffX * scale + 0.5)
	local nameY = cardY + math.floor(nameOffY * scale + 0.5)

	love.graphics.setColor(1, 0.9, 0.5, state.previewAlpha)
	M._printFitted(nameFont or opts.font, language.getImprintName(imprint.id, imprint.name or "Unknown Imprint", _G.currentGameLang or "ko") .. " " .. romanNumeral(imprint.level or 1), nameX, nameY, cardX + cardW - nameX - math.floor(8 * scale + 0.5))

	local descY = nameY + nameFontH + math.floor(descGapY * scale + 0.5)
	local descX = cardX + nameBaseW + math.floor(descOffX * scale + 0.5)
	local descW = cardW - nameBaseW - math.floor(descOffX * scale + 0.5) - math.floor(4 * scale + 0.5)

	if descW < 10 then
		descW = 10
	end

	local descLineH = math.max(1, nameFontH + math.max(1, math.floor(5 * scale + 0.5)))
	local maxLines = countFitLines(cardY + bgH - descY - math.floor(3 * scale + 0.5), descLineH)

	love.graphics.setColor(0.9, 0.9, 0.9, state.previewAlpha)

	local textX = descX
	local shortIcon = M.getShortIconImage(M, imprint.id)

	if shortIcon then
		local shortW, shortH = shortIcon:getDimensions()

		love.graphics.setColor(1, 1, 1, state.previewAlpha)
		love.graphics.draw(shortIcon, descX, descY + math.floor((descLineH - shortH) / 2))

		textX = textX + shortW + math.floor(2 * scale + 0.5)
	end

	love.graphics.setColor(0.9, 0.9, 0.9, state.previewAlpha)
	printWrapped(nameFont or opts.font, language.getImprintShortDesc(imprint.id, imprint.shortDesc or "", _G.currentGameLang or "ko"), textX, descY, descW - (textX - descX), descLineH, maxLines)

	if nameFont then
		love.graphics.setFont(prevFont)
	end

	love.graphics.pop()

	if not interactive or state.previewAlpha <= 0.5 then
		M._hudHit = {
			active = false
		}
		state.cancelBtnScale = 1
		state.cancelBtnPressed = false
		state.cancelBtnTimer = 0
		state.convertBtnScale = 1
		state.convertBtnPressed = false
		state.convertBtnTimer = 0
		state.absorbAllBtnScale = 1

		if not interactive then
			M._cancelTriggered = false
			M._convertTriggered = false
			M._absorbAllTriggered = false
		end
	else
		local btnImage = M._cancelBtnImage
		local btnW = cardW
		local btnH = math.floor(26 * scale + 0.5)

		if btnImage then
			btnW, btnH = btnImage:getDimensions()
		end

		local btnGap = math.floor(6 * scale + 0.5)
		local convertInfo = interactive and M._previewConvertInfo or nil
		local hasConvert = convertInfo ~= nil
		local extraDown = 0

		if (convertInfo and convertInfo.label) ~= nil and opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.cancelBtnWhenConvert then
			extraDown = tonumber(opts.imprintPanel.preview.cancelBtnWhenConvert.extraDown or 0) * scale
		elseif hasConvert then
			extraDown = math.floor(8 * scale + 0.5)
		end

		local cancelOffX = 0
		local cancelOffY = 0

		if opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.cancelBtn then
			cancelOffX = tonumber(opts.imprintPanel.preview.cancelBtn.offsetX or 0) * scale
			cancelOffY = tonumber(opts.imprintPanel.preview.cancelBtn.offsetY or 0) * scale
		end

		local cancelBtnX = cardX + (cardW - btnW) / 2 + cancelOffX
		local cancelBtnY = cardY + bgH + btnGap + cancelOffY + extraDown
		local convertRect = nil
		local convertHovering = false

		if not hasConvert then
			state.convertBtnScale = 1
			state.convertBtnPressed = false
			state.convertBtnTimer = 0
		else
			local convertOffX = 0
			local convertOffY = 0

			if opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.convertBtn then
				convertOffX = tonumber(opts.imprintPanel.preview.convertBtn.offsetX or 0) * scale
				convertOffY = tonumber(opts.imprintPanel.preview.convertBtn.offsetY or 0) * scale
			end

			local convertX = cancelBtnX + convertOffX
			local convertY = cancelBtnY - (btnH + btnGap) + convertOffY

			convertRect = {
				kind = "convert",
				x = convertX,
				y = convertY,
				w = btnW,
				h = btnH
			}

			if convertX <= mx and mx <= convertX + btnW and convertY <= my and my <= convertY + btnH then
				convertHovering = true
				state.convertHovering = true
			end

			local targetScale = 1

			if state.convertBtnPressed then
				targetScale = 0.9
			elseif convertHovering then
				targetScale = 1.08
			end

			state.convertBtnScale = state.convertBtnScale + (targetScale - state.convertBtnScale) * math.min(1, dt * 15)

			local btnScale = state.convertBtnScale
			local convCx = convertX + btnW / 2
			local convCy = convertY + btnH / 2

			love.graphics.push()
			love.graphics.translate(convCx, convCy)
			love.graphics.scale(btnScale, btnScale)
			love.graphics.translate(-convCx, -convCy)
			love.graphics.setColor(1, 1, 1, state.previewAlpha)

			local prevShader = love.graphics.getShader()
			local alphaShader = getAlphaShader()

			if alphaShader then
				love.graphics.setShader(alphaShader)
			end

			if not btnImage then
				love.graphics.setColor(0.12, 0.12, 0.12, 0.94 * state.previewAlpha)
				love.graphics.rectangle("fill", convertX, convertY, btnW, btnH)
				love.graphics.setColor(0.55, 0.55, 0.55, state.previewAlpha)
				love.graphics.rectangle("line", convertX + 0.5, convertY + 0.5, btnW - 1, btnH - 1)
			else
				love.graphics.draw(btnImage, convertX, convertY)
			end

			if alphaShader then
				love.graphics.setShader(prevShader)
			end

			local labelText = tostring(convertInfo.label)
			local labelFont = loadNameFontA() or opts.font
			local labelOffX = 0
			local labelOffY = 0

			if opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.convertLabel then
				labelOffX = tonumber(opts.imprintPanel.preview.convertLabel.offsetX or 0) * scale
				labelOffY = tonumber(opts.imprintPanel.preview.convertLabel.offsetY or 0) * scale
			end

			if labelFont then
				love.graphics.setFont(labelFont)

				local labelFontH = labelFont:getHeight()
				local textW2 = M._buttonTextW(btnImage, btnW)
				local textFit = require("src.ui.widgets").text_fit

				love.graphics.setColor(1, 0.95, 0.8, state.previewAlpha)
				textFit.draw(textFit.fit(labelText, textW2, labelFont, {}), math.floor(convertX + btnW / 2 - textW2 / 2 + labelOffX + 0.5), math.floor(convertY + (btnH - labelFontH) / 2 + labelOffY + 0.5), textW2, labelFontH, {
					align = "center",
					key = "imprint_convert"
				})
				love.graphics.setFont(love.graphics.getFont())
			end

			love.graphics.pop()

			if btnImage and _G.Controller then
				_G.Controller.badge("spin", btnImage, convCx - (convCx - convertX) * btnScale, convCy - (convCy - convertY) * btnScale, btnScale, btnScale, {
					ctx = "modal"
				})
			end
		end

		local cancelHovering = false

		if cancelBtnX <= mx and mx <= cancelBtnX + btnW and cancelBtnY <= my and my <= cancelBtnY + btnH then
			cancelHovering = true
		end

		local cancelTarget = 1

		if state.cancelBtnPressed then
			cancelTarget = 0.9
		elseif cancelHovering then
			cancelTarget = 1.08
		end

		state.cancelBtnScale = state.cancelBtnScale + (cancelTarget - state.cancelBtnScale) * math.min(1, dt * 15)

		local cancelScale = state.cancelBtnScale
		local cancelCx = cancelBtnX + btnW / 2
		local cancelCy = cancelBtnY + btnH / 2

		love.graphics.push()
		love.graphics.translate(cancelCx, cancelCy)
		love.graphics.scale(cancelScale, cancelScale)
		love.graphics.translate(-cancelCx, -cancelCy)
		love.graphics.setColor(1, 1, 1, state.previewAlpha)

		if btnImage then
			love.graphics.draw(btnImage, cancelBtnX, cancelBtnY)
		else
			love.graphics.setColor(0.12, 0.12, 0.12, 0.94 * state.previewAlpha)
			love.graphics.rectangle("fill", cancelBtnX, cancelBtnY, btnW, btnH)
			love.graphics.setColor(0.55, 0.55, 0.55, state.previewAlpha)
			love.graphics.rectangle("line", cancelBtnX + 0.5, cancelBtnY + 0.5, btnW - 1, btnH - 1)

			local font = opts.font
			local cancelText = language.getText("imprint_absorb_cancel", _G.currentGameLang or "ko")
			local textX2 = cancelBtnX + math.floor((btnW - measureTextWidth(font, cancelText)) * 0.5 + 0.5)
			local textY2 = cancelBtnY + math.floor((btnH - fontHeight(font, math.floor(12 * scale + 0.5))) * 0.5 + 0.5)

			love.graphics.setColor(0.95, 0.95, 0.95, state.previewAlpha)

			local prevFont2 = love.graphics.getFont()

			if font then
				love.graphics.setFont(font)
			end

			love.graphics.print(cancelText, textX2, textY2)
			love.graphics.setFont(prevFont2)
		end

		local cancelLabel = opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.cancelLabel
		local cancelText2 = cancelLabel and cancelLabel.text or language.getText("imprint_absorb_cancel", _G.currentGameLang or "ko")
		local labelFont2 = loadNameFontA() or opts.font

		if labelFont2 then
			local prevFont3 = love.graphics.getFont()

			love.graphics.setFont(labelFont2)

			local labelOffX2 = 0
			local labelOffY2 = -12

			if cancelLabel then
				labelOffX2 = tonumber(cancelLabel.offsetX or 0) * scale
				labelOffY2 = tonumber(cancelLabel.offsetY or -12) * scale
			end

			local textW3 = M._buttonTextW(btnImage, btnW)
			local textFit2 = require("src.ui.widgets").text_fit

			love.graphics.setColor(1, 0.95, 0.8, state.previewAlpha)
			textFit2.draw(textFit2.fit(cancelText2, textW3, labelFont2, {}), math.floor(cancelBtnX + btnW / 2 - textW3 / 2 + labelOffX2 + 0.5), math.floor(cancelBtnY + labelOffY2 + 0.5), textW3, labelFont2:getHeight(), {
				align = "center",
				key = "imprint_absorb_cancel"
			})
			love.graphics.setFont(prevFont3)
		end

		love.graphics.pop()

		if btnImage and _G.Controller then
			_G.Controller.badge("back", btnImage, cancelCx - (cancelCx - cancelBtnX) * cancelScale, cancelCy - (cancelCy - cancelBtnY) * cancelScale, cancelScale, cancelScale, {
				ctx = "modal"
			})
		end

		love.graphics.setColor(1, 1, 1, 1)

		M._hudHit = {
			active = true,
			cancelBtn = {
				kind = "cancel",
				x = cancelBtnX,
				y = cancelBtnY,
				w = btnW,
				h = btnH
			}
		}

		if convertRect then
			M._modalHit = M._modalHit or {
				active = true,
				buttons = {},
				arrows = {}
			}
			M._modalHit.active = true
			M._modalHit.buttons = M._modalHit.buttons or {}

			table.insert(M._modalHit.buttons, convertRect)
		end

		local battlefield = rawget(_G, "battlefield")
		local absorbCount = require("src.game.combat").mass_absorb.count(battlefield)

		if absorbCount > 0 and btnImage then
			local previewCfg = opts.imprintPanel and opts.imprintPanel.preview
			local absorbAllX = cancelBtnX
			local absorbAllY = cancelBtnY + (previewCfg and previewCfg.cancelBtnWhenConvert and tonumber(previewCfg.cancelBtnWhenConvert.extraDown or 0) * scale or math.floor(8 * scale + 0.5)) + btnH + btnGap - (previewCfg and previewCfg.convertBtn and tonumber(previewCfg.convertBtn.offsetY or 0) * scale or 0)
			local absorbAllRect = {
				kind = "absorbAll",
				x = absorbAllX,
				y = absorbAllY,
				w = btnW,
				h = btnH
			}

			M._absorbAllRect = absorbAllRect

			local holding = battlefield._absorbHold ~= nil
			local absorbHovering = absorbAllX <= mx and mx <= absorbAllX + btnW and absorbAllY <= my and my <= absorbAllY + btnH

			state.absorbAllBtnScale = (state.absorbAllBtnScale or 1) + ((holding and 0.9 or absorbHovering and 1.08 or 1) - (state.absorbAllBtnScale or 1)) * math.min(1, dt * 15)

			if M._absorbAllShader == nil then
				local okShader, shaderObj = pcall(love.graphics.newShader, [[
            extern vec3 u_old1; extern vec3 u_new1;
            extern vec3 u_old2; extern vec3 u_new2;
            vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
                vec4 texColor = Texel(texture, texture_coords);
                vec3 rgb = texColor.rgb;
                if (distance(rgb, u_old1) < 0.05) { rgb = u_new1; }
                else if (distance(rgb, u_old2) < 0.05) { rgb = u_new2; }
                return vec4(rgb, texColor.a) * color;
            }
          ]])

				M._absorbAllShader = okShader and shaderObj or false
			end

			love.graphics.push()

			local absorbCx = absorbAllX + btnW / 2
			local absorbCy = absorbAllY + btnH / 2

			love.graphics.translate(absorbCx, absorbCy)
			love.graphics.scale(state.absorbAllBtnScale, state.absorbAllBtnScale)
			love.graphics.translate(-absorbCx, -absorbCy)

			local prevShader2 = love.graphics.getShader()
			local absorbShader = M._absorbAllShader or nil

			if absorbShader then
				absorbShader:send("u_old1", {
					0.5411764705882353,
					0.35294117647058826,
					0.41568627450980394
				})
				absorbShader:send("u_old2", {
					0.30980392156862746,
					0.20392156862745098,
					0.23921568627450981
				})
				absorbShader:send("u_new1", holding and {
					0.6392156862745098,
					0.5176470588235295,
					0.24705882352941178
				} or {
					0.43529411764705883,
					0.37254901960784315,
					0.5764705882352941
				})
				absorbShader:send("u_new2", holding and {
					0.3686274509803922,
					0.2784313725490196,
					0.12549019607843137
				} or {
					0.24705882352941178,
					0.20392156862745098,
					0.34901960784313724
				})
				love.graphics.setShader(absorbShader)
			end

			love.graphics.setColor(1, 1, 1, state.previewAlpha)
			love.graphics.draw(btnImage, absorbAllX, absorbAllY)

			if holding then
				local blendMode, blendAlpha = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add", "alphamultiply")
				love.graphics.setColor(1, 1, 1, (0.06 + 0.08 * (0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * math.pi * 2))) * state.previewAlpha)
				love.graphics.draw(btnImage, absorbAllX, absorbAllY)
				love.graphics.setBlendMode(blendMode or "alpha", blendAlpha or "alphamultiply")
			end

			love.graphics.setShader(prevShader2)

			local absorbFont = loadNameFontA() or opts.font

			if absorbFont then
				love.graphics.setFont(absorbFont)

				local absorbTextW = M._buttonTextW(btnImage, btnW)
				local textFit3 = require("src.ui.widgets").text_fit
				local cancelLabel2 = opts.imprintPanel and opts.imprintPanel.preview and opts.imprintPanel.preview.cancelLabel

				love.graphics.setColor(1, 0.95, 0.8, state.previewAlpha)
				textFit3.draw(textFit3.fit(string.format(language.getText("imprint_absorb_all_fmt", _G.currentGameLang or "ko"), absorbCount), absorbTextW, absorbFont, {}), math.floor(absorbAllX + btnW / 2 - absorbTextW / 2 + 0.5), math.floor(absorbAllY + (tonumber(cancelLabel2 and cancelLabel2.offsetY) or -12) * scale + 0.5), absorbTextW, absorbFont:getHeight(), {
					align = "center",
					key = "imprint_absorb_all"
				})
				love.graphics.setFont(love.graphics.getFont())
			end

			love.graphics.pop()

			if _G.Controller then
				local btnScale2 = state.absorbAllBtnScale

				_G.Controller.badge("absorb", btnImage, absorbCx - (absorbCx - absorbAllX) * btnScale2, absorbCy - (absorbCy - absorbAllY) * btnScale2, btnScale2, btnScale2, {
					ctx = "modal"
				})
			end

			love.graphics.setColor(1, 1, 1, 1)

			M._modalHit = M._modalHit or {
				active = true,
				buttons = {},
				arrows = {}
			}
			M._modalHit.active = true
			M._modalHit.buttons = M._modalHit.buttons or {}

			table.insert(M._modalHit.buttons, absorbAllRect)
		else
			state.absorbAllBtnScale = 1
		end

		if state.convertBtnTimer > 0 then
			state.convertBtnTimer = state.convertBtnTimer - dt

			if state.convertBtnTimer <= 0 then
				state.convertBtnPressed = false
				M._convertTriggered = true
			end
		end

		if state.cancelBtnTimer > 0 then
			state.cancelBtnTimer = state.cancelBtnTimer - dt

			if state.cancelBtnTimer <= 0 then
				state.cancelBtnPressed = false
				M._cancelTriggered = true
			end
		end
	end
end


-- Main panel draw: slides the imprint panel in/out with a spring, draws the
-- unit title, absorb-LV bar, imprint slots and random-option icons, and
-- records all hit rects for the frame.
function M.draw(opts, unit, extra)
	if not opts then
		return
	end

	local mx = extra and extra.mx or -9999
	local my = extra and extra.my or -9999
	local prevHoveredOptionIndex = M._hoveredRandomOption and M._hoveredRandomOption.anchor and M._hoveredRandomOption.anchor.index

	M._hoveredSlot = nil
	M._hoveredAbsorbIcon = nil
	M._hoveredFaction = nil
	M._absorbLockRect = nil
	M._absorbLockUnit = nil
	M._absorbLockDisplayUnit = nil
	M._previewConvertInfo = nil
	M._hoveredRandomOption = nil
	M._hoveredSkill = nil
	M._skillFrameRect = nil
	M._awakeningRuneRect = nil
	M._absorbLvRect = nil
	M._padFactionRect = nil
	M._padOptionRects = nil
	opts._awakeningPanelRect = nil
	opts._awakeningInfo = nil

	state.replaceHovering = state.replaceHoveringNext == true
	state.replaceHoveringNext = false

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0
	local dt = state.lastTime and now - state.lastTime or 0

	state.lastTime = now

	if dt < 0 then
		dt = 0
	end

	if dt > 0.1 then
		dt = 0.1
	end

	if state.holdTimer > 0 then
		state.holdTimer = state.holdTimer - dt
	end

	if state.blinkTimer > 0 then
		state.blinkTimer = state.blinkTimer - dt

		if state.blinkTimer <= 0 then
			state.blinkUnit = nil
			state.blinkSlot = nil
		end
	end

	if state.upgradeBtnTimer <= 0 then
		if not (extra and extra.modal and extra.modal.active) then
			M._upgradeTriggered = false
			M._upgradeSlot = nil
			state.upgradeBtnPressed = false
			state.upgradeBtnTimer = 0
		end
	else
		state.upgradeBtnTimer = state.upgradeBtnTimer - dt

		if state.upgradeBtnTimer <= 0 then
			state.upgradeBtnPressed = false
			M._upgradeTriggered = true
		end
	end

	if state.confirmBtnTimer > 0 then
		state.confirmBtnTimer = state.confirmBtnTimer - dt

		if state.confirmBtnTimer <= 0 then
			state.confirmBtnPressed = false
			M._confirmTriggered = true
		end
	elseif not (extra and extra.modal and extra.modal.active) then
		M._confirmTriggered = false
		M._confirmSlot = nil
		M._confirmAction = nil
		state.confirmBtnPressed = false
		state.confirmBtnTimer = 0

		for i = 1, 5 do
			state.actionBtnScales[i] = 0.8
		end
	end

	if state.changeBtnTimer <= 0 then
		if not (extra and extra.modal and extra.modal.active) then
			M._changeTriggered = false
			M._changeSlot = nil
			state.changeBtnPressed = false
			state.changeBtnTimer = 0
		end
	else
		state.changeBtnTimer = state.changeBtnTimer - dt

		if state.changeBtnTimer <= 0 then
			state.changeBtnPressed = false
			M._changeTriggered = true
		end
	end

	for i = 1, 5 do
		if state.impactScales[i] > 0 then
			state.impactScales[i] = state.impactScales[i] - dt * 3

			if state.impactScales[i] < 0 then
				state.impactScales[i] = 0
			end
		end

		if state.floatOffsets[i] ~= 0 then
			state.floatOffsets[i] = state.floatOffsets[i] * math.exp(-dt * 10)

			if math.abs(state.floatOffsets[i]) < 0.1 then
				state.floatOffsets[i] = 0
			end
		end
	end

	local active = unit ~= nil
	local modal = extra and extra.modal or nil
	local absorber = modal and modal.active and modal.absorber

	if extra and extra.progress ~= nil then
		active = clamp01(tonumber(extra.progress) or 0) > 0
	end

	if extra and extra.active ~= nil then
		active = extra.active == true
	end

	if state.holdTimer > 0 then
		active = true
	end

	if active and unit then
		state.lastUnit = unit
	end

	local panelUnit = unit or state.lastUnit
	local lockUnit = active and (extra and extra.absorbLockUnit or panelUnit) or nil

	if lockUnit and lockUnit.isShadowMinion then
		lockUnit = nil
	end

	local layout = screenLayout.compute(opts)

	if not layout then
		return
	end

	local slotPanel = layout.slotPanel

	if not slotPanel then
		return
	end

	local panelW = slotPanel.w
	local panelH = layout.left and layout.left.h or slotPanel.h
	local panelX = slotPanel.x
	local panelY = layout.left and layout.left.y or slotPanel.y
	local bgImage = getBgImage()

	if bgImage then
		panelW = bgImage:getWidth()
		panelH = bgImage:getHeight()
		panelX = 0
		panelY = 0
	end

	local hiddenX = -panelW - math.floor(8 * (opts.scale or 1) + 0.5)

	if state.x == nil then
		state.x = hiddenX
	end

	local targetX = active and panelX or hiddenX
	local velocity = state.v

	velocity = velocity + ((targetX - state.x) * 85 - 15 * velocity) * dt

	local maxVelocity = 2000

	if maxVelocity and maxVelocity > 0 then
		if velocity > maxVelocity then
			velocity = maxVelocity
		elseif velocity < -maxVelocity then
			velocity = -maxVelocity
		end
	end

	local newX = state.x + velocity * dt

	if math.abs(velocity) < 0.02 and math.abs(targetX - newX) < 0.5 then
		newX = targetX
		velocity = 0
	end

	state.x = newX
	state.v = velocity

	if not active and math.abs(newX - hiddenX) < 1 then
		M._panelRect = nil
		state.lastUnit = nil
		state.holdTimer = 0
		state.blinkTimer = 0
		state.blinkSlot = nil

		return
	end

	if not panelUnit then
		M._panelRect = nil

		return
	end

	local scale = opts.scale or 1
	local panelRectH = panelH
	local panelRectW = panelW
	local rectX = roundHalf(state.x)
	local rectY = roundHalf(panelY)

	if not M._bgVisibleBounds then
		M._panelRect = {
			x = rectX,
			y = rectY,
			w = panelRectW,
			h = panelRectH,
			drawnAt = now
		}
	else
		local bounds = M._bgVisibleBounds

		M._panelRect = {
			x = rectX + bounds.x,
			y = rectY + bounds.y,
			w = bounds.w,
			h = bounds.h,
			drawnAt = now
		}
	end

	M._modalHit = M._modalHit or {
		active = false
	}
	M._modalHit.active = false
	M._modalHit.buttons = {}
	M._modalHit.arrows = {}

	local alpha = 1
	local skillFrameCfg = opts.imprintPanel and opts.imprintPanel.skillFrame

	if opts.imprintPanel and opts.imprintPanel.skillFrame and skillFrameCfg.enabled ~= false then
		local frameImg = assets and assets.ui and assets.ui.classCardSkillFrame

		if require("src.ui.effects").grade_filter.isPrism(panelUnit) and assets and assets.ui and assets.ui.classCardSkillFramePrism then
			frameImg = assets.ui.classCardSkillFramePrism
		elseif panelUnit.grade == "legendary" and assets and assets.ui and assets.ui.classCardSkillFrameLegendary then
			frameImg = assets.ui.classCardSkillFrameLegendary
		elseif panelUnit.grade == "rare" and assets and assets.ui and assets.ui.classCardSkillFrameRare then
			frameImg = assets.ui.classCardSkillFrameRare
		elseif panelUnit.grade == "special" and assets and assets.ui and assets.ui.classCardSkillFrameSpecial then
			frameImg = assets.ui.classCardSkillFrameSpecial
		elseif panelUnit.grade == "advanced" and assets and assets.ui and assets.ui.classCardSkillFrameAdvanced then
			frameImg = assets.ui.classCardSkillFrameAdvanced
		end

		local shadowImg = assets and assets.ui and assets.ui.classCardSkillFrameShadow

		if frameImg then
			local skills = skillData.getSkillsForUnit(panelUnit)
			local firstSkill = skills and skills[1]
			local skillIconImg = nil

			if skills and firstSkill and firstSkill.icon and firstSkill.icon ~= "" then
				if not M._imprintSkillIconCache then
					M._imprintSkillIconCache = {}
				end

				if M._imprintSkillIconCache[firstSkill.icon] == nil then
					local okIcon, iconImg = pcall(love.graphics.newImage, firstSkill.icon)

					if not okIcon or not iconImg then
						M._imprintSkillIconCache[firstSkill.icon] = false
					else
						iconImg:setFilter("nearest", "nearest")

						M._imprintSkillIconCache[firstSkill.icon] = iconImg
					end
				end

				skillIconImg = M._imprintSkillIconCache[firstSkill.icon] or nil
			end

			local frameScale = skillFrameCfg.scale or 1
			local frameW, frameH = frameImg:getDimensions()
			local frameWScaled = frameW * frameScale
			local frameHScaled = frameH * frameScale
			local frameX = rectX + panelRectW - frameWScaled - math.floor((skillFrameCfg.rightInsetPx or -16) + 0.5) + math.floor((skillFrameCfg.offsetX or 0) + 0.5)
			local frameY = rectY + math.floor((skillFrameCfg.topOffsetPx or 80) + 0.5) + math.floor((skillFrameCfg.offsetY or 0) + 0.5)

			M._awakeningRuneRect = require("src.ui.flow").awakening.drawRunes(opts, panelUnit, M._panelRect, frameX, frameY, mx, my, dt, extra and extra.battlefield)

			if firstSkill then
				local iconInset = math.floor((skillFrameCfg.iconInsetPx or 4) + 0.5)

				M._skillFrameRect = {
					x = frameX,
					y = frameY,
					w = frameWScaled,
					h = frameHScaled,
					drawnAt = love.timer and love.timer.getTime and love.timer.getTime() or 0
				}

				local frameHovered = frameX <= mx and mx <= frameX + frameWScaled and frameY <= my and my <= frameY + frameHScaled

				if M._skillHoverProg == nil then
					M._skillHoverProg = 0
				end

				local hoverMotion = require("src.ui.widgets").panel_hover_motion

				M._skillHoverProg = hoverMotion.step(M._skillHoverProg, frameHovered and 1 or 0, dt, skillFrameCfg)

				local shiftedX = frameX - hoverMotion.shift(M._skillHoverProg, skillFrameCfg)

				if frameHovered then
					M._hoveredSkill = {
						skill = {
							id = firstSkill.id,
							name = firstSkill.name,
							desc = firstSkill.description,
							cooldown = firstSkill.cooldownLabel or require("src.game.awakening").liveCooldown(panelUnit, firstSkill)
						},
						anchor = {
							source = "imprintSkill",
							x = frameX,
							y = frameY,
							w = frameWScaled,
							h = frameHScaled
						}
					}
				end

				if skillIconImg then
					local iw, ih = skillIconImg:getDimensions()
					local iconScale = 1

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(skillIconImg, shiftedX + iconInset + math.floor((math.max(1, frameWScaled - iconInset * 2) - iw * iconScale) / 2 + 0.5) + math.floor((skillFrameCfg.iconOffsetX or 0) + 0.5), frameY + iconInset + math.floor((math.max(1, frameHScaled - iconInset * 2) - ih * iconScale) / 2 + 0.5) + math.floor((skillFrameCfg.iconOffsetY or 0) + 0.5), 0, iconScale, iconScale)
				end

				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(frameImg, shiftedX, frameY, 0, frameScale, frameScale)

				if shadowImg then
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(shadowImg, frameX, frameY, 0, frameScale, frameScale)
				end

				love.graphics.setColor(1, 1, 1, 1)
			end
		end
	end

	if not bgImage then
		love.graphics.setColor(0.1, 0.1, 0.1, 0.95 * alpha)
		love.graphics.rectangle("fill", rectX, rectY, panelRectW, panelRectH)
		love.graphics.setColor(0.5, 0.5, 0.5, 1 * alpha)
		love.graphics.rectangle("line", rectX, rectY, panelRectW, panelRectH)
	else
		love.graphics.setColor(1, 1, 1, alpha)
		love.graphics.draw(bgImage, rectX, rectY)
	end

	local nameFont = loadNameFont()

	if nameFont then
		nameFont:setFilter("nearest", "nearest")
		love.graphics.setFont(nameFont)
	end

	local titleScale = 1.5
	local textCfg = opts.imprintPanel and opts.imprintPanel.text or nil
	local nameCfg = textCfg and textCfg.name or nil
	local nameXOff = tonumber(nameCfg and nameCfg.x) or 10
	local titleX = rectX + roundHalf(nameXOff * scale)
	local titleY = rectY + roundHalf((tonumber(nameCfg and nameCfg.y) or 8) * scale)
	local sym = panelUnit.sym or panelUnit.role == "archer" and "A" or panelUnit.role == "spear" and "S" or "W"
	local classIcon = assets.iconsSmall and assets.iconsSmall[sym] or assets.icons and assets.icons[sym]
	local isPrism = require("src.ui.effects").grade_filter.isPrism(panelUnit)
	local isJoker = sym == "Joker" or sym == "J"

	if classIcon then
		classIcon:setFilter("nearest", "nearest")

		local foilShader = getAlphaShader()

		if foilShader then
			love.graphics.setShader(foilShader)
		end

		love.graphics.setColor(0, 0, 0, 0.5 * alpha)
		love.graphics.draw(classIcon, titleX + 1, titleY + 1, 0, titleScale, titleScale)

		if foilShader then
			love.graphics.setShader()
		end

		if isJoker then
			love.graphics.setShader()
			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.draw(classIcon, titleX, titleY, 0, titleScale, titleScale)
		elseif isPrism then
			local foilShader2 = getAlphaShader()

			if foilShader2 then
				love.graphics.setShader(foilShader2)
			end

			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.draw(classIcon, titleX, titleY, 0, titleScale, titleScale)

			if foilShader2 then
				love.graphics.setShader()
			end

			require("src.ui.effects").grade_filter.drawIconFoil(opts, classIcon, titleX, titleY, titleScale, alpha, getPrismOverlayShader(), love.timer.getTime())
		else
			local foilShader2 = getAlphaShader()

			if foilShader2 then
				love.graphics.setShader(foilShader2)
			end

			local color = gradeColor(panelUnit)

			love.graphics.setColor(color[1], color[2], color[3], (color[4] or 1) * alpha)
			love.graphics.draw(classIcon, titleX, titleY, 0, titleScale, titleScale)

			if foilShader2 then
				love.graphics.setShader()
			end
		end

		titleX = titleX + classIcon:getWidth() * titleScale + 2
	end

	if isPrism then
		local phase = love.timer.getTime() / ((opts and opts.tooltipCfg and opts.tooltipCfg.iconFoil or opts and opts.tooltip and opts.tooltip.iconFoil or opts and opts.battle and (opts.battle.jackpotFoil or opts.battle.jackpotRainbow) or {}).cycleSec or 4) * 2 * math.pi

		love.graphics.setColor(0.6 + 0.4 * math.sin(phase + 0), 0.45 + 0.3 * math.sin(phase + 2.1), 0.8 + 0.2 * math.sin(phase + 4.2), 1 * alpha)
	else
		local color = gradeColor(panelUnit)

		love.graphics.setColor(color[1], color[2], color[3], (color[4] or 1) * alpha)
	end

	local titleText = unitDisplayName(panelUnit)
	local textFit = require("src.ui.widgets").text_fit
	local titleFont = nameFont or love.graphics.getFont()
	local titleW = math.max(16, rectX + (M._bgVisibleBounds and M._bgVisibleBounds.x + M._bgVisibleBounds.w or bgImage and bgImage:getWidth() or panelRectW) - roundHalf(12 * scale) - titleX)
	local titleH = math.ceil(titleFont:getHeight() * titleScale)
	local fitted = textFit.fit(titleText, titleW, titleFont, {
		scale = titleScale,
		steps = {
			1
		}
	})

	textFit.draw(fitted, titleX, titleY, titleW, titleH, {
		key = "imprint_title:" .. titleText
	})

	if not fitted.scroll then
		require("src.ui.widgets").unit_name_sweep.draw(titleText, titleX, titleY + math.floor((titleH - math.ceil(fitted.font:getHeight() * fitted.scale)) * 0.5 + 0.5) + (fitted.small and 1 or 0), fitted.scale, fitted.scale, isPrism and "prism" or panelUnit.grade, alpha, fitted.font)
	end

	if opts.font then
		love.graphics.setFont(opts.font)
	end


	local lvFont = loadNameFont() or opts.font or love.graphics.getFont()
	local lvScale = 1.5
	local lvFontH = lvFont and lvFont:getHeight() or 12
	local lvText = "LV. " .. tostring(math.max(1, math.floor(tonumber(panelUnit and panelUnit.absorbLV or 1) or 1)))
	local gainLv = 0
	local showGain = true

	if absorber and modal and modal.preview then
		local convertBonus = math.max(0, math.floor(tonumber(modal.preview.convertBonus or 0) or 0))
		local totalGain = math.max(0, math.floor(tonumber(modal.preview.totalAbsorbLvGain or 0) or 0))

		gainLv = totalGain

		if modal.preview.convertAvailable then
			if state.convertHovering then
				gainLv = totalGain + convertBonus
			elseif state.replaceHovering then
				gainLv = totalGain
			else
				showGain = false
			end
		end
	end

	local gainText = ""

	if showGain and gainLv > 0 then
		gainText = " +" .. tostring(gainLv)
	end

	local absorbLvCfg = textCfg and textCfg.absorbLv or nil
	local lvX = rectX + roundHalf((tonumber(absorbLvCfg and absorbLvCfg.x) or nameXOff) * scale)
	local lvCfgY = tonumber(absorbLvCfg and absorbLvCfg.y)
	local lvY

	if lvCfgY == nil then
		lvY = titleY + lvFontH + roundHalf((tonumber(absorbLvCfg and absorbLvCfg.dyFromName) or 2) * scale)
	else
		lvY = rectY + roundHalf(lvCfgY * scale)
	end

	if lvFont then
		love.graphics.setFont(lvFont)
	end

	love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)

	local lvTextW = lvFont:getWidth(lvText)
	local lvTextH = lvFont:getHeight()
	local lvTextWPx = lvTextW * lvScale
	local lvTextHPx = lvTextH * lvScale

	lvFont:setFilter("nearest", "nearest")
	love.graphics.print(lvText, math.floor(lvX), math.floor(lvY), 0, lvScale, lvScale)

	local factionId = factionData.getForUnit(panelUnit)
	local factionLocked = nil

	if not factionId then
		factionLocked = factionData.getLockedForUnit(panelUnit) ~= nil or nil
	end

	local factionIconPath = factionId and factionData.getIconPath(factionId) or nil
	local afterLvX = lvX + lvTextWPx
	local factionIcon = factionIconPath and getIconImage(factionIconPath) or nil

	if factionIcon then
		local factionCfg = textCfg and textCfg.faction or nil
		local iconW, iconH = factionIcon:getDimensions()
		local factionScale = math.max(0.25, tonumber(factionCfg and factionCfg.scale) or 1)
		local dispW = iconW * factionScale
		local dispH = iconH * factionScale
		local centerX = math.floor(math.floor(lvX + lvTextWPx + (tonumber(factionCfg and factionCfg.gap) or 8) + (tonumber(factionCfg and factionCfg.dx) or 0)) + dispW * 0.5)
		local centerY = math.floor(math.floor(lvY + (lvTextHPx - dispH) * 0.5 + (tonumber(factionCfg and factionCfg.dy) or 0)) + dispH * 0.5)
		local originX = iconW * 0.5
		local originY = iconH * 0.5
		local hoverPad = tonumber(factionCfg and factionCfg.hoverPad) or 2
		local rectLeft = centerX - dispW * 0.5
		local rectTop = centerY - dispH * 0.5

		M._padFactionRect = {
			x = rectLeft - hoverPad,
			y = rectTop - hoverPad,
			w = dispW + hoverPad * 2,
			h = dispH + hoverPad * 2
		}

		local factionHovered = mx >= rectLeft - hoverPad and mx <= rectLeft + dispW + hoverPad and my >= rectTop - hoverPad and my <= rectTop + dispH + hoverPad

		if factionHovered then
			M._hoveredFaction = {
				factionId = factionId,
				locked = factionLocked,
				anchor = {
					source = "imprintFaction",
					x = rectLeft - hoverPad,
					y = rectTop - hoverPad,
					w = dispW + hoverPad * 2,
					h = dispH + hoverPad * 2
				}
			}
		end

		local outlineShader = getOutlineShader()

		if (not factionCfg or factionCfg.outline ~= false) and outlineShader then
			outlineShader:send("texelStep", {
				1 / iconW,
				1 / iconH
			})

			local randomOptionCfg = opts and opts.imprintPanel and opts.imprintPanel.randomOption
			local outlineColor = randomOptionCfg and randomOptionCfg.outlineColor or {
				0.55,
				0.48,
				0.43,
				1
			}

			outlineShader:send("outlineColor", {
				outlineColor[1],
				outlineColor[2],
				outlineColor[3],
				(outlineColor[4] or 1) * alpha
			})
			outlineShader:send("threshold", 0.05)
			outlineShader:send("radiusPx", 1.15)
			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.setShader(outlineShader)
			love.graphics.draw(factionIcon, centerX, centerY, 0, factionScale, factionScale, originX, originY)
			love.graphics.setShader()
		end

		love.graphics.setColor(1, 1, 1, 1 * alpha)

		if factionLocked then
			love.graphics.setShader(require("src.ui.widgets").faction_badge.greyShader())
		end

		love.graphics.draw(factionIcon, centerX, centerY, 0, factionScale, factionScale, originX, originY)

		if factionHovered then
			local blendMode, blendAlpha = love.graphics.getBlendMode()

			love.graphics.setBlendMode("add", "alphamultiply")
			love.graphics.setColor(1, 1, 1, (tonumber(factionCfg and factionCfg.hoverBrightAlpha) or 0.22) * alpha)
			love.graphics.draw(factionIcon, centerX, centerY, 0, factionScale, factionScale, originX, originY)
			love.graphics.setBlendMode(blendMode or "alpha", blendAlpha or "alphamultiply")
		end

		love.graphics.setShader()

		afterLvX = rectLeft + dispW
	end

	local infoCfg = textCfg and textCfg.infoIcon or nil
	local statIcon = getStatInfoIcon()
	local statIconW = statIcon and statIcon:getWidth() or 16
	local statIconH = statIcon and statIcon:getHeight() or 16
	local infoSize = math.max(1, math.floor(math.max(statIcon and statIcon:getWidth() or 16, statIcon and statIcon:getHeight() or 16) * math.max(0.25, tonumber(infoCfg and infoCfg.scale) or 1) + 0.5))
	local infoX = math.floor(lvX + lvFont:getWidth("LV. 0") * lvScale + 8 + (tonumber(infoCfg and infoCfg.dx) or 0))
	local infoY = math.floor(lvY + (lvTextHPx - infoSize) / 2 + (tonumber(infoCfg and infoCfg.dy) or 0))
	local lockCfg = textCfg and textCfg.absorbLockIcon or nil
	local lockIcons = getAbsorbLockIcons()
	local lockScale = math.max(0.25, tonumber(lockCfg and lockCfg.scale) or 1)
	local lockW = math.max(1, math.floor((lockIcons and lockIcons.unlocked:getWidth() or 14) * lockScale + 0.5))
	local lockH = math.max(1, math.floor((lockIcons and lockIcons.unlocked:getHeight() or 14) * lockScale + 0.5))
	local lockX = math.floor(infoX + infoSize + (tonumber(lockCfg and lockCfg.gap) or 4) + (tonumber(lockCfg and lockCfg.dx) or 0))
	local lockY = math.floor(infoY + (infoSize - lockH) * 0.5 + (tonumber(lockCfg and lockCfg.dy) or 0))
	local lvHoverPadX = 8
	local lvHoverPadY = 2
	local lvRectX = infoX - lvHoverPadX
	local lvRectY = infoY - lvHoverPadY
	local lvRectW = infoSize + lvHoverPadX + 0
	local lvRectH = infoSize + lvHoverPadY * 2
	local lvHovered = false

	if infoX - lvHoverPadX <= mx and mx <= lvRectX + lvRectW and lvRectY <= my and my <= lvRectY + lvRectH then
		lvHovered = true
	end

	if statIcon then
		love.graphics.setColor(1, 1, 1, 1 * alpha)
		love.graphics.draw(statIcon, infoX, infoY, 0, infoSize / math.max(1, statIconW), infoSize / math.max(1, statIconH))

		if lvHovered then
			local blendMode, blendAlpha = love.graphics.getBlendMode()

			love.graphics.setBlendMode("add", "alphamultiply")
			love.graphics.setColor(1, 1, 1, (tonumber(infoCfg and infoCfg.hoverBrightAlpha) or 0.22) * alpha)
			love.graphics.draw(statIcon, infoX, infoY, 0, infoSize / math.max(1, statIconW), infoSize / math.max(1, statIconH))
			love.graphics.setBlendMode(blendMode or "alpha", blendAlpha or "alphamultiply")
		end
	else
		love.graphics.setColor(0.2, 0.2, 0.2, 0.9 * alpha)
		love.graphics.rectangle("fill", infoX, infoY, infoSize, infoSize)
		love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
		love.graphics.rectangle("line", infoX + 0.5, infoY + 0.5, infoSize - 1, infoSize - 1)

		local barW = math.max(1, math.floor(infoSize / 8))
		local barX = infoX + math.floor((infoSize - barW) / 2)

		love.graphics.rectangle("fill", barX, infoY + 3, barW, barW)
		love.graphics.rectangle("fill", barX, infoY + 6, barW, math.max(2, infoSize - 9))
	end

	if lockUnit then
		local lockPad = 2
		local lockHovered = mx >= lockX - 2 and mx <= lockX + lockW + lockPad and my >= lockY - lockPad and my <= lockY + lockH + lockPad
		local lockIcon = lockIcons and (lockUnit.absorbLocked == true and lockIcons.locked or lockIcons.unlocked) or nil

		if not lockIcon then
			love.graphics.setColor(lockHovered and 0.75 or 0.45, 0.45, 0.8, 1 * alpha)
			love.graphics.rectangle("line", lockX + 0.5, lockY + 0.5, lockW - 1, lockH - 1)
		else
			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.draw(lockIcon, lockX, lockY, 0, lockW / math.max(1, lockIcon:getWidth()), lockH / math.max(1, lockIcon:getHeight()))

			if lockHovered then
				local blendMode, blendAlpha = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add", "alphamultiply")
				love.graphics.setColor(1, 1, 1, (tonumber(lockCfg and lockCfg.hoverBrightAlpha) or 0.25) * alpha)
				love.graphics.draw(lockIcon, lockX, lockY, 0, lockW / math.max(1, lockIcon:getWidth()), lockH / math.max(1, lockIcon:getHeight()))
				love.graphics.setBlendMode(blendMode or "alpha", blendAlpha or "alphamultiply")
			end
		end

		M._absorbLockRect = {
			x = lockX - lockPad,
			y = lockY - lockPad,
			w = lockW + lockPad * 2,
			h = lockH + lockPad * 2
		}
		M._absorbLockUnit = lockUnit
		M._absorbLockDisplayUnit = panelUnit
	end

	local panelCfg = opts.imprintPanel
	local promoCfg = panelCfg and panelCfg.promotionBar
	local barOffX = 0

	if opts.imprintPanel and opts.imprintPanel.promotionBar and promoCfg.offsetX then
		barOffX = roundHalf((promoCfg.offsetX or 0) * scale)
	end

	local barOffY = (tonumber(promoCfg and promoCfg.offsetY) or 6) * scale
	local barHPx = 3
	local barPadX = roundHalf(10 * scale)
	local barW = roundHalf(panelRectW - barPadX * 2)
	local barX = roundHalf(rectX + barPadX)

	if opts.imprintPanel then
		local slotWCfg = tonumber(panelCfg.slotW)

		if slotWCfg and slotWCfg > 0 then
			barX = roundHalf(roundHalf(rectX + barPadX) + (panelRectW - math.max(60, math.min(panelRectW, roundHalf(slotWCfg * scale)))) * 0.5)
		end

		if tonumber(panelCfg.slotX) then
			barX = roundHalf(rectX + tonumber(panelCfg.slotX) * scale)
		end
	end

	if promoCfg and promoCfg.width then
		barW = roundHalf(promoCfg.width * scale)
	end

	local absorbLV = math.max(0, math.floor(tonumber(panelUnit and panelUnit.absorbLV or 0) or 0))
	local thresholds = Const.evolution.rankThresholds[panelUnit.jackpot5th == true and "prism" or panelUnit.grade or "normal"]
	local rankIndex = panelUnit.rank or 1
	local nextThreshold = thresholds and thresholds[rankIndex + 1]
	local prevThreshold = 0

	if thresholds and thresholds[rankIndex] then
		prevThreshold = thresholds[rankIndex]
	end

	local previewGain = 0

	if absorber and modal and modal.preview then
		local totalGain = math.max(0, math.floor(tonumber(modal.preview.totalAbsorbLvGain or 0) or 0))
		local bonus = math.max(0, math.floor(tonumber(modal.preview.convertBonus or 0) or 0))

		if not modal.preview.convertAvailable then
			previewGain = totalGain
		elseif state.convertHovering then
			previewGain = totalGain + bonus
		elseif state.replaceHovering then
			previewGain = totalGain
		end
	end

	local fillColor = promoCfg and promoCfg.fillColor or {
		0.2,
		0.8,
		0.4,
		0.95
	}
	local previewColor = promoCfg and promoCfg.previewColor or fillColor
	local borderColor = promoCfg and promoCfg.borderColor or {
		0.6,
		0.6,
		0.6,
		0.8
	}
	local accentColor = promoCfg and promoCfg.accentColor or {
		1,
		1,
		1,
		0.15
	}

	local trackX = barX + barOffX
	local trackY = roundHalf(lvY + lvTextHPx + barOffY)
	local trackW = barW
	local trackH = math.floor(barHPx * scale + 0.5)

	progressBar.drawTrack({
		x = trackX,
		y = trackY,
		w = barW,
		h = trackH,
		bgColor = promoCfg and promoCfg.bgColor or {
			0.05,
			0.05,
			0.05,
			0.85
		},
		alphaMul = alpha
	})

	if not nextThreshold then
		love.graphics.setColor(0.35, 0.35, 0.35, 0.7 * alpha)
		love.graphics.rectangle("fill", trackX, trackY, trackW, trackH)

		local maxText = "MAX"
		local maxFont = loadNameFont()

		if maxFont then
			love.graphics.setFont(maxFont)

			local textScale = promoCfg and promoCfg.textScale or 1.3
			local maxColor = {
				0.9,
				0.7,
				0.2,
				1
			}

			love.graphics.setColor(maxColor[1], maxColor[2], maxColor[3], (maxColor[4] or 1) * alpha)
			love.graphics.print(maxText, math.floor(trackX + (promoCfg and promoCfg.textOffsetX or 0) * scale), math.floor(trackY + (trackH - maxFont:getHeight() * textScale) / 2 + (promoCfg and promoCfg.textOffsetY or 0) * scale - 4 * scale), 0, textScale, textScale)
			love.graphics.setFont(love.graphics.getFont())
		end
	else
		local range = nextThreshold - prevThreshold
		local current = absorbLV - prevThreshold

		if prevThreshold == 0 then
			range = math.max(1, nextThreshold - 1)
			current = math.max(0, absorbLV - 1)
		end

		local progress = 0

		if range > 0 then
			progress = math.max(0, math.min(1, current / range))
		end

		progressBar.drawFill({
			x = trackX,
			y = trackY,
			w = trackW,
			h = trackH,
			progress = progress,
			fillColor = fillColor,
			previewColor = previewColor,
			bloom = promoCfg and promoCfg.bloom or nil,
			alphaMul = alpha,
			scale = scale
		})

		if previewGain > 0 then
			local alphaMin = promoCfg and promoCfg.previewAlphaMin

			if alphaMin == nil then
				alphaMin = 0
			end

			local alphaMax = promoCfg and promoCfg.previewAlphaMax

			if alphaMax == nil then
				alphaMax = 0.95
			end

			local pulseHz = promoCfg and promoCfg.previewPulseHz

			if pulseHz == nil then
				pulseHz = 1.6
			end

			local whiteMixMax = promoCfg and promoCfg.previewWhiteMixMax

			if whiteMixMax == nil then
				whiteMixMax = 1
			end

			local pulsePhase = 0.5 + 0.5 * math.sin(love.timer.getTime() * math.pi * 2 * pulseHz)
			local pulse = alphaMin + (alphaMax - alphaMin) * pulsePhase
			local fillX1 = math.floor(trackX + math.max(0, current) / range * trackW)
			local fillX2 = math.floor(trackX + math.min(1, math.max(0, current + previewGain) / range) * trackW)

			if fillX2 - fillX1 > 0 then
				local whiteMix = math.max(0, math.min(1, whiteMixMax * pulsePhase))

				love.graphics.setColor(previewColor[1] + (1 - previewColor[1]) * whiteMix, previewColor[2] + (1 - previewColor[2]) * whiteMix, previewColor[3] + (1 - previewColor[3]) * whiteMix, previewColor[4] * pulse * alpha)
				love.graphics.rectangle("fill", fillX1, trackY, fillX2 - fillX1, trackH)
				love.graphics.setColor(1, 1, 1, 0.35 * pulse * alpha)
				love.graphics.rectangle("line", fillX1 + 0.5, trackY + 0.5, (fillX2 - fillX1) - 1, trackH - 1)
			end
		end

		if range < 30 then
			progressBar.drawGrid({
				x = trackX,
				y = trackY,
				w = trackW,
				h = trackH,
				steps = range,
				gridColor = promoCfg and promoCfg.gridColor or {
					0,
					0,
					0,
					0.15
				},
				alphaMul = alpha
			})
		end

		local lvLabel = tostring(absorbLV) .. " / " .. tostring(nextThreshold)
		local labelFont = loadNameFont()

		if labelFont then
			local prevFont = love.graphics.getFont()

			love.graphics.setFont(labelFont)

			local textScale = promoCfg and promoCfg.textScale or 1.3
			local textColor = promoCfg and promoCfg.textColor or {
				1,
				1,
				1,
				1
			}

			love.graphics.setColor(textColor[1], textColor[2], textColor[3], textColor[4] * alpha)
			love.graphics.print(lvLabel, math.floor(trackX + (promoCfg and promoCfg.textOffsetX or 0) * scale), math.floor(trackY + (trackH - labelFont:getHeight() * textScale) / 2 + (promoCfg and promoCfg.textOffsetY or 0) * scale - 4 * scale), 0, textScale, textScale)
			love.graphics.setFont(prevFont)
		end
	end

	if panelUnit and not panelUnit.isShadowMinion then
		local maxRank = require("src.game.awakening").maxRank(panelUnit)
		local rank = tonumber(panelUnit.rank or panelUnit.star or 1) or 1

		if rank < 1 then
			rank = 1
		elseif maxRank < rank then
			rank = maxRank
		end

		local starScale = math.max(1, math.floor(1 * scale + 0.5))
		local starSize = 7 * starScale
		local starGap = 2 * starScale
		local starX = math.floor(trackX + trackW - (maxRank * 7 * starScale + (maxRank - 1) * 2 * starScale) + (promoCfg and promoCfg.starOffsetX or 0) * scale)
		local starY = math.floor(trackY + trackH + 3 * scale + (promoCfg and promoCfg.starOffsetY or 0) * scale)
		local stage = require("src.game.awakening").stage(panelUnit)

		for i = 1, maxRank do
			require("src.ui.widgets").awakening_star.draw(starX + (i - 1) * (starSize + starGap), starY, starScale, i <= rank, i <= stage, alpha)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	love.graphics.setColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] * 0.5 * alpha)
	love.graphics.setLineWidth(1)
	love.graphics.rectangle("line", trackX + 0.5, trackY + 0.5, trackW - 1, trackH - 1)

	if gainText ~= "" then
		love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
		love.graphics.print(gainText, math.floor(afterLvX), math.floor(lvY), 0, lvScale, lvScale)
	end

	M._absorbLvRect = {
		x = lvRectX,
		y = lvRectY,
		w = lvRectW,
		h = lvRectH
	}
	M._absorbLvAnchor = {
		x = infoX,
		y = infoY,
		w = infoSize,
		h = infoSize
	}

	if lvHovered then
		M._hoveredAbsorbIcon = {
			stats = M.getAbsorbLvStats(panelUnit),
			anchor = M._absorbLvAnchor
		}
	end

	if opts.font then
		love.graphics.setFont(opts.font)
	end

	if absorber and modal and modal.preview then
		local preview = modal.preview
		local resultTextX = titleX
		local resultTextY = titleY + fontHeight(font, 12) * 2 + roundHalf(6 * scale)
		local resultText = "흡수 결과: 흡수 LV +" .. tostring(math.max(0, math.floor(tonumber(preview.totalAbsorbLvGain or 0) or 0)))

		if preview.convertAvailable and preview.convertBonus then
			resultText = resultText .. " (전환 +" .. tostring(math.max(0, math.floor(tonumber(preview.convertBonus) or 0))) .. ")"
		end

		local incoming = preview.incomingImprint
		local action = preview.action or {
			kind = "none"
		}
		local changeText = "각인: 변화 없음"

		if incoming then
			local rarityLabel = Const and Const.unitGrades and Const.unitGrades.labels and Const.unitGrades.labels[incoming.rarity] or incoming.rarity or ""
			local raritySuffix = ""

			if rarityLabel ~= "" then
				raritySuffix = "(" .. tostring(rarityLabel) .. ")"
			end

			local incomingName = tostring(incoming.name or incoming.id or "각인") .. " " .. romanNumeral(incoming.level or 1)

			if action.kind == "insert" then
				changeText = "각인 획득: " .. incomingName .. raritySuffix
			elseif action.kind == "replace" then
				changeText = "각인 교체: " .. incomingName .. raritySuffix .. " (슬롯 선택)"
			elseif action.kind == "upgradeLevel" then
				local fromLevel = tonumber(action.curLevel) or 1
				local toLevel = tonumber(action.toLevel) or fromLevel + 1

				if toLevel < 1 then
					toLevel = 1
				end

				changeText = "각인 업그레이드: " .. incomingName .. (" (Lv." .. tostring(fromLevel) .. "→Lv." .. tostring(toLevel) .. ")")
			else
				changeText = action.kind == "max" and "각인 최대: " .. incomingName .. raritySuffix or "각인 유지: " .. incomingName .. raritySuffix
			end
		end

		if (not preview.needsChoice or preview.needsChoice and preview.convertAvailable) and preview.convertAvailable then
			M._previewConvertInfo = {
				label = language.getText("imprint_convert_prefix", _G.currentGameLang or "ko") .. tostring(math.max(0, math.floor(tonumber(preview.totalAbsorbLvGain or 0) or 0)) + math.max(0, math.floor(tonumber(preview.convertBonus or 0) or 0)))
			}
		end
	end


	local unitGrade = panelUnit.grade or "normal"

	if panelUnit.jackpot5th == true then
		unitGrade = "prism"
	end

	local maxSlots = math.max(1, math.min(5, math.floor(tonumber(panelUnit.maxImprintSlots or Const and Const.imprint and Const.imprint.slots and Const.imprint.slots[unitGrade] or 1) or 1)))
	local unitImprints = panelUnit.imprints or {}
	local displayImprints = {}

	for i = 1, maxSlots do
		displayImprints[i] = unitImprints[i]

		if displayImprints[i] then
			fillImprintDef(displayImprints[i])
		end
	end

	local predictionSlot = nil

	local prediction = extra and extra.predictionSource and M.getImprintFromUnit(extra.predictionSource) or nil

	if prediction then
		local alreadyHas = false

		for i = 1, maxSlots do
			if displayImprints[i] and displayImprints[i].id == prediction.id then
				alreadyHas = true

				break
			end
		end

		local targetSlot = extra.predictionSlot

		if type(targetSlot) ~= "number" then
			targetSlot = tonumber(targetSlot)
		end

		if not alreadyHas then
			local chosenSlot = nil

			if not targetSlot or targetSlot < 1 or targetSlot > maxSlots then
				for i = 1, maxSlots do
					if displayImprints[i] == nil then
						chosenSlot = i

						break
					end
				end
			else
				chosenSlot = targetSlot
			end

			if chosenSlot then
				local copy = shallowCopy(prediction)

				copy._isPrediction = true
				displayImprints[chosenSlot] = copy
				predictionSlot = chosenSlot
			end
		end
	end

	local slotPadX = roundHalf(10 * scale)
	local slotTopPad = roundHalf(52 * scale)
	local slotGapBase = roundHalf(3 * scale)
	local slotsX = roundHalf(rectX + slotPadX)
	local slotsY = roundHalf(rectY + slotTopPad)
	local slotAreaW = roundHalf(panelRectW - slotPadX * 2)
	local slotAreaH = roundHalf(panelRectH - slotTopPad - roundHalf(8 * scale))

	if slotAreaW <= 1 or slotAreaH <= 1 then
		return
	end

	local slotX = slotsX
	local slotW = slotAreaW
	local slotY = slotsY
	local slotH = slotAreaH

	if opts.imprintPanel then
		local cfgSlotW = tonumber(opts.imprintPanel.slotW)

		if cfgSlotW and cfgSlotW > 0 then
			slotX = roundHalf(slotsX + (slotAreaW - math.max(60, math.min(slotAreaW, roundHalf(cfgSlotW * scale)))) * 0.5)
		end

		if tonumber(opts.imprintPanel.slotX) then
			slotX = roundHalf(rectX + tonumber(opts.imprintPanel.slotX) * scale)
		end

		if tonumber(opts.imprintPanel.slotY) then
			slotY = roundHalf(rectY + tonumber(opts.imprintPanel.slotY) * scale)
		end

		local cfgSlotH = tonumber(opts.imprintPanel.slotH)

		if cfgSlotH and cfgSlotH > 0 then
			slotH = roundHalf(cfgSlotH * scale)
		end
	end

	local slotCount = math.max(1, math.min(5, maxSlots or 1))

	if M._slotBgImage == nil then
		local okBg, bgImg = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/Imprintslot.png")

		if okBg and bgImg then
			bgImg:setFilter("nearest", "nearest")

			M._slotBgImage = bgImg

			local okData, data = pcall(love.image.newImageData, "src/sprites/background/mainbackground/Imprintslot.png")

			if okData and data then
				local dataW, dataH = data:getDimensions()
				local minX = dataW
				local maxX = 0

				for yy = 0, dataH - 1 do
					for xx = 0, dataW - 1 do
						local _, _, _, a = data:getPixel(xx, yy)

						if a > 0 then
							if xx < minX then
								minX = xx
							end

							if maxX < xx then
								maxX = xx
							end
						end
					end
				end

				if minX > maxX then
					M._slotTrimmedW = dataW
					M._slotTrimmedOffsetX = 0
				else
					M._slotTrimmedW = maxX - minX + 1
					M._slotTrimmedOffsetX = minX
				end
			end
		else
			M._slotBgImage = false
		end
	end

	if M._gainBgImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/Imprintgainbackground.png")

		if not okImg or not img then
			M._gainBgImage = false
		else
			img:setFilter("nearest", "nearest")

			M._gainBgImage = img
		end
	end

	if M._cancelBtnImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/background/button/cancelbutton.png")

		if not okImg or not img then
			M._cancelBtnImage = false
		else
			img:setFilter("nearest", "nearest")

			M._cancelBtnImage = img
		end
	end

	if M._upgradeBtnImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/background/button/imprintupgrade.png")

		if okImg and img then
			img:setFilter("nearest", "nearest")

			M._upgradeBtnImage = img
		else
			M._upgradeBtnImage = false
		end
	end

	if M._confirmBtnImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/background/button/imprintconfirm.png")

		if not okImg or not img then
			M._confirmBtnImage = false
		else
			img:setFilter("nearest", "nearest")

			M._confirmBtnImage = img
		end
	end

	if M._changeBtnImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/background/button/imprintchange.png")

		if not okImg or not img then
			M._changeBtnImage = false
		else
			img:setFilter("nearest", "nearest")

			M._changeBtnImage = img
		end
	end

	if M._lockedIconImage == nil then
		local okImg, img = pcall(love.graphics.newImage, "src/sprites/icons/imprinticons/00locked.png")

		if okImg and img then
			img:setFilter("nearest", "nearest")

			M._lockedIconImage = img
		else
			M._lockedIconImage = false
		end
	end

	local slotBg = M._slotBgImage
	local trimmedW = M._slotTrimmedW or slotBg and slotBg:getWidth() or slotW
	local trimmedOffX = M._slotTrimmedOffsetX or 0
	local rowH = 40

	if slotBg then
		rowH = slotBg:getHeight()
	end

	if not slotBg then
		rowH = math.floor(rowH * scale + 0.5)
	end

	local slotGap = 3

	if opts.imprintPanel and opts.imprintPanel.slotGap then
		slotGap = tonumber(opts.imprintPanel.slotGap) or 3
	end

	local rowY = slotY

	M._hit = {
		active = false
	}
	M._padSlotRects = {}

	local previewAction = absorber and modal and modal.preview or nil
	local previewActionKind = previewAction and previewAction.action and previewAction.action.kind or nil

	if not absorber or previewActionKind ~= "upgradeLevel" then
		state.upgradeBtnScale = state.upgradeBtnScale + (0.8 - state.upgradeBtnScale) * math.min(1, dt * 15)
	end

	if absorber then
		M._modalHit.active = true
		M._modalHit.buttons = M._modalHit.buttons or {}
		M._modalHit.arrows = M._modalHit.arrows or {}
	end

	local slotBgOffX = 0
	local slotBgOffY = 0

	if opts.imprintPanel and opts.imprintPanel.slotBg then
		slotBgOffX = tonumber(opts.imprintPanel.slotBg.offsetX or 0)
		slotBgOffY = tonumber(opts.imprintPanel.slotBg.offsetY or 0)
	end

	local upgradeBtnOffX = -9
	local upgradeBtnOffY = 14

	if opts.imprintPanel and opts.imprintPanel.upgradeBtn then
		upgradeBtnOffX = tonumber(opts.imprintPanel.upgradeBtn.offsetX or 0)
		upgradeBtnOffY = tonumber(opts.imprintPanel.upgradeBtn.offsetY or 0)
	end

	for i = 1, 5 do
		local curRowY = rowY

		rowY = rowY + rowH + slotGap

		local imprint = i <= maxSlots and displayImprints[i] or nil
		local isEmpty = imprint == nil
		local slotBgW = slotBg and slotBg:getWidth() or slotW
		local slotHoverX = slotX + slotBgOffX
		local slotHoverY = curRowY + slotBgOffY
		local slotHovered = false

		if not (maxSlots < i) and not isEmpty then
			if slotX + slotBgOffX <= mx and mx <= slotHoverX + slotBgW and slotHoverY <= my and my <= slotHoverY + rowH then
				slotHovered = true
			end

			M._padSlotRects[#M._padSlotRects + 1] = {
				x = slotHoverX,
				y = slotHoverY,
				w = slotBgW,
				h = rowH
			}
		end

		state.slotScales[i] = state.slotScales[i] or 1
		state.slotScales[i] = state.slotScales[i] + ((slotHovered and 1.15 or 1) - state.slotScales[i]) * math.min(1, dt * 12)

		local thisSlotScale = state.slotScales[i] + (panelUnit == state.blinkUnit and (state.impactScales[i] or 0) or 0) * 0.1
		local floatY = panelUnit == state.blinkUnit and (state.floatOffsets[i] or 0) or 0
		local impactGlow = (state.blinkSlot == i and panelUnit == state.blinkUnit) and (state.impactScales[i] or 0) or 0

		local function setHoveredSlot(idx, imp, previewUpgrade)
			local hoverScale = 1.15
			local bgW = slotBg and slotBg:getWidth() or slotW
			local centerX = slotX + trimmedOffX + bgW / 2
			local centerY = curRowY + slotBgOffY + rowH / 2 + floatY
			local anchorX = slotX + trimmedOffX + slotBgOffX
			local anchorY = curRowY + slotBgOffY + floatY

			M._hoveredSlot = {
				index = idx,
				imprint = imp,
				x = previewUpgrade and anchorX or centerX + (anchorX - centerX) * hoverScale,
				y = centerY + (anchorY - centerY) * hoverScale,
				w = previewUpgrade and trimmedW or trimmedW * hoverScale,
				h = rowH * hoverScale,
				scale = thisSlotScale,
				tooltipScale = hoverScale,
				previewUpgrade = previewUpgrade or false
			}
		end

		if slotHovered then
			setHoveredSlot(i, imprint, false)
		end

		love.graphics.push()
		love.graphics.translate(0, floatY)

		local actionBtnImg = nil
		local actionBtnKind = nil

		if absorber and i <= maxSlots then
			if previewActionKind == "upgradeLevel" then
				if i == (previewAction.action and previewAction.action.slot) then
					actionBtnImg = M._upgradeBtnImage
					actionBtnKind = "upgrade"
				end
			elseif previewActionKind == "insert" and imprint == nil then
				actionBtnImg = M._confirmBtnImage
				actionBtnKind = "insert"
			elseif previewAction and previewAction.needsChoice and imprint then
				actionBtnImg = M._changeBtnImage
				actionBtnKind = "replace"
			end
		end

		if actionBtnImg and actionBtnKind then
			local btnW, btnH = actionBtnImg:getDimensions()
			local btnX = slotX + slotBgOffX + slotBgW + math.floor(4 * scale + 0.5) + math.floor(upgradeBtnOffX * scale + 0.5)
			local btnY = curRowY + math.floor((rowH - btnH) / 2 + 0.5) + math.floor(upgradeBtnOffY * scale + 0.5)
			local btnHovered = false

			if btnX <= mx and mx <= btnX + btnW and btnY <= my and my <= btnY + btnH then
				btnHovered = true
			end

			local btnTarget = 0.8
			local btnPressedNow = false

			if actionBtnKind == "upgrade" and state.upgradeBtnPressed and M._upgradeSlot == i or actionBtnKind == "replace" and state.changeBtnPressed and M._changeSlot == i or state.confirmBtnPressed and M._confirmSlot == i then
				btnTarget = 0.7
				btnPressedNow = true
			elseif btnHovered then
				btnTarget = 0.95

				if actionBtnKind == "upgrade" and imprint then
					setHoveredSlot(i, imprint, true)
				elseif actionBtnKind == "replace" and imprint then
					state.replaceHoveringNext = true

					setHoveredSlot(i, imprint, false)
				end
			end

			state.actionBtnScales[i] = state.actionBtnScales[i] or 0.8
			state.actionBtnScales[i] = state.actionBtnScales[i] + (btnTarget - state.actionBtnScales[i]) * math.min(1, dt * 15)

			local btnScale = state.actionBtnScales[i]

			love.graphics.push()
			love.graphics.translate(btnX + btnW / 2, btnY + btnH / 2)
			love.graphics.scale(btnScale, btnScale)
			love.graphics.translate(-(btnX + btnW / 2), -(btnY + btnH / 2))
			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.draw(actionBtnImg, btnX, btnY)
			love.graphics.pop()

			if _G.Controller then
				_G.Controller.badge("confirm", actionBtnImg, btnX + btnW / 2 - btnW / 2 * btnScale, btnY + btnH / 2 - btnH / 2 * btnScale, btnScale, btnScale, {
					ctx = "modal",
					alpha = btnHovered and 1 or 0.5
				})
			end

			local scaledW = btnW * btnScale
			local scaledH = btnH * btnScale

			table.insert(M._modalHit.buttons, {
				x = btnX + (btnW - scaledW) / 2,
				y = btnY + (btnH - scaledH) / 2,
				w = scaledW,
				h = scaledH,
				kind = actionBtnKind,
				slot = i
			})
		end

		love.graphics.push()

		local centerScaleX = slotX + slotBgOffX + slotBgW / 2
		local centerScaleY = curRowY + slotBgOffY + rowH / 2

		love.graphics.translate(centerScaleX, centerScaleY)
		love.graphics.scale(thisSlotScale, thisSlotScale)
		love.graphics.translate(-centerScaleX, -centerScaleY)

		if i <= maxSlots then
			local iconImg = nil

			if imprint and imprint.icon and not imprint._isPrediction then
				iconImg = getIconImage(imprint.icon)
			end

			if iconImg then
				local _, iconH = iconImg:getDimensions()
				local iconOffX = 4
				local iconOffY = 0

				if opts.imprintPanel and opts.imprintPanel.iconOffset then
					iconOffX = tonumber(opts.imprintPanel.iconOffset.x) or 4
					iconOffY = tonumber(opts.imprintPanel.iconOffset.y) or 0
				end

				love.graphics.setColor(1, 1, 1, 1 * alpha)
				love.graphics.draw(iconImg, slotX + math.floor(iconOffX * scale + 0.5), curRowY + math.floor((rowH - iconH) / 2) + math.floor(iconOffY * scale + 0.5))
			end
		elseif M._lockedIconImage then
			local lockedImg = M._lockedIconImage
			local _, iconH = lockedImg:getDimensions()
			local iconOffX = 4
			local iconOffY = 0

			if opts.imprintPanel and opts.imprintPanel.iconOffset then
				iconOffX = tonumber(opts.imprintPanel.iconOffset.x) or 4
				iconOffY = tonumber(opts.imprintPanel.iconOffset.y) or 0
			end

			love.graphics.setColor(0.5, 0.5, 0.5, 1 * alpha)
			love.graphics.draw(lockedImg, slotX + math.floor(iconOffX * scale + 0.5), curRowY + math.floor((rowH - iconH) / 2) + math.floor(iconOffY * scale + 0.5))
		end

		if not slotBg then
			local rarity = imprint and tostring(imprint.rarity or ""):lower()
			local isSpecial = rarity == "special"
			local isAdvanced = rarity == "advanced"
			local isRare = rarity == "rare" or rarity == "r"
			local isLegendary = rarity == "legendary" or rarity == "legend" or rarity == "l"
			local isPrismSlot = rarity == "prism" or rarity == "p"

			if i > maxSlots then
				love.graphics.setColor(0.1, 0.1, 0.1, 0.5 * alpha)
			elseif isPrismSlot then
				love.graphics.setColor(0.35294117647058826, 0.1568627450980392, 0.47058823529411764, 1 * alpha)
			elseif isSpecial then
				love.graphics.setColor(0.44313725490196076, 0.20392156862745098, 0.3843137254901961, 1 * alpha)
			elseif isLegendary then
				love.graphics.setColor(0.43137254901960786, 0.3333333333333333, 0.19607843137254902, 1 * alpha)
			elseif isRare then
				love.graphics.setColor(0.20784313725490197, 0.29411764705882354, 0.4196078431372549, 1 * alpha)
			elseif isAdvanced then
				love.graphics.setColor(0.1568627450980392, 0.30196078431372547, 0.18823529411764706, 1 * alpha)
			else
				love.graphics.setColor(0.2, 0.2, 0.2, 1 * alpha)
			end

			love.graphics.rectangle("fill", slotX, curRowY, slotW, rowH)

			if impactGlow > 0 then
				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 0.9, 0.5, impactGlow * 0.6 * alpha)
				love.graphics.rectangle("fill", slotX - 2, curRowY - 2, slotW + 4, rowH + 4)
				love.graphics.setBlendMode("alpha")
			end

			if state.blinkSlot == i and panelUnit == state.blinkUnit and math.abs(state.x - hiddenX) > 2 then
				local blinkFreq = 8
				local blinkAmp = 0.3

				if state.blinkTimer > 0 then
					blinkFreq = 15
					blinkAmp = 0.5
				end

				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 0.9, 0.6, (0.5 + 0.5 * math.sin(now * blinkFreq)) * blinkAmp * alpha)
				love.graphics.rectangle("fill", slotX, curRowY, slotW, rowH)
				love.graphics.setBlendMode("alpha")
			end

			if isSpecial then
				love.graphics.setColor(0.6509803921568628, 0.37254901960784315, 0.6039215686274509, 1 * alpha)
			elseif isAdvanced then
				love.graphics.setColor(0.2901960784313726, 0.5568627450980392, 0.34901960784313724, 1 * alpha)
			else
				love.graphics.setColor(0.3, 0.3, 0.3, 1 * alpha)
			end

			love.graphics.setLineWidth(1)
			love.graphics.rectangle("line", slotX + 0.5, curRowY + 0.5, slotW - 1, rowH - 1)
			love.graphics.setLineWidth(love.graphics.getLineWidth())
		else
			local rarity = imprint and tostring(imprint.rarity or ""):lower()
			local slotShader = rarity == "special" and getSpecialShader() or rarity == "advanced" and getAdvancedShader() or (rarity == "rare" or rarity == "r") and getRareShader() or (rarity == "legendary" or rarity == "legend" or rarity == "l") and getLegendaryShader() or (rarity == "prism" or rarity == "p") and getPrismShader()

			if i > maxSlots then
				love.graphics.setColor(0.5, 0.5, 0.5, 1 * alpha)
			else
				love.graphics.setColor(1, 1, 1, 1 * alpha)
			end

			if slotShader then
				if (rarity == "prism" or rarity == "p") and slotShader:hasUniform("u_time") then
					local sendShader = slotShader

					local function sendIf(name, value)
						if sendShader:hasUniform(name) then
							sendShader:send(name, value)
						end
					end

					sendIf("u_time", love.timer.getTime() % 10000)
					sendIf("u_uiBase", {
						0.24313725490196078,
						0.20784313725490197,
						0.27450980392156865
					})
					sendIf("u_dir", {
						1,
						0.4
					})
					sendIf("u_cycle", 4)
					sendIf("u_scale", 2)
					sendIf("u_grainScale", 3)
					sendIf("u_grainAmp", 0.2)
					sendIf("u_filmFreq", 2)
					sendIf("u_filmAmp", 0.25)
					sendIf("u_specular", 0.5)
					sendIf("u_fresnelPow", 2.5)
					sendIf("u_colorGain", 1.8)
					sendIf("u_saturation", 1.5)
					sendIf("u_mixBP", 0.32)
				end

				love.graphics.setShader(slotShader)
			end

			love.graphics.draw(slotBg, slotX + slotBgOffX, curRowY + slotBgOffY, 0, 1, 1)

			if slotShader then
				love.graphics.setShader()
			end

			if M._hoveredSlot and M._hoveredSlot.index == i and M._hoveredSlot.previewUpgrade then
				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 1, 1, (0.5 + 0.5 * math.sin(love.timer.getTime() * 15)) * 0.4 * alpha)

				if slotShader then
					love.graphics.setShader(slotShader)
				end

				love.graphics.draw(slotBg, slotX + slotBgOffX, curRowY + slotBgOffY, 0, 1, 1)

				if slotShader then
					love.graphics.setShader()
				end

				love.graphics.setBlendMode("alpha")
			end

			if impactGlow > 0 then
				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 0.9, 0.5, impactGlow * 0.4 * alpha)

				for j = 1, 3 do
					local sparkleScale = 1 + j * 0.02 * impactGlow

					if slotShader then
						love.graphics.setShader(slotShader)
					end

					love.graphics.draw(slotBg, slotX + slotBgOffX + slotBgW / 2, curRowY + slotBgOffY + rowH / 2, 0, sparkleScale, sparkleScale, slotBgW / 2, rowH / 2)

					if slotShader then
						love.graphics.setShader()
					end
				end

				love.graphics.setColor(1, 1, 1, impactGlow * 0.8 * alpha)

				if slotShader then
					love.graphics.setShader(slotShader)
				end

				love.graphics.draw(slotBg, slotX + slotBgOffX, curRowY + slotBgOffY, 0, 1, 1)

				if slotShader then
					love.graphics.setShader()
				end

				love.graphics.setBlendMode("alpha")
			end

			if state.blinkSlot == i and panelUnit == state.blinkUnit and math.abs(state.x - hiddenX) > 2 then
				local blinkFreq = 8
				local blinkAmp = 0.3

				if state.blinkTimer > 0 then
					blinkFreq = 15
					blinkAmp = 0.5
				end

				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 0.9, 0.6, (0.5 + 0.5 * math.sin(now * blinkFreq)) * blinkAmp * alpha)

				if slotShader then
					love.graphics.setShader(slotShader)
				end

				love.graphics.draw(slotBg, slotX + slotBgOffX, curRowY + slotBgOffY, 0, 1, 1)

				if slotShader then
					love.graphics.setShader()
				end

				love.graphics.setBlendMode("alpha")
			end
		end


		if i > maxSlots then
			local prevFont = love.graphics.getFont()
			local lockedFont = loadNameFont()

			if lockedFont then
				love.graphics.setFont(lockedFont)
			end

			love.graphics.setColor(0.7, 0.7, 0.7, 1 * alpha)

			local lockedText = language.getText("imprint_locked", _G.currentGameLang or "ko")
			local lockedOffX = 42
			local lockedOffY = -7

			if opts.imprintPanel and opts.imprintPanel.lockedText then
				lockedOffX = tonumber(opts.imprintPanel.lockedText.offsetX) or 42
				lockedOffY = tonumber(opts.imprintPanel.lockedText.offsetY) or -7
			end

			love.graphics.print(lockedText, slotX + math.floor(lockedOffX * scale + 0.5), curRowY + math.floor(rowH / 2 + lockedOffY * scale))

			if lockedFont then
				love.graphics.setFont(prevFont)
			end
		elseif not imprint or not imprint._isPrediction then
			local nameAreaH = math.floor(18 * scale + 0.5)

			if math.floor(rowH - 6 * scale) < nameAreaH then
				nameAreaH = math.max(10, math.floor(rowH - 6 * scale))
			end

			if not imprint then
				local prevFont = love.graphics.getFont()
				local emptyFont = loadNameFont()

				if emptyFont then
					love.graphics.setFont(emptyFont)
				end

				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)

				local emptyText = language.getText("imprint_empty_slot", _G.currentGameLang or "ko")
				local emptyOffX = 40
				local emptyOffY = -7

				if opts.imprintPanel and opts.imprintPanel.emptyText then
					emptyOffX = tonumber(opts.imprintPanel.emptyText.offsetX) or 40
					emptyOffY = tonumber(opts.imprintPanel.emptyText.offsetY) or -7
				end

				love.graphics.print(emptyText, slotX + math.floor(emptyOffX * scale + 0.5), curRowY + math.floor(rowH / 2 + emptyOffY * scale))

				if emptyFont then
					love.graphics.setFont(prevFont)
				end
			else
				local prevFont = love.graphics.getFont()
				local slotNameFont = loadNameFont()

				if slotNameFont then
					love.graphics.setFont(slotNameFont)
				end

				local textFont = slotNameFont or opts.font or love.graphics.getFont()
				local nameFontH = fontHeight(textFont, 12)
				local nameBaseW = 32
				local imprintIcon = imprint.icon and getIconImage(imprint.icon)

				if imprintIcon then
					nameBaseW = imprintIcon:getWidth()
				end

				local nameOffX = 8
				local nameOffY = 3
				local descOffX = 8
				local descGapY = 4

				if opts.imprintPanel then
					if opts.imprintPanel.imprintName then
						nameOffX = tonumber(opts.imprintPanel.imprintName.offsetX) or 8
						nameOffY = tonumber(opts.imprintPanel.imprintName.offsetY) or 3
					end

					if opts.imprintPanel.imprintDesc then
						descOffX = tonumber(opts.imprintPanel.imprintDesc.offsetX) or 8
						descGapY = tonumber(opts.imprintPanel.imprintDesc.gapY) or 4
					end
				end

				local nameX = slotX + nameBaseW + math.floor(nameOffX * scale + 0.5)
				local nameY = curRowY + math.floor(nameOffY * scale + 0.5)
				local nameAlpha = 1
				local dispLevel = imprint.level or 1

				if M._hoveredSlot and M._hoveredSlot.index == i and M._hoveredSlot.previewUpgrade then
					nameAlpha = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(love.timer.getTime() * 15))
					dispLevel = dispLevel + 1
				end

				local levelSuffix = " " .. romanNumeral(dispLevel)

				love.graphics.setColor(1, 0.9, 0.5, 1 * alpha)
				love.graphics.setColor(1, 0.9, 0.5, nameAlpha * alpha)
				love.graphics.print(levelSuffix, nameX + M._printFitted(textFont, language.getImprintName(imprint.id, imprint.name or "Unknown Imprint", _G.currentGameLang or "ko"), nameX, nameY, slotX + slotW - nameX - math.floor(8 * scale + 0.5) - measureTextWidth(textFont, levelSuffix)), nameY)

				local descY = nameY + nameFontH + math.floor(descGapY * scale + 0.5)
				local descW = slotW - nameBaseW - math.floor(descOffX * scale + 0.5) - math.floor(4 * scale + 0.5)

				if descW < 10 then
					descW = 10
				end

				local descLineH = math.max(1, nameFontH + math.max(1, math.floor(5 * scale + 0.5)))
				local maxLines = countFitLines(curRowY + rowH - descY - math.floor(3 * scale + 0.5), descLineH)
				local descX = slotX + nameBaseW + math.floor(descOffX * scale + 0.5)

				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)

				local textX = descX
				local shortIcon = M.getShortIconImage(M, imprint.id)

				if shortIcon then
					local shortW, shortH = shortIcon:getDimensions()

					love.graphics.setColor(1, 1, 1, 1 * alpha)
					love.graphics.draw(shortIcon, descX, descY + math.floor((descLineH - shortH) / 2))

					textX = textX + shortW + math.floor(2 * scale + 0.5)
				end

				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
				printWrapped(textFont, language.getImprintShortDesc(imprint.id, imprint.shortDesc or "", _G.currentGameLang or "ko"), textX, descY, descW - (textX - descX), descLineH, maxLines)

				if slotNameFont then
					love.graphics.setFont(prevFont)
				end
			end
		else
			local curImprint = unitImprints[i]
			local predImprint = imprint
			local pulse = 0.6 + 0.4 * math.abs(math.sin(love.timer.getTime() * 6))
			local predFontH = fontHeight(font, math.floor(12 * scale + 0.5))
			local predLineH1 = math.max(1, math.floor(predFontH + 2 * scale + 0.5))
			local predLineH2 = math.max(1, predFontH + math.max(1, math.floor(5 * scale + 0.5)))
			local colPad = math.floor(4 * scale + 0.5)
			local colGap = math.floor(4 * scale + 0.5)
			local colW = math.floor((slotW - colPad * 2 - colGap) / 2)

			if colW < 10 then
				colW = 10
			end

			local iconSize = math.floor(18 * scale + 0.5)

			if math.floor(rowH - math.floor(8 * scale + 0.5)) < iconSize then
				iconSize = math.floor(rowH - math.floor(8 * scale + 0.5))
			end

			if iconSize < 10 then
				iconSize = 10
			end

			local nameY = curRowY + math.floor(4 * scale + 0.5)
			local descY = nameY + predLineH1
			local nameW = colW - (iconSize + math.floor(4 * scale + 0.5))

			if nameW < 10 then
				nameW = 10
			end

			local lang = _G.currentGameLang or "ko"

			if nameW < math.floor(90 * scale + 0.5) then
				local rowH2 = math.floor((rowH - math.floor(6 * scale + 0.5) * 2 - math.floor(6 * scale + 0.5)) / 2)

				if rowH2 < math.floor(14 * scale + 0.5) then
					rowH2 = math.floor(14 * scale + 0.5)
				end

				local row1Y = curRowY + math.floor(4 * scale + 0.5)
				local row2Y = row1Y + rowH2 + math.floor(4 * scale + 0.5)
				local iconSizeMin = math.min(iconSize, rowH2)

				love.graphics.setLineWidth(1)
				love.graphics.setColor(0.25, 0.25, 0.25, 1 * alpha)

				local lineY = row1Y + rowH2 + math.floor(math.floor(4 * scale + 0.5) / 2)

				love.graphics.line(slotX + 2, lineY + 0.5, slotX + slotW - 2, lineY + 0.5)
				love.graphics.setLineWidth(love.graphics.getLineWidth())

				local nameX = slotX + colPad + iconSizeMin + math.floor(4 * scale + 0.5)
				local nameW2 = slotW - 2 * colPad - iconSizeMin - math.floor(4 * scale + 0.5)

				if nameW2 < 10 then
					nameW2 = 10
				end

				local maxLines2 = countFitLines(rowH2 - predLineH1, predLineH2)

				drawIconFit(curImprint and curImprint.icon, slotX + colPad, row1Y, iconSizeMin, 1 * alpha)
				love.graphics.setColor(0.6, 0.6, 0.6, 1 * alpha)
				M._printFitted(love.graphics.getFont(), curImprint and language.getImprintName(curImprint.id, curImprint.name, lang) or "Empty", nameX, row1Y, nameW2)
				love.graphics.setColor(0.85, 0.85, 0.85, 1 * alpha)

				local textX = nameX
				local shortIcon = curImprint and M.getShortIconImage(M, curImprint.id)

				if shortIcon then
					local shortW, shortH = shortIcon:getDimensions()

					love.graphics.setColor(1, 1, 1, 1 * alpha)
					love.graphics.draw(shortIcon, textX, row1Y + predLineH1 + math.floor((predLineH2 - shortH) / 2))

					textX = textX + shortW + math.floor(2 * scale + 0.5)
				end

				love.graphics.setColor(0.85, 0.85, 0.85, 1 * alpha)
				printWrapped(font, curImprint and language.getImprintShortDesc(curImprint.id, curImprint.shortDesc, lang) or "", textX, row1Y + predLineH1, nameW2 - (textX - nameX), predLineH2, maxLines2)

				drawIconFit(predImprint and predImprint.icon, slotX + colPad, row2Y, iconSizeMin, 1 * alpha)
				love.graphics.setColor(0.4, 1, 0.4, pulse * alpha)
				M._printFitted(love.graphics.getFont(), predImprint and language.getImprintName(predImprint.id, predImprint.name, lang) or "Empty", nameX, row2Y, nameW2)
				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)

				local textX2 = nameX
				local shortIcon2 = predImprint and M.getShortIconImage(M, predImprint.id)

				if shortIcon2 then
					local shortW, shortH = shortIcon2:getDimensions()

					love.graphics.setColor(1, 1, 1, 1 * alpha)
					love.graphics.draw(shortIcon2, textX2, row2Y + predLineH1 + math.floor((predLineH2 - shortH) / 2))

					textX2 = textX2 + shortW + math.floor(2 * scale + 0.5)
				end

				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
				printWrapped(font, predImprint and language.getImprintShortDesc(predImprint.id, predImprint.shortDesc, lang) or "", textX2, row2Y + predLineH1, nameW2 - (textX2 - nameX), predLineH2, maxLines2)
			else
				love.graphics.setLineWidth(1)
				love.graphics.setColor(0.25, 0.25, 0.25, 1 * alpha)

				local midX = slotX + math.floor(slotW / 2)

				love.graphics.line(midX + 0.5, curRowY + 2, midX + 0.5, curRowY + rowH - 2)
				love.graphics.setLineWidth(love.graphics.getLineWidth())

				local iconX1 = slotX + colPad
				local iconX2 = slotX + colPad + colW + colGap
				local iconY = nameY

				drawIconFit(curImprint and curImprint.icon, iconX1, iconY, iconSize, 1 * alpha)

				local nameX1 = iconX1 + iconSize + math.floor(6 * scale + 0.5)
				local curDesc = curImprint and language.getImprintShortDesc(curImprint.id, curImprint.shortDesc, lang) or ""

				love.graphics.setColor(0.6, 0.6, 0.6, 1 * alpha)
				M._printFitted(love.graphics.getFont(), curImprint and language.getImprintName(curImprint.id, curImprint.name, lang) or "Empty", nameX1, nameY, nameW)
				love.graphics.setColor(0.85, 0.85, 0.85, 1 * alpha)

				local maxLines = countFitLines(curRowY + rowH - descY - math.floor(4 * scale + 0.5), predLineH2)
				local textX = nameX1
				local shortIcon = curImprint and M.getShortIconImage(M, curImprint.id)

				if shortIcon then
					local shortW, shortH = shortIcon:getDimensions()

					love.graphics.setColor(1, 1, 1, 1 * alpha)
					love.graphics.draw(shortIcon, textX, descY + math.floor((predLineH2 - shortH) / 2))

					textX = textX + shortW + math.floor(2 * scale + 0.5)
				end

				love.graphics.setColor(0.85, 0.85, 0.85, 1 * alpha)
				printWrapped(font, curDesc, textX, descY, nameW - (textX - nameX1), predLineH2, maxLines)

				drawIconFit(predImprint and predImprint.icon, iconX2, iconY, iconSize, 1 * alpha)

				local nameX2 = iconX2 + iconSize + math.floor(6 * scale + 0.5)
				local predDesc = predImprint and language.getImprintShortDesc(predImprint.id, predImprint.shortDesc, lang) or ""

				love.graphics.setColor(0.4, 1, 0.4, pulse * alpha)
				M._printFitted(love.graphics.getFont(), predImprint and language.getImprintName(predImprint.id, predImprint.name, lang) or "Empty", nameX2, nameY, nameW)
				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)

				local textX2 = nameX2
				local shortIcon2 = predImprint and M.getShortIconImage(M, predImprint.id)

				if shortIcon2 then
					local shortW, shortH = shortIcon2:getDimensions()

					love.graphics.setColor(1, 1, 1, 1 * alpha)
					love.graphics.draw(shortIcon2, textX2, descY + math.floor((predLineH2 - shortH) / 2))

					textX2 = textX2 + shortW + math.floor(2 * scale + 0.5)
				end

				love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
				printWrapped(font, predDesc, textX2, descY, nameW - (textX2 - nameX2), predLineH2, maxLines)
			end

			if extra and extra.replaceUI then
				local replaceSlot = tonumber(extra.replaceSlot) or tonumber(extra.predictionSlot) or i
				local replaceMode = extra.replaceMode == "keep" and "keep" or "replace"
				local btnPad = math.floor(4 * scale + 0.5)
				local btnY = curRowY + rowH - math.floor(14 * scale + 0.5) - btnPad
				local btnX = slotX + btnPad
				local availW = slotW - btnPad * 2

				if availW > 20 and btnY >= curRowY + btnPad then
					local btnH = math.floor(16 * scale + 0.5)

					if btnH < 12 then
						btnH = 12
					end

					local btnGap = math.floor(3 * scale + 0.5)
					local btnMidGap = math.floor(6 * scale + 0.5)
					local btnW = math.floor(50 * scale + 0.5)

					if btnW < 38 then
						btnW = 38
					end

					if availW < btnH * maxSlots + btnGap * (maxSlots - 1) + btnMidGap + btnW * 2 + btnGap then
						btnW = math.max(34, math.floor((availW - btnH * maxSlots - btnGap * (maxSlots - 1) - btnMidGap - btnGap) / 2))
					end

					M._hit = {
						active = true,
						slots = {}
					}

					local slotBtnX = btnX

					for j = 1, maxSlots do
						local rect = {
							x = slotBtnX,
							y = btnY,
							w = btnH,
							h = btnH,
							slot = j
						}

						table.insert(M._hit.slots, rect)

						local selected = j == replaceSlot

						love.graphics.setColor(0.15, 0.15, 0.15, 0.85 * alpha)
						love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
						love.graphics.setColor(selected and 0.9 or 0.4, selected and 0.9 or 0.4, selected and 0.9 or 0.4, 1 * alpha)
						love.graphics.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1)
						love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
						love.graphics.printf(tostring(j), rect.x, rect.y + math.floor((btnH - predFontH) / 2 + 0.5), rect.w, "center")

						slotBtnX = slotBtnX + btnH + btnGap
					end

					slotBtnX = slotBtnX + btnMidGap

					local replaceBtn = {
						x = slotBtnX,
						y = btnY,
						w = btnW,
						h = btnH
					}

					M._hit.replaceBtn = replaceBtn
					M._hit.keepBtn = {
						x = slotBtnX + btnW + btnGap,
						y = btnY,
						w = btnW,
						h = btnH
					}

					local function drawModeBtn(rect, text, selected)
						love.graphics.setColor(0.15, 0.15, 0.15, 0.85 * alpha)
						love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
						love.graphics.setColor(selected and 0.9 or 0.4, selected and 0.9 or 0.4, selected and 0.9 or 0.4, 1 * alpha)
						love.graphics.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1)
						love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
						love.graphics.printf(text, rect.x + 2, rect.y + math.floor((btnH - predFontH) / 2 + 0.5), rect.w - 4, "center")
					end

					drawModeBtn(replaceBtn, language.getText("imprint_mode_replace", _G.currentGameLang or "ko"), replaceMode == "replace")
					drawModeBtn(M._hit.keepBtn, language.getText("imprint_mode_keep", _G.currentGameLang or "ko"), replaceMode == "keep")
				end
			end
		end

		love.graphics.pop()
		love.graphics.pop()
	end


	local options = panelUnit.randomOptions or panelUnit.meta and panelUnit.meta.randomOptions or panelUnit.rosterSpawnMeta and panelUnit.rosterSpawnMeta.randomOptions
	local singleOption = panelUnit.randomOption or panelUnit.meta and panelUnit.meta.randomOption or panelUnit.rosterSpawnMeta and panelUnit.rosterSpawnMeta.randomOption

	if not options and singleOption then
		options = {
			singleOption
		}
	end

	local roCfg = opts.imprintPanel and opts.imprintPanel.randomOption or nil
	local roX = rectX + roundHalf((roCfg and roCfg.x or 168) * scale)
	local roY = rectY + roundHalf((roCfg and roCfg.y or 24) * scale)
	local roSize = roundHalf((roCfg and roCfg.size or 22) * scale)
	local roGap = roundHalf((roCfg and roCfg.gap or 4) * scale)
	local roCount = math.max(1, math.floor(tonumber(roCfg and roCfg.maxSlots or 5) or 5))

	for i = 1, roCount do
		local option = options and options[i]
		local iconPath = option and factionData and factionData.getIconPath and factionData.getIconPath(option)
		local iconImg = iconPath and getIconImage(iconPath) or nil

		if options and options[i] and iconImg then
			M._roHoverProgs = M._roHoverProgs or {}
			M._roHoverProgs[i] = M._roHoverProgs[i] or 0
			M._roHoverProgs[i] = M._roHoverProgs[i] + ((tonumber(prevHoveredOptionIndex or 0) == i and 1 or 0) - M._roHoverProgs[i]) * math.min((dt or 0.016) * 12, 1)

			local iconW, iconH = iconImg:getDimensions()
			local iconScale = roSize / factionData.iconCanvasSize * (1 + 0.15 * M._roHoverProgs[i])
			local centerX = math.floor(roX + (i - 1) * (roSize + roGap) + roSize * 0.5)
			local centerY = math.floor(roY + roSize * 0.5)
			local originX = iconW * 0.5
			local originY = iconH * 0.5
			local rarity = normalizeGrade(option.rarity)

			if normalizeGrade(option.rarity) == "legendary" then
				local glowShader = getGlowShader()
				local whitePixel = getWhitePixel()

				if glowShader and whitePixel then
					local blendMode, blendAlpha = love.graphics.getBlendMode()
					local prevShader = love.graphics.getShader()

					love.graphics.setShader(glowShader)
					love.graphics.setBlendMode("add", "alphamultiply")

					local glowColor = {
						0.99,
						0.82,
						0.18
					}

					glowShader:send("glowColor", {
						glowColor[1],
						glowColor[2],
						glowColor[3],
						0.55 * alpha
					})

					local glowScale = roSize * 1.7 * iconScale

					love.graphics.draw(whitePixel, centerX, centerY, 0, glowScale, glowScale, 0.5, 0.5)
					love.graphics.setShader(love.graphics.getShader())
					love.graphics.setBlendMode(blendMode, blendAlpha)
				end
			end

			local outlineShader = getOutlineShader()

			if outlineShader then
				outlineShader:send("texelStep", {
					1 / iconW,
					1 / iconH
				})

				local outlineCfg = opts and opts.imprintPanel and opts.imprintPanel.randomOption
				local outlineColor = outlineCfg and outlineCfg.outlineColor or {
					0.55,
					0.48,
					0.43,
					1
				}
				local tutorial = rawget(_G, "Tutorial")
				local pulse = tutorial and tutorial.getTraitIconPulse and tutorial.getTraitIconPulse()

				if pulse then
					outlineShader:send("outlineColor", {
						1,
						1,
						1,
						pulse.alpha * alpha
					})
				else
					outlineShader:send("outlineColor", {
						outlineColor[1],
						outlineColor[2],
						outlineColor[3],
						(outlineColor[4] or 1) * alpha
					})
				end

				outlineShader:send("threshold", 0.05)
				outlineShader:send("radiusPx", pulse and pulse.radius or 1.15)
				love.graphics.setShader(outlineShader)
				love.graphics.draw(iconImg, centerX, centerY, 0, iconScale, iconScale, originX, originY)
				love.graphics.setShader()
			end

			love.graphics.setColor(1, 1, 1, 1 * alpha)
			love.graphics.draw(iconImg, centerX, centerY, 0, iconScale, iconScale, originX, originY)

			if option and option.rarity and _G.Render and _G.Render.drawLegendarySpriteEffects then
				if rarity == "rare" or rarity == "legendary" or rarity == "advanced" then
					_G.Render.drawLegendarySpriteEffects(opts, option, iconImg, nil, centerX, centerY, iconScale, iconScale, 0, originX, originY)
				elseif rarity == "prism" and _G.Render.getPrismFoilShader and _G.Render.getPrismFoilShader() then
					local foilCfg = opts and opts.battle and (opts.battle.jackpotFoil or opts.battle.jackpotRainbow) or {}
					local foilShader = _G.Render.getPrismFoilShader()
					local prevShader = love.graphics.getShader()
					local blendMode, blendAlpha = love.graphics.getBlendMode()

					love.graphics.setShader(foilShader)

					local angle = (foilCfg.angleDeg or 20) * math.pi / 180
					local cycle = foilCfg.cycleSec or 4

					foilShader:send("u_time", _G.Render.getPhasedSweepTime(love.timer.getTime(), option, cycle))
					foilShader:send("u_alpha", (foilCfg.alpha ~= nil and foilCfg.alpha or 0.32) * (alpha or 1))
					foilShader:send("u_dir", {
						math.cos(angle),
						math.sin(angle)
					})
					foilShader:send("u_cycle", cycle)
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
					foilShader:send("u_mixBP", foilCfg.mixBP or 0.55)
					foilShader:send("u_frameUV", {
						0,
						0,
						1,
						1
					})
					love.graphics.setColor(1, 1, 1, alpha or 1)

					if blendAlpha ~= nil then
						love.graphics.setBlendMode("add", "alphamultiply")
					else
						love.graphics.setBlendMode("add")
					end

					love.graphics.draw(iconImg, centerX, centerY, 0, iconScale, iconScale, originX, originY)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.setShader(prevShader)

					if blendAlpha ~= nil then
						love.graphics.setBlendMode(blendMode, blendAlpha)
					else
						love.graphics.setBlendMode(blendMode)
					end
				end
			end

			love.graphics.setColor(1, 1, 1, 1)

			local cellX = roX + (i - 1) * (roSize + roGap)

			M._padOptionRects = M._padOptionRects or {}
			M._padOptionRects[#M._padOptionRects + 1] = {
				x = cellX,
				y = roY,
				w = roSize,
				h = roSize
			}

			if not M._hoveredRandomOption and cellX <= mx and mx <= cellX + roSize and roY <= my and my <= roY + roSize then
				M._hoveredRandomOption = {
					option = option,
					anchor = {
						source = "imprint",
						x = cellX,
						y = roY,
						w = roSize,
						h = roSize,
						index = i
					},
					sym = panelUnit and panelUnit.sym or "W"
				}
			end
		end
	end

	local nextThreshold2 = Const.evolution.rankThresholds[panelUnit.jackpot5th == true and "prism" or panelUnit.grade or "normal"] and thresholds[(panelUnit.rank or 1) + 1]

	if false then
		local deadScale = 1.5
		local deadFont = loadNameFont()

		if deadFont then
			deadFont:setFilter("nearest", "nearest")
			love.graphics.setFont(deadFont)
		end

		love.graphics.setColor(0.9, 0.9, 0.9, 1 * alpha)
		love.graphics.print(label, math.floor(slotX + 8), math.floor(rowY + roundHalf(4 * scale) + 16), 0, deadScale, deadScale)
	end

	if not active and math.abs(state.x - hiddenX) < 1 and math.abs(state.v) < 1 then
		state.lastUnit = nil
		state.holdTimer = 0
		state.blinkTimer = 0
		state.blinkSlot = nil

		for i = 1, 5 do
			state.impactScales[i] = 0
			state.floatOffsets[i] = 0
		end
	end
end

function M.isSkillFrameHovered(x, y)
	local rect = M._skillFrameRect

	if not M._skillFrameRect or not x or not y then
		return false
	end

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if rect.drawnAt and now - rect.drawnAt > 0.25 then
		return false
	end

	return rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

function M.isPanelHovered(x, y)
	local rect = M._panelRect

	if not M._panelRect or not x or not y then
		return false
	end

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if rect.drawnAt and now - rect.drawnAt > 0.25 then
		return false
	end

	local runeRect = M._awakeningRuneRect

	if M._awakeningRuneRect and (not runeRect.drawnAt or now - runeRect.drawnAt <= 0.25) and require("src.ui.flow").awakening.hitRunes(runeRect, x, y) then
		return true
	end

	return pointInRect(x, y, rect)
end

function M.getHoveredSlot()
	return M._hoveredSlot
end

return M
