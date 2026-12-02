-- mainmenu.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/ui/mainmenu.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 主菜单模块。管理主菜单 UI、关卡选择（含难度/机器选择流程、
--           无尽模式奖牌与记录展示）、货币（原石）显示、退出确认弹窗，
--           以及菜单背景层/粒子、字体与图片资源的懒加载。

if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")
local config = require("src.ui.config")
local language = require("src.data.language")
local fontResolver = require("src.data.font_resolver")

local M = {}

-- 由宿主注入的 UI 状态表与资源表（setUI / setAssets）
local ui = nil
local assets = nil
-- reloadFonts 加载出的两套字体（正文 / 描线）
local fontMain = nil
local fontLine = nil

-- 中文字体（arkpixel）的路径、字号与 hinting
local chineseFontPath = "src/data/font/Chinese/arkpixel10.ttf"
local chineseFontSize = 10
local chineseFontHinting = "normal"

function M.setUI(newUI)
	ui = newUI
end

function M.setAssets(newAssets)
	assets = newAssets
end

M.collection = require("src.ui.collection")

function M.reloadFonts()
	if not love or not love.graphics or not love.graphics.newFont then
		return
	end

	-- 按路径直接加载字体文件：ttf/otf 走带字号的 newFont，其余（.fnt）走
	-- 无参 newFont 并挂接回退字体。返回 ok, font。
	local function loadFontFile(path)
		if type(path) ~= "string" or path == "" or not love.filesystem.getInfo(path) then
			return false, "missing font"
		end

		if tostring(path):lower():match("%.ttf$") or tostring(path):lower():match("%.otf$") then
			return pcall(love.graphics.newFont, path, chineseFontSize, chineseFontHinting)
		end

		local ok, font = pcall(love.graphics.newFont, path)

		if ok and font then
			fontResolver.attachFallbacks(font, path)
		end

		return ok, font
	end

	-- loadFontFile 的包装：成功时统一设置 nearest 过滤，只返回字体对象
	-- （拉丁回退字体用）。失败返回 nil。
	local function loadFontFiltered(path)
		if type(path) ~= "string" or path == "" or not love.filesystem.getInfo(path) then
			return nil
		end

		local ok, font = loadFontFile(path)

		if ok and font then
			font:setFilter("nearest", "nearest")

			return font
		end

		return nil
	end

	local ok, font = loadFontFile(fontResolver.isChinese() and chineseFontPath or fontResolver.resolve("src/data/font/Galmuri9WS.fnt"))

	if ok and font then
		font.setFilter(font, "nearest", "nearest")

		if fontResolver.isChinese() and _G.registerChineseShadowFont then
			_G.registerChineseShadowFont(font)
		end

		if fontResolver.isChinese() and _G.registerChineseLatinFallbackFont then
			_G.registerChineseLatinFallbackFont(font, loadFontFiltered(_G.resolveChineseLatinFallbackPath and _G.resolveChineseLatinFallbackPath("src/data/font/Galmuri9WS.fnt") or "src/data/font/Galmuri9WS.fnt"))
		end

		fontMain = font
	end

	local linePath = fontResolver.isChinese() and chineseFontPath or fontResolver.resolve("src/data/font/Galmuri9WSLine.fnt")
	local okLine, lineFont = loadFontFile(linePath)

	if okLine and lineFont then
		lineFont.setFilter(lineFont, "nearest", "nearest")

		if fontResolver.isChinese() and _G.registerChineseShadowFont then
			_G.registerChineseShadowFont(lineFont)
		end

		if _G.maybeRegisterSLineTtfTextEffect then
			_G.maybeRegisterSLineTtfTextEffect(lineFont, "src/data/font/Galmuri9WSLine.fnt", linePath, _G.currentGameLang or "ko")
		end

		if fontResolver.isChinese() and _G.registerChineseLatinFallbackFont then
			_G.registerChineseLatinFallbackFont(lineFont, loadFontViaResolver(_G.resolveChineseLatinFallbackPath and _G.resolveChineseLatinFallbackPath("src/data/font/Galmuri9WSLine.fnt") or "src/data/font/Galmuri9WSLine.fnt"))
		end

		fontLine = lineFont
	end
end

-- 图片资源（ensureAssetsLoaded 懒加载，未加载前为 nil）
local logoImg = nil
local upgradeIcon = nil
local discordIcon = nil
local collectionIcon = nil
local collectionOpenIcon = nil
local achievementIcon = nil
local achievementOpenIcon = nil
local originiteIcon = nil
local menuButtonImg = nil

-- 原石（货币）数量与正在显示的数量（后者向实际值滚动趋近）
local originite = 0
local originiteDisplay = 0

local menuButtonData = nil
local playButtonImg = nil
local playButtonData = nil
local optionButtonImg = nil
local optionButtonData = nil
local quitButtonImg = nil
local quitButtonData = nil
local menuButtonBgImg = nil
local stageWindowImg = nil

-- 播放 assets 中预加载的木头落下音效（开始/收起动画用）
local function playWoodDrop()
	if not (assets and assets.audio and assets.audio.woodDrop) then
		return
	end

	local src = assets.audio.woodDrop
	local sfxVolume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1
	local baseGain = assets and assets.audioBaseGain and assets.audioBaseGain.woodDrop or 1

	if src.setVolume then
		src.setVolume(src, sfxVolume * baseGain)
	end

	if src.isPlaying and src.isPlaying(src) then
		src.stop(src)
	end

	src.play(src)
end

local function playWoodDropUp()
	if not (assets and assets.audio and assets.audio.woodDropUp) then
		return
	end

	local src = assets.audio.woodDropUp
	local sfxVolume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1
	local baseGain = assets and assets.audioBaseGain and assets.audioBaseGain.woodDropUp or 1

	if src.setVolume then
		src.setVolume(src, sfxVolume * baseGain)
	end

	if src.isPlaying and src.isPlaying(src) then
		src.stop(src)
	end

	src.play(src)
end

-- UI 音效源（ensureAssetsLoaded 中创建，缺失时回退用 assets 里的）
local hoverSfx = nil
local clickSfx = nil
local heavyHitSfx = nil

-- 关卡标题图（stage1title.png … stage6title.png）
local stageTitleImgs = {}

local stageWindowRopeImg = nil
local titleBackgroundImg = nil
local stageTitleImg = nil
local arrowImg = nil
local backButtonImg = nil
local bronzeMedalImg = nil
local silverMedalImg = nil
local goldMedalImg = nil
local stageCardImg = nil
local stageCardAltImg = nil

-- 关卡卡面图与像素数据（难度卡面单独一套，见下方 diffCard*）
local stageImgs = {}
local stageCardData = nil
local stageImgDatas = {}
local diffCardEasyImg = nil
local diffCardNormalImg = nil
local diffCardHardImg = nil
local diffCardEasyData = nil
local diffCardNormalData = nil
local diffCardHardData = nil
local saveSlotImg = nil
local saveDataTitleImg = nil

-- 背景滚动层与漂浮粒子
local bgLayers = {}
local bgParticles = {}

-- 云影着色器（背景层之上）源码与实例
local cloudShaderSrc = [[
    extern number time;

    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
        vec4 texColor = Texel(texture, texture_coords);
        vec2 uv = screen_coords / love_ScreenSize.xy;

        // Continuous low-frequency waves replace the old lattice/hash FBM.
        // Some low-precision fragment GPUs evaluated the hash in blocks, making
        // the cloud shade expose square cell boundaries. These inputs remain in
        // a small numeric range and contain no floor-based grid at all.
        const float TAU = 6.28318530718;
        float phase = time * (TAU / 100.0);
        float cloudField = 0.50;
        cloudField += 0.22 * sin(TAU * dot(uv, vec2(0.72, 0.31)) + phase);
        cloudField += 0.14 * sin(TAU * dot(uv, vec2(-0.38, 0.83)) - phase * 2.0 + 1.70);
        cloudField += 0.08 * sin(TAU * dot(uv, vec2(1.16, -0.54)) + phase * 3.0 + 0.60);
        float shadow = smoothstep(0.12, 0.88, cloudField);

        vec3 shadowTint = vec3(0.9, 0.9, 1.0);
        vec3 sunTint = vec3(1.05, 1.02, 0.98);

        vec3 finalRGB = texColor.rgb;
        // Apply the cloud over the full image. A separate screen-region cutoff,
        // however soft, can become a visible contour after driver quantization.
        float shadowAmt = shadow * 0.72;
        finalRGB = mix(finalRGB * sunTint, finalRGB * shadowTint * 0.7, shadowAmt);

        // Sub-pixel interleaved noise breaks up 8/10-bit gradient bands without
        // reading as grain at the virtual resolution or after integer scaling.
        float dither = fract(52.9829189
            * fract(dot(screen_coords, vec2(0.06711056, 0.00583715)))) - 0.5;
        finalRGB += vec3(dither * (1.0 / 255.0));

        return vec4(clamp(finalRGB, vec3(0.0), vec3(1.0)), texColor.a) * color;
    }
]]
local cloudShader = nil

-- 闪白着色器（奖牌揭示等）源码与实例
local flashShaderSrc = [[
    extern number mixFactor;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        vec4 texcolor = Texel(tex, tc);
        vec3 finalRGB = mix(texcolor.rgb, vec3(1.0, 1.0, 1.0), mixFactor);
        return vec4(finalRGB, texcolor.a) * color;
    }
]]
local flashShader = nil

-- 剪影着色器（锁定关卡卡面）源码与实例
local silhouetteShaderSrc = [[
    extern number time;
    extern vec4 tintColor;

    float colorDist(vec3 c1, vec3 c2) {
        return length(c1 - c2);
    }

    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
        // 1. Get original pixel to enforce strict alpha mask boundary
        vec4 originalColor = Texel(texture, texture_coords);
        if (originalColor.a < 0.01) {
            return vec4(0.0);
        }

        // 2. Sample texture at native resolution for perfectly sharp, crisp pixel art
        vec4 texColor = Texel(texture, texture_coords);
        vec3 rgb = texColor.rgb;
        vec3 finalRGB = rgb;

        // 3. Pixel-perfect original color groups from stage2.png & stage3.png
        // Group 1: Sky & Pale Highlights (Stage 3 and Stage 2 cave background wall)
        vec3 sky1 = vec3(178.0/255.0, 165.0/255.0, 146.0/255.0); // B2A592
        vec3 sky2 = vec3(207.0/255.0, 192.0/255.0, 171.0/255.0); // CFC0AB
        vec3 sky3 = vec3(228.0/255.0, 204.0/255.0, 183.0/255.0); // E4CCB7
        vec3 sky4 = vec3(194.0/255.0, 174.0/255.0, 152.0/255.0); // C2AE98
        vec3 sky5 = vec3(55.0/255.0, 46.0/255.0, 63.0/255.0);    // 372E3F (Stage 2 dominant back wall)
        vec3 sky6 = vec3(30.0/255.0, 28.0/255.0, 46.0/255.0);    // 1E1C2E (Stage 2 dark back wall)

        // Group 2: Midtone Clay & Ground
        vec3 mid1 = vec3(203.0/255.0, 158.0/255.0, 114.0/255.0); // CB9E72
        vec3 mid2 = vec3(175.0/255.0, 133.0/255.0, 102.0/255.0); // AF8566
        vec3 mid3 = vec3(179.0/255.0, 116.0/255.0, 92.0/255.0);  // B3745C
        vec3 mid4 = vec3(161.0/255.0, 134.0/255.0, 116.0/255.0); // A18674

        // Group 3: Dark Shadows & Deep Rocks
        vec3 dark1 = vec3(108.0/255.0, 72.0/255.0, 69.0/255.0);  // 6C4845
        vec3 dark2 = vec3(134.0/255.0, 122.0/255.0, 112.0/255.0); // 867A70
        vec3 dark3 = vec3(137.0/255.0, 101.0/255.0, 86.0/255.0);  // 896556

        // 4. Mapped Target Colors (Ultra-Flat Achromatic Silhouette Swap)
        // Snaps all ground, rocks, shadows, and extra colors to a single flat charcoal black (#141414).
        // Only the sky is a slightly lighter stone gray (#212121), creating a beautiful flat silhouette relief.
        // This completely obliterates all internal visual shapes, making the stage totally unrecognizable!
        vec3 targetSky = vec3(0.13, 0.13, 0.13);   // #212121 (Slightly lighter dark-gray sky)
        vec3 targetMid = vec3(0.08, 0.08, 0.08);   // #141414 (Flat dark charcoal ground)
        vec3 targetDark = vec3(0.08, 0.08, 0.08);  // #141414 (Flat dark charcoal shadows)

        float thres = 0.09; // Matching threshold

        // Apply dynamic color swapping
        if (colorDist(rgb, sky1) < thres || colorDist(rgb, sky2) < thres || colorDist(rgb, sky3) < thres || colorDist(rgb, sky4) < thres || colorDist(rgb, sky5) < thres || colorDist(rgb, sky6) < thres) {
            finalRGB = targetSky;
        } else if (colorDist(rgb, mid1) < thres || colorDist(rgb, mid2) < thres || colorDist(rgb, mid3) < thres || colorDist(rgb, mid4) < thres) {
            finalRGB = targetMid;
        } else if (colorDist(rgb, dark1) < thres || colorDist(rgb, dark2) < thres || colorDist(rgb, dark3) < thres) {
            finalRGB = targetDark;
        } else {
            // Fallback blend for extra colors - snapped flat to the dark ground color to eliminate all detail
            finalRGB = targetMid;
        }

        // 5. Force 100% pure achromatic gray (eliminate any possible color leak/tint)
        float gray = (finalRGB.r + finalRGB.g + finalRGB.b) / 3.0;
        finalRGB = vec3(gray);

        // Prevent compiler optimization of uniforms and guarantee strict boundaries using pure achromatic additions
        float dummy = (tintColor.r + tintColor.g + tintColor.b) * 0.000001 + time * 0.0000001;
        finalRGB += vec3(dummy);

        return vec4(finalRGB, originalColor.a * color.a);
    }
]]
local silhouetteShader = nil

-- 背景粒子数量与尺寸参数
local particleCount = 30
local particleSizeMul = 2

local function stagePageCount()
	return 2
end

-- 无尽奖牌的档位顺序、描边墨色与版式参数
local medalTiers = {
	"bronze",
	"silver",
	"gold",
	"abyss"
}
local inkColor = {
	0.1803921568627451,
	0.13333333333333333,
	0.1843137254901961
}
local medalLayout = {
	step = 30,
	medal = 2,
	gap = 7,
	placeGap = 7,
	labelGap = 5
}

function M.getOriginiteAmount()
	return originite
end

function M.setOriginiteAmount(amount)
	originite = amount or 0
	originiteDisplay = originite
end

function M.addOriginite(amount)
	originite = math.max(0, originite + (amount or 0))
end

function M.setRunSaves(saves)
	M.stageSelect.runSaves = type(saves) == "table" and saves or {}
	M.stageSelect.saveSlotRect = nil
	M.stageSelect.saveSlotHovered = false
	M.stageSelect.saveSlotPressed = false
	M.stageSelect.saveSlotPressedProg = 0
	M.stageSelect.saveSlotClickFeedback = 0
end

function M.isEndlessWindow()
	return M.stageSelect ~= nil and M.stageSelect.active == true and M.stageSelect.endless == true
end

-- 取难度卡面（图, 像素数据）：无尽窗口下只有 2 号位是无尽卡
function M._diffCard(index)
	if M.isEndlessWindow() then
		local card = M._endlessCard or {}

		if index == 2 then
			return card.img, card.data
		end

		return nil, nil
	end

	if index == 1 then
		return diffCardEasyImg, diffCardEasyData
	end

	if index == 2 then
		return diffCardNormalImg, diffCardNormalData
	end

	return diffCardHardImg, diffCardHardData
end

function M.endlessRecordText(record, lang)
	local ok, text = pcall(string.format, language.getText("wave_label_fmt", lang), tonumber(record.wave) or 0)

	return ok and text or tostring(record.wave or 0)
end

-- 带墨色描边地绘制一行文字：先在四个方向各偏 1px 印一遍墨色，再印正文色
local function drawOutlinedText(font, text, x, y, color, alpha)
	love.graphics.setFont(font)
	love.graphics.setColor(inkColor[1], inkColor[2], inkColor[3], alpha)

	for _, offset in ipairs({
		{
			-1,
			0
		},
		{
			1,
			0
		},
		{
			0,
			-1
		},
		{
			0,
			1
		}
	}) do
		love.graphics.print(text, x + offset[1], y + offset[2])
	end

	love.graphics.setColor(color[1], color[2], color[3], alpha)
	love.graphics.print(text, x, y)
end

-- 计算一行文字的实际墨迹包围盒 {左, 上, 右, 下}（相对打印点），按字体+文本缓存。
-- 把文字渲染到小画布上逐像素扫描 alpha 得到，避免字体度量与实际字形不符。
local function inkTextBox(font, text)
	M._inkBoxes = M._inkBoxes or setmetatable({}, {
		__mode = "k"
	})

	if not M._inkBoxes[font] then
		M._inkBoxes[font] = {}
	end

	local cache = M._inkBoxes[font]

	if cache[text] then
		return cache[text]
	end

	local canvasW = math.max(1, font:getWidth(text) + 8)
	local canvasH = math.max(1, font:getHeight() + 8)
	local box = {
		0,
		0,
		font:getWidth(text) - 1,
		font:getHeight() - 1
	}
	local ok, canvas = pcall(love.graphics.newCanvas, canvasW, canvasH)

	if ok and canvas then
		love.graphics.push("all")
		love.graphics.setCanvas(canvas)
		love.graphics.origin()
		love.graphics.setScissor()
		love.graphics.setShader()
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.setFont(font)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(text, 4, 4)
		love.graphics.pop()

		local data = canvas:newImageData()
		local minX = canvasW
		local minY = canvasH
		local maxX = -1
		local maxY = -1

		for py = 0, canvasH - 1 do
			for px = 0, canvasW - 1 do
				local r, g, b, a = data:getPixel(px, py)

				if a and a > 0.05 then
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
		end

		if minX <= maxX then
			box = {
				minX - 4,
				minY - 4,
				maxX - 4,
				maxY - 4
			}
		end

		data:release()
		canvas:release()
	end

	cache[text] = box

	return box
end

-- 每帧更新无尽奖牌提示的悬停进度（由 _markEndlessMedal 在绘制时登记命中的区域）
function M._updateEndlessMedalHints(dt, mx, my)
	local ss = M.stageSelect
	local shown = ss and ss.active and ss.diffActive and ss.phase ~= "leave" and not ss.machineActive and M.isEndlessWindow() and (not M.exitConfirm or not M.exitConfirm.active) and not M.collection.isOpen()

	for key, hint in pairs(M._endlessMedalHints or {}) do
		local active = shown and hint.seen and hint.stage == ss.selectedStage and hint.alpha > 0.95
		local hovered = active and mx and my and hint.x <= mx and mx < hint.x + hint.w and hint.y <= my and my < hint.y + hint.h

		hint.hovered = hovered == true
		hint.progress = hint.progress + ((hovered and 1 or 0) - hint.progress) * (1 - math.exp(-dt * 14))

		if not active then
			hint.progress = 0
		end

		hint.seen = false
	end
end

-- 登记一个无尽奖牌的命中区域（绘制最佳成绩时调用），返回当前是否悬停
function M._markEndlessMedal(id, stage, wave, x, y, w, h, alpha)
	M._endlessMedalHints = M._endlessMedalHints or {}

	local hints = M._endlessMedalHints
	local hint = hints[id] or {
		progress = 0
	}

	hints[id] = hint
	hint.h = h
	hint.w = w
	hint.y = y
	hint.x = x
	hint.seen = true
	hint.alpha = alpha
	hint.wave = wave
	hint.stage = stage

	if alpha > 0.95 and Controller and Controller.mark then
		Controller.mark("stage", "endless_medal_" .. id, x, y, w, h)
	end

	return hint.hovered
end

function M._drawEndlessMedalHints(uiArg)
	if not M.stageSelect or not M.stageSelect.active or not M.stageSelect.diffActive or not M.isEndlessWindow() then
		return
	end

	local ss = M.stageSelect
	local lang = uiArg.menuSettings and uiArg.menuSettings.language or "ko"
	local textFit = require("src.ui.widgets").text_fit

	for _, tier in ipairs(medalTiers) do
		if M._endlessMedalHints and M._endlessMedalHints[tier] then
			local hint = M._endlessMedalHints[tier]

			if hint.seen and hint.stage == ss.selectedStage and hint.progress > 0.02 then
				local text = language.getText("endless_medal_wave_hint", lang):gsub("{wave}", tostring(hint.wave))
				local font = uiArg.font or fontMain or love.graphics.getFont()
				local pad = 6
				local vpad = 4
				local textW = math.min(uiArg.virtual.W - 32, font:getWidth(text) + pad * 2)
				local fit = textFit.fit(text, textW - pad * 2, font, {
					maxLines = 2,
					lang = lang
				})
				local boxH = math.ceil(fit.font:getHeight() * (fit.scale or 1) * #fit.lines + 2 * (#fit.lines - 1) + vpad * 2)
				local boxX = math.floor(math.max(8, math.min(uiArg.virtual.W - textW - 8, hint.x + hint.w / 2 - textW / 2)))
				local boxY = math.floor(math.max(8, hint.y - boxH - 4 + 4 * (1 - hint.progress)))
				local alpha = hint.progress * hint.alpha

				love.graphics.push("all")

				local bg = {
					0,
					0,
					0,
					0.98 * alpha
				}

				if not uiArg.tooltip or not uiArg.tooltip.drawPixelRoundedRect then
					love.graphics.setColor(bg)
					love.graphics.rectangle("fill", boxX, boxY, textW, boxH)
				else
					uiArg.tooltip:drawPixelRoundedRect(boxX, boxY, textW, boxH, bg, nil)
				end

				love.graphics.setColor(1, 0.9, 0.5, alpha)
				textFit.draw(fit, boxX + pad, boxY + vpad, textW - pad * 2, boxH - vpad * 2, {
					align = "center",
					dy = -1,
					key = "endless_medal_" .. tier
				})
				love.graphics.pop()
			end
		end
	end
end

-- 在难度卡上绘制无尽最佳成绩：奖牌排 + “最佳波次”文字 + 全球排名
function M._drawEndlessBestLook(uiArg, record, cx, cy, rot, sx, sy, w, alpha, lang)
	local endless = require("src.game.endless")
	local wave = tonumber(record and record.wave) or 0
	local top = math.floor(cy - w * math.abs(sx) * 0.5 + 0.5)
	local bottom = math.floor(cy + w * math.abs(sx) * 0.5 + 0.5)
	local earned = {}

	for _, medal in ipairs(endless.MEDALS) do
		if medal.wave <= wave then
			earned[medal.id] = true
		end
	end

	local startX = math.floor(cx - 0.5 - ((#medalTiers - 1) * medalLayout.step + 12 * medalLayout.medal) / 2 + 0.5)
	local medalY = top - medalLayout.gap - 1

	for i, tier in ipairs(medalTiers) do
		local img = M._endlessMedalImage(tier)

		if img then
			local hovered = M._markEndlessMedal(tier, uiArg, endless.MEDALS[i].wave, startX + (i - 1) * medalLayout.step, medalY + 1 - 14 * medalLayout.medal, 12 * medalLayout.medal, 14 * medalLayout.medal, alpha)

			if earned[tier] then
				love.graphics.setColor(1, 1, 1, alpha)
			elseif hovered then
				love.graphics.setColor(0.45, 0.38, 0.5, alpha)
			else
				love.graphics.setColor(0.2, 0.16, 0.24, 0.85 * alpha)
			end

			love.graphics.draw(img, startX + (i - 1) * medalLayout.step - 2 * medalLayout.medal, medalY + 1 - 15 * medalLayout.medal, 0, medalLayout.medal, medalLayout.medal)
		end
	end

	if not record then
		M._drawEndlessPlace(uiArg, cx, bottom + medalLayout.gap, alpha, lang)

		return
	end

	local label = language.getText("endless_best_label", lang)
	local value = tostring(record.wave or 0)
	local labelBox = inkTextBox(fontMain, label)
	local valueBox = inkTextBox(fontMain, value)
	local labelW = labelBox[3] - labelBox[1] + 1
	local valueW = valueBox[3] - valueBox[1] + 1
	local textX = math.floor(cx - 0.5 - (labelW + medalLayout.labelGap + valueW) / 2 + 0.5)
	local textY = bottom + medalLayout.gap + 1 - math.min(labelBox[2], valueBox[2])

	drawOutlinedText(fontMain, label, textX - labelBox[1], textY, {
		0.84,
		0.76,
		0.66
	}, alpha)
	drawOutlinedText(fontMain, value, textX + labelW + medalLayout.labelGap - valueBox[1], textY, {
		1,
		0.86,
		0.45
	}, alpha)
	M._drawEndlessPlace(uiArg, cx, textY + math.max(labelBox[4], valueBox[4]) + medalLayout.placeGap, alpha, lang)
end

-- 绘制全球排名一行（奖杯图 + 名次文字 + 箭头），并登记菜单命中区域
function M._drawEndlessPlace(uiArg, cx, y, alpha, lang, stage)
	local ranking = require("src.ui.ranking")
	local place = ranking.myPlace(uiArg, stage)
	local trophy = place and ranking.trophyImage(place)

	if not place or not trophy then
		return
	end

	local hovered = ranking.menuPlaceHovered(stage)
	local prefix, suffix = language.getText("endless_rank_global_fmt", lang):match("^(.-)%%d(.*)$")

	prefix = prefix or ""
	suffix = suffix or ""

	local placeText = tostring(place)
	local fullText = prefix .. placeText .. suffix

	local function measure(text)
		local w = _G.measureChineseMixedTextWidth and _G.measureChineseMixedTextWidth(text, fontMain)

		if w then
			return w
		end

		return fontMain:getWidth(text)
	end

	local box = inkTextBox(fontMain, fullText)
	local textW = box[3] - box[1] + 1
	local totalW = 14 + medalLayout.labelGap + textW + 4 + 3
	local drawX = math.floor(cx - 0.5 - totalW / 2 + 0.5)

	love.graphics.setColor(1, 1, 1, alpha)
	love.graphics.draw(trophy, drawX - 1, y - 2 - (hovered and 1 or 0))

	local textX = drawX + 14 + medalLayout.labelGap - box[1]
	local textY = y + 2 - box[2]
	local colorDim = hovered and {
		0.96,
		0.9,
		0.82
	} or {
		0.84,
		0.76,
		0.66
	}
	local colorBright = hovered and {
		1,
		0.93,
		0.62
	} or {
		1,
		0.86,
		0.45
	}

	drawOutlinedText(fontMain, prefix, textX, textY, colorDim, alpha)
	drawOutlinedText(fontMain, placeText, textX + measure(prefix .. placeText) - measure(placeText), textY, colorBright, alpha)
	drawOutlinedText(fontMain, suffix, textX + measure(fullText) - measure(suffix), textY, colorDim, alpha)
	ranking.drawChevron(drawX + 14 + medalLayout.labelGap + textW + 4 + (hovered and 1 or 0), y + 2 + math.floor((box[4] - box[2]) / 2) - 2, hovered and colorBright or colorDim, alpha, true)
	ranking.setMenuPlace(uiArg, drawX - 3, y - 2, totalW + 6, 16, alpha, stage)
end

-- 在难度卡上绘制战役最佳成绩（无最佳时只画全球排名行）
function M._drawCampaignRecord(uiArg, stage, cx, cy, sx, sy, alpha)
	if not fontMain or alpha <= 0.02 then
		return
	end

	local lang = ui and ui.menuSettings and ui.menuSettings.language or "ko"
	local bottom = math.floor(cy + sy * math.abs(sx) * 0.5 + 0.5)
	local best = require("src.game.run_report").campaignBest(uiArg, stage)
	local savedFont = love.graphics.getFont()

	if best then
		local label = language.getText("campaign_best_label", lang)
		local value = require("src.ui.ranking").formatClear(best)
		local labelBox = inkTextBox(fontMain, label)
		local valueBox = inkTextBox(fontMain, value)
		local labelW = labelBox[3] - labelBox[1] + 1
		local valueW = valueBox[3] - valueBox[1] + 1
		local textX = math.floor(cx - 0.5 - (labelW + medalLayout.labelGap + valueW) / 2 + 0.5)
		local textY = bottom + medalLayout.gap + 1 - math.min(labelBox[2], valueBox[2])

		drawOutlinedText(fontMain, label, textX - labelBox[1], textY, {
			0.84,
			0.76,
			0.66
		}, alpha)
		drawOutlinedText(fontMain, value, textX + labelW + medalLayout.labelGap - valueBox[1], textY, {
			1,
			0.86,
			0.45
		}, alpha)
		M._drawEndlessPlace(uiArg, cx, textY + math.max(labelBox[4], valueBox[4]) + medalLayout.placeGap, alpha, lang, stage)
	else
		M._drawEndlessPlace(uiArg, cx, bottom + medalLayout.gap, alpha, lang, stage)
	end

	if savedFont then
		love.graphics.setFont(savedFont)
	end
end

-- 在无尽难度卡上绘制最佳成绩与最近成绩面板
function M._drawEndlessCardRecord(uiArg, cx, cy, rot, sx, sy, w, alpha, showRecent)
	local endless = require("src.game.endless")
	local best = endless.best(uiArg)

	if not fontMain or alpha <= 0.02 then
		return
	end

	local lang = ui and ui.menuSettings and ui.menuSettings.language or "ko"
	local savedFont = love.graphics.getFont()

	love.graphics.setFont(fontMain)
	M._drawEndlessBestLook(uiArg, best, cx, cy, rot, sx, sy, w, alpha, lang)
	love.graphics.setFont(fontMain)

	local recent = endless.recent(uiArg)

	if showRecent and #recent > 0 then
		local label = language.getText("endless_recent_label", lang)
		local lines = {}

		for i = 1, math.min(5, #recent) do
			lines[i] = M.endlessRecordText(recent[i], lang)
		end

		local padX = 8
		local padY = 6
		local lineH = fontMain:getHeight() + 4
		local boxW = fontMain:getWidth(label)

		for _, line in ipairs(lines) do
			boxW = math.max(boxW, fontMain:getWidth(line))
		end

		boxW = math.ceil(boxW + padX * 2)

		local boxH = math.ceil(padY * 2 + lineH * (#lines + 1) + 2)
		local screenW = ui and ui.virtual and ui.virtual.W or 640
		local panelX = math.floor(cx + sy * math.abs(rot) * 0.5 + 8 + 0.5)

		if panelX + boxW > screenW - 8 then
			panelX = math.floor(cx - sy * math.abs(rot) * 0.5 - 8 - boxW + 0.5)
		end

		local panelY = math.floor(cy - boxH * 0.5 + 0.5)
		local bg = {
			0.06,
			0.05,
			0.08,
			0.92 * alpha
		}

		if ui and ui.tooltip and ui.tooltip.drawPixelRoundedRect then
			ui.tooltip:drawPixelRoundedRect(panelX, panelY, boxW, boxH, bg, bg)
		else
			love.graphics.setColor(bg)
			love.graphics.rectangle("fill", panelX, panelY, boxW, boxH)
		end

		love.graphics.setColor(0.84, 0.76, 0.66, alpha)
		love.graphics.print(label, panelX + padX, panelY + padY)

		for i, line in ipairs(lines) do
			local entry = recent[i]
			local isBest = best ~= nil and (entry == best or entry.wave == best.wave and entry.pct == best.pct and entry.time == best.time)

			if isBest then
				love.graphics.setColor(1, 0.86, 0.45, alpha)
			else
				love.graphics.setColor(0.95, 0.9, 0.78, alpha)
			end

			love.graphics.print(line, panelX + padX, panelY + padY + lineH * i + 2)
		end
	end

	love.graphics.setFont(savedFont)
	love.graphics.setColor(1, 1, 1, 1)
end

-- 无尽奖牌图（按档位懒加载并缓存，失败缓存 false）
function M._endlessMedalImage(id)
	M._endlessMedals = M._endlessMedals or {}

	if M._endlessMedals[id] ~= nil then
		return M._endlessMedals[id] or nil
	end

	local img = false
	local file = ({
		bronze = "bronzemedal",
		abyss = "diamondmedal",
		gold = "goldmedal",
		silver = "silvermedal"
	})[id]

	if file then
		local okData, data = pcall(love.image.newImageData, "src/sprites/icons/menu/" .. file .. ".png")

		if okData and data then
			local okImg, loaded = pcall(love.graphics.newImage, data)

			if okImg and loaded then
				loaded.setFilter(loaded, "nearest", "nearest")

				img = loaded
			end
		end
	end

	M._endlessMedals[id] = img

	return img or nil
end

-- 在关卡卡面上绘制已达成的无尽奖牌排（小尺寸）
function M._drawEndlessStageBest(uiArg, cx, cy, rot, sx, sy, w, h, alpha)
	if alpha <= 0.02 then
		return
	end

	local endless = require("src.game.endless")
	local best = endless.best(uiArg)
	local wave = tonumber(best and best.wave) or 0

	love.graphics.push()
	love.graphics.translate(cx, cy)
	love.graphics.rotate(rot or 0)
	love.graphics.scale(sx, sy)
	love.graphics.setColor(1, 1, 1, alpha)

	local count = 0

	for _, medal in ipairs(endless.MEDALS) do
		local img = medal.wave <= wave and M._endlessMedalImage(medal.id)

		if img then
			local imgW, imgH = img:getDimensions()

			love.graphics.draw(img, -w * 0.5 + 21 + count * 16, -h * 0.5 + 24, 0, 1.8, 1.8, imgW * 0.5, imgH * 0.5)

			count = count + 1
		end
	end

	love.graphics.pop()
	love.graphics.setColor(1, 1, 1, 1)
end

function M.getRunSave(index)
	local i = math.max(1, math.floor(tonumber(index or 1) or 1))

	if M.isEndlessWindow() then
		return require("src.game.endless").slot(i)
	end

	local saves = M.stageSelect and M.stageSelect.runSaves

	return type(saves) == "table" and saves[i] or nil
end

local DISCORD_URL = "https://discord.com/invite/XthPFC9thw"
local assetsLoaded = false
local hitPad = 0

-- 矩形命中测试（hitPad 当前为 0，即不外扩）
local function rectContainsPadded(item, mx, my)
	if not item.rect then
		return false
	end

	local pad = hitPad

	return item.rect.x - pad <= mx and mx <= item.rect.x - pad + item.rect.w + pad * 2 and item.rect.y - pad <= my and my <= item.rect.y - pad + item.rect.h + pad * 2
end

-- 在命中鼠标的若干项中取中心最近的一项下标（手柄导航用）
local function nearestIndex(items, mx, my)
	local best = nil
	local bestDist = math.huge

	for i, item in ipairs(items) do
		if rectContainsPadded(item, mx, my) then
			local rect = item.rect
			local dx = mx - (rect.x + rect.w * 0.5)
			local dy = my - (rect.y + rect.h * 0.5)
			local dist = dx * dx + dy * dy

			if bestDist > dist then
				bestDist = dist
				best = i
			end
		end
	end

	return best
end

-- 主菜单图标按钮的布局度量：图标尺寸、标签尺寸与命中块
local function iconLayout(opts, img, text, font, cx, cy)
	local iconScale = tonumber(opts.iconScale) or tonumber(opts.drawMul) or 1.5
	local labelGap = tonumber(opts.labelGapPx) or 6
	local labelScale = tonumber(opts.labelScale) or 1.1
	local imgW, imgH = img:getDimensions()
	local rawTextW = font:getWidth(text)
	local textW = rawTextW * labelScale
	local fontH = font:getHeight() * labelScale
	local idleIconW = imgW * iconScale
	local idleIconH = imgH * iconScale

	return {
		iconScreenCx = cx,
		iconScreenCy = cy,
		hitBlockW = math.max(idleIconW, textW),
		hitBlockH = idleIconH + labelGap + fontH,
		idleIconW = idleIconW,
		idleIconH = idleIconH,
		iconBaseScale = iconScale,
		labelGap = labelGap,
		labelScale = labelScale,
		labelOffsetX = tonumber(opts.labelOffsetX) or 0,
		localLabelY = idleIconH / 2 + labelGap,
		rawTextW = rawTextW,
		texHalfW = imgW / 2,
		texHalfH = imgH / 2
	}
end

local function nextIconCenterX(layout, totalW, gap, img, opts)
	local iconScale = tonumber(opts.iconScale) or tonumber(opts.drawMul) or 1.5
	local imgW = img:getDimensions() * iconScale

	return math.floor(layout.iconScreenCx + totalW / 2 + (tonumber(gap) or 24) + imgW / 2 + (tonumber(opts.offsetX) or 0)), imgW
end

-- 绘制图标按钮并返回其命中矩形
local function drawIconButton(layout, img, text, font, alpha, scale, xOff, disabled)
	local drawAlpha = disabled and alpha * 0.55 or alpha

	love.graphics.push()
	love.graphics.translate(layout.iconScreenCx + (xOff or 0), layout.iconScreenCy)
	love.graphics.scale(scale, scale)
	love.graphics.setColor(1, 1, 1, drawAlpha)

	local imgW, imgH = img:getDimensions()

	love.graphics.draw(img, 0, 0, 0, layout.iconBaseScale, layout.iconBaseScale, math.floor(imgW / 2), math.floor(imgH / 2))
	love.graphics.print(text, layout.labelOffsetX, layout.localLabelY, 0, layout.labelScale, layout.labelScale, layout.rawTextW * 0.5, 0)
	love.graphics.pop()

	local hitW = layout.hitBlockW * scale
	local hitH = layout.hitBlockH * scale

	return {
		x = layout.iconScreenCx - hitW / 2,
		y = math.floor(layout.iconScreenCy - layout.idleIconH / 2 * scale),
		w = hitW,
		h = hitH
	}
end

-- 按钮缩放状态推进：按下 0.913…、悬停 1.130…、常态 1，并处理点击回调
local function updateButtonState(state, rect, dt, mx, my, phase, onPress)
	state = state or {
		scale = 1
	}

	if not rect then
		return state
	end

	local inside = phase == 0 and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h

	if inside and onPress then
		onPress()
	end

	local target = 1

	if state.pressed and phase == 0 then
		state.scale = state.scale + (0.9130434782608696 - state.scale) * math.min(1, dt * 20)
	elseif inside then
		state.scale = state.scale + (1.1304347826086958 - state.scale) * math.min(1, dt * 12)
	else
		state.scale = state.scale + (target - state.scale) * math.min(1, dt * 10)
	end

	if phase > 0 then
		state.pressed = false
	end

	return state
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

local function allyRowCount()
	local size = 32

	if ui and ui.battle and ui.battle.allySize32 and ui.battle.allySize32 > 0 then
		return math.max(1, math.floor(math.max(size, math.floor(ui.battle.allySize32 / size) * size) / size))
	end

	return 2
end

local function lerp(a, b, t)
	return a + (b - a) * clamp(t, 0, 1)
end

local function easeOutCubic(t)
	return 1 - (1 - clamp(t, 0, 1))^3
end

local function easeInOutCubic(t)
	if clamp(t, 0, 1) >= 0.5 then
		return 1 - (-2 * t + 2)^3 / 2
	end

	return 4 * t * t * t
end

-- 难度标题的进出场动画状态（两段式：先冲过头再回弹）
local difficultyTitleAnim = {
	state = "done",
	totalDur = 0.72,
	targetY = 25,
	startY = -80,
	y = -80,
	direction = "in",
	overshoot = 5,
	outDur = 0.48,
	t = 0
}

local function animYAt(anim, dt)
	if not anim or anim.state ~= "anim" then
		return anim and (anim.y or anim.targetY or 0) or 0, 1
	end

	anim.t = (anim.t or 0) + (dt or 0)

	local progress = math.min(1, anim.t / math.max(0.001, anim.totalDur or 0.9))
	local span = (anim.targetY or 0) - (anim.startY or 0) + (anim.overshoot or 0)

	if progress < 0.7 then
		anim.y = (anim.startY or 0) + span * (1 - math.pow(1 - progress / 0.7, 2))
	else
		local settle = (progress - 0.7) / 0.3

		anim.y = (anim.startY or 0) + span - (anim.overshoot or 0) * settle * settle * (3 - 2 * settle)
	end

	if progress >= 1 then
		anim.state = "idle"
		anim.y = anim.targetY or 0
	end

	return anim.y, clamp(progress * 1.35, 0, 1)
end

local function configureDifficultyTitleAnim(opts)
	opts = opts or {}
	difficultyTitleAnim.startY = tonumber(opts.startY) or -80
	difficultyTitleAnim.targetY = tonumber(opts.targetY) or 25
	difficultyTitleAnim.totalDur = tonumber(opts.totalDur) or 0.72
	difficultyTitleAnim.outDur = tonumber(opts.outDur) or 0.48
	difficultyTitleAnim.overshoot = tonumber(opts.overshoot) or 5
end

local function animDuration(anim)
	if not anim then
		return 0.72
	end

	if anim.direction == "out" then
		return math.max(0.001, anim.outDur or anim.totalDur or 0.48)
	end

	return math.max(0.001, anim.totalDur or 0.72)
end

local function animYForProgress(anim, progress)
	local startY = anim.startY or 0
	local overshoot = anim.overshoot or 0
	local span = (anim.targetY or 0) - startY + overshoot

	if progress < 0.7 then
		return startY + span * (1 - math.pow(1 - progress / 0.7, 2))
	end

	local settle = (progress - 0.7) / 0.3

	return startY + span - overshoot * settle * settle * (3 - 2 * settle)
end

local function animValueAt(anim, progress)
	progress = math.min(1, math.max(0, progress or 0))

	if anim.direction == "out" then
		local targetY = anim.targetY or 0
		local s = progress * progress * (3 - 2 * progress)

		return targetY + ((anim.startY or 0) - targetY) * s, 1 - s
	end

	return animYForProgress(anim, progress), clamp(progress * 1.35, 0, 1)
end

local function startDifficultyTitleIn(opts)
	configureDifficultyTitleAnim(opts)

	difficultyTitleAnim.direction = "in"
	difficultyTitleAnim.t = 0
	difficultyTitleAnim.state = "anim"
	difficultyTitleAnim.y = difficultyTitleAnim.startY
end

local function startDifficultyTitleOut(opts)
	configureDifficultyTitleAnim(opts)

	difficultyTitleAnim.direction = "out"
	difficultyTitleAnim.t = 0
	difficultyTitleAnim.state = "anim"
	difficultyTitleAnim.y = difficultyTitleAnim.targetY
end

local function stepAnim(anim, dt)
	if not anim then
		return 0, 0
	end

	if anim.state == "done" then
		return anim.y or anim.startY or 0, 0
	end

	if anim.state == "idle" then
		return anim.y or anim.targetY or 0, 1
	end

	if anim.state ~= "anim" then
		return anim.y or 0, 0
	end

	anim.t = (anim.t or 0) + (dt or 0)

	local progress = math.min(1, anim.t / animDuration(anim))
	local alpha

	anim.y, alpha = animValueAt(anim, progress)

	if progress >= 1 then
		if anim.direction ~= "out" then
			anim.state = "idle"
			anim.y = anim.targetY or 0
			alpha = 1
		else
			anim.state = "done"
			anim.y = anim.startY or 0
			alpha = 0
		end
	end

	return anim.y, alpha
end

local function animAlpha(anim)
	if not anim then
		return 0
	end

	if anim.state == "idle" then
		return 1
	end

	if anim.state == "done" then
		return 0
	end

	if anim.state ~= "anim" then
		return 0
	end

	local _, alpha = animValueAt(anim, math.min(1, (anim.t or 0) / animDuration(anim)))

	return alpha
end

local function isDiffTitleVisible(ss)
	if not ss or not ss.active then
		return false
	end

	if not stageTitleImgs[math.floor(tonumber(ss.selectedStage or 0) or 0)] then
		return false
	end

	return ss.diffActive or difficultyTitleAnim.state == "anim"
end

-- 在图片数据中以 (px, py) 为中心、radius 为半径采样，任一像素 alpha 超过阈值即命中
local function imagePixelHit(data, px, py, cx, cy, scale, radius, threshold)
	if not data then
		return false
	end

	if (tonumber(scale or 1) or 1) <= 0 then
		return false
	end

	radius = math.max(0, math.floor(tonumber(radius or 0) or 0))
	threshold = tonumber(threshold or 0.05) or 0.05

	local centerX = math.floor((px - cx) / scale)
	local centerY = math.floor((py - cy) / scale)
	local imgW = data:getWidth()
	local imgH = data:getHeight()

	for dy = -radius, radius do
		local y = centerY + dy

		if y >= 0 and y < imgH then
			for dx = -radius, radius do
				local x = centerX + dx

				if x >= 0 and x < imgW then
					local r, g, b, a = data:getPixel(x, y)

					if threshold < (a or 0) then
						return true
					end
				end
			end
		end
	end

	return false
end

local outlineShader = nil

-- 描边着色器（懒创建）：采样邻域 alpha，超阈值处输出描边色
local function getOutlineShader()
	if outlineShader then
		return outlineShader
	end

	outlineShader = love.graphics.newShader([[
                extern vec2 texelStep;      // texture coord offset equal to 1 screen pixel
                extern vec4 outlineColor;   // RGBA
                extern float threshold;     // alpha threshold
                extern float radiusPx;      // outline radius in px (1=1px)
                vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
                    float a0 = Texel(tex, tc).a;
                    if (a0 <= threshold){
                        vec2 s = texelStep;
                        float a1 = Texel(tex, tc + vec2( s.x, 0.0)).a;
                        float a2 = Texel(tex, tc + vec2(-s.x, 0.0)).a;
                        float a3 = Texel(tex, tc + vec2(0.0,  s.y)).a;
                        float a4 = Texel(tex, tc + vec2(0.0, -s.y)).a;
                        float a5 = Texel(tex, tc + vec2( s.x,  s.y)).a;
                        float a6 = Texel(tex, tc + vec2(-s.x, -s.y)).a;
                        float a7 = Texel(tex, tc + vec2( s.x, -s.y)).a;
                        float a8 = Texel(tex, tc + vec2(-s.x,  s.y)).a;
                        float neighbor = max(max(max(a1,a2),max(a3,a4)), max(max(a5,a6),max(a7,a8)));
                        if (radiusPx > 1.5){
                            vec2 t = s * 2.0;
                            float b1 = Texel(tex, tc + vec2( t.x, 0.0)).a;
                            float b2 = Texel(tex, tc + vec2(-t.x, 0.0)).a;
                            float b3 = Texel(tex, tc + vec2(0.0,  t.y)).a;
                            float b4 = Texel(tex, tc + vec2(0.0, -t.y)).a;
                            float b5 = Texel(tex, tc + vec2( t.x,  t.y)).a;
                            float b6 = Texel(tex, tc + vec2(-t.x, -t.y)).a;
                            float b7 = Texel(tex, tc + vec2( t.x, -t.y)).a;
                            float b8 = Texel(tex, tc + vec2(-t.x,  t.y)).a;
                            float neighbor2 = max(max(max(b1,b2),max(b3,b4)), max(max(b5,b6),max(b7,b8)));
                            neighbor = max(neighbor, neighbor2);
                            // The cells between those rays (1-2 and 2-1 away): without them the
                            // ring had a hole every other cell along a slanted edge.
                            float k1 = Texel(tex, tc + vec2( s.x,  t.y)).a;
                            float k2 = Texel(tex, tc + vec2(-s.x,  t.y)).a;
                            float k3 = Texel(tex, tc + vec2( s.x, -t.y)).a;
                            float k4 = Texel(tex, tc + vec2(-s.x, -t.y)).a;
                            float k5 = Texel(tex, tc + vec2( t.x,  s.y)).a;
                            float k6 = Texel(tex, tc + vec2(-t.x,  s.y)).a;
                            float k7 = Texel(tex, tc + vec2( t.x, -s.y)).a;
                            float k8 = Texel(tex, tc + vec2(-t.x, -s.y)).a;
                            neighbor = max(neighbor, max(max(max(k1,k2),max(k3,k4)), max(max(k5,k6),max(k7,k8))));
                        }
                        if (neighbor > threshold){ return outlineColor; }
                    }
                    return vec4(0.0);
                }
        ]])

	return outlineShader
end

M.stageSelect = {
	hoverGraceT = 0,
	pageTo = 1,
	phase = "idle",
	diffActive = false,
	pageSlideDur = 0.56,
	pageSlideT = 0,
	active = false,
	stagePage = 1,
	maxStages = 6,
	y = 0,
	saveSlotPressedProg = 0,
	saveSlotPressed = false,
	saveSlotHovered = false,
	pageSlideDir = 0,
	pageFrom = 1,
	saveSlotClickFeedback = 0,
	snapEps = 0.5,
	v = 0,
	targetY = 0,
	saveSlotHoverProg = 0,
	saveSlotAppearTimer = 0,
	saveSlotAppearProg = 0,
	diffV = 0,
	diffTargetY = 0,
	diffY = 0,
	pageArrow = {
		hovered = false,
		scale = 1
	},
	back = {
		alphaVel = 0,
		alpha = 0,
		pressed = false,
		scale = 0.9
	},
	runSaves = {}
}
M._menuFadeAlpha = 1
M._menuLogoOffsetY = 0
M._menuButtonsOffsetY = 0
M._stageSelectFlow = {
	active = false,
	t = 0,
	floatButtonsPx = 18,
	phase = "idle",
	floatLogoPx = 18,
	gapDur = 0.02,
	showDur = 0.22,
	hideDur = 0.3
}

-- 关卡卡片布局：以关卡窗图为基准边距，卡片居中排布（scale 恒为 1）
local function stageCardsLayout(uiArg, ss, winY)
	if not uiArg or not uiArg.virtual or not ss or not stageWindowImg or not stageCardImg then
		return nil
	end

	local cfg = uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.stageCards or nil

	if cfg and cfg.enabled == false then
		return nil
	end

	local winW = stageWindowImg:getWidth()
	local winH = stageWindowImg:getHeight()
	local virtualH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
	local alpha = clamp(((ss.y or 0) + virtualH) / math.max(1, virtualH), 0, 1)

	if alpha <= 0.001 then
		return nil
	end

	local uiScale = uiArg and uiArg.scale or 1
	local gap = math.floor((cfg and cfg.gapPx or 18) * uiScale + 0.5)
	local offsetX = math.floor((cfg and cfg.offsetX or 0) * uiScale + 0.5)
	local offsetY = math.floor((cfg and cfg.offsetY or 0) * uiScale + 0.5)
	local cardW = stageCardImg:getWidth()
	local cardH = stageCardImg:getHeight()
	local cols = 3
	local marginX = math.floor(math.min(64 * uiScale, winW * 0.12) + 0.5)
	local marginTop = math.floor(math.min(220 * uiScale, winH * 0.4) + 0.5)
	local marginBottom = math.floor(math.min(70 * uiScale, winH * 0.14) + 0.5)
	local scale = 1
	local x0 = math.floor(marginX + (math.max(1, winW - marginX * 2) - (cols * cardW * scale + (cols - 1) * gap)) * 0.5 + offsetX + 0.5)
	local y0 = math.floor(winY + marginTop + (math.max(1, winH - marginTop - marginBottom) - cardH * scale) * 0.5 + offsetY + 0.5)

	return {
		alpha = alpha,
		x0 = x0,
		y0 = y0,
		cardW = cardW,
		cardH = cardH,
		cols = cols,
		gap = gap,
		scale = scale
	}
end

local function stagePage(ss)
	return clamp(math.floor(tonumber(ss and ss.stagePage or 1) or 1), 1, 2)
end

local function stageIndexFor(ss, col)
	return (stagePage(ss) - 1) * 3 + (col or 1)
end

local function stageArtFor(stage)
	local idx = math.floor(tonumber(stage or 0) or 0)

	return stageImgs[idx], stageImgDatas[idx]
end

local function stageTitleDefFor(uiArg, stage)
	if not uiArg or not uiArg.stageSelectOverlay then
		return nil
	end

	if stage == 1 then
		return uiArg.stageSelectOverlay.stage1Title
	elseif stage == 2 then
		return uiArg.stageSelectOverlay.stage2Title
	elseif stage == 3 then
		return uiArg.stageSelectOverlay.stage3Title
	elseif stage == 4 then
		return uiArg.stageSelectOverlay.stage4Title
	end

	return {
		offsetX = 0,
		enabled = true,
		yPx = 194,
		offsetY = -4,
		scale = 1.15
	}
end

local function stageNameText(uiArg, stage)
	if not stageArtFor(stage) then -- 首个检查为单参调用，按 stageArtFor 还原
		return "???"
	end

	local lang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"
	local def = stageTitleDefFor(uiArg, stage)

	if def and def.text then
		return language.getText(def.text, lang)
	end

	if stage == 1 then
		return language.getText("menu_stage_1_title", lang)
	end

	local key = "menu_stage_name_" .. tostring(stage)
	local text = language.getText(key, lang)

	if text == key then
		text = "Stage " .. tostring(stage)
	end

	return text
end

-- 标题/翻页箭头布局：位于卡片行外侧，方向随页号
local function stageTitleLayout(uiArg, ss, layout)
	if not uiArg or not ss or not layout or not arrowImg or not stageTitleImg then
		return nil
	end

	local dir = stagePage(ss) == 1 and 1 or -1
	local cfg = uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.title or {}
	local spriteScale = tonumber(cfg.spriteScale or cfg.scale or 1) or 1
	local titleImgH = stageTitleImg:getHeight()
	local baseW, baseH = arrowImg:getDimensions()
	local scale = math.max(1, titleImgH * spriteScale * 1.15) / math.max(1, baseH)
	local titleW = baseW * scale
	local titleH = baseH * scale
	local offsetX = math.floor(0 * (uiArg and uiArg.scale or 1) + 0.5)
	local cx

	if dir == 1 then
		cx = layout.x0 + (layout.cols or 3) * layout.cardW * layout.scale + ((layout.cols or 3) - 1) * layout.gap + offsetX + titleW * 0.5
	else
		cx = layout.x0 - offsetX - titleW * 0.5
	end

	if stageWindowImg then
		cx = clamp(cx, titleW * 0.5 + 8, stageWindowImg:getWidth() - titleW * 0.5 - 8)
	end

	local cy = layout.y0 + layout.cardH * layout.scale * 0.5

	return {
		x = cx - titleW * 0.5,
		y = cy - titleH * 0.5,
		w = titleW,
		h = titleH,
		cx = cx,
		cy = cy,
		scale = scale,
		dir = dir
	}
end

local function pageSlideEase(ss)
	return 1 - clamp((ss.pageSlideT or 0) / math.max(0.001, tonumber(ss.pageSlideDur or 0.28) or 0.28), 0, 1)
end

local function pageSlideLayers(uiArg, ss, layout)
	if not uiArg or not ss or not layout then
		return {}
	end

	local slideW = math.min((uiArg.virtual and uiArg.virtual.W or 1280) * 0.42, layout.cardW * layout.scale * 1.65 + layout.gap + 36 * (uiArg and uiArg.scale or 1))
	local dir = tonumber(ss.pageSlideDir or 0) or 0

	if (ss.pageSlideT or 0) <= 0 or dir == 0 then
		return {
			{
				x = 0,
				alpha = 1,
				scale = 1,
				page = stagePage(ss)
			}
		}
	end

	local e = easeInOutCubic(pageSlideEase(ss))
	local layers = {
		{
			y = 0,
			page = ss.pageFrom or stagePage(ss),
			x = -dir * slideW * e,
			alpha = math.max(0, 1 - e * 1.8),
			scale = 1 - 0.035 * e
		},
		{
			y = 0,
			page = ss.pageTo or stagePage(ss),
			x = dir * slideW * (1 - e),
			alpha = clamp((e - 0.08) / 0.72, 0, 1),
			scale = 0.965 + 0.035 * e
		}
	}

	if (layers[1].page or 1) < 1 then
		table.remove(layers, 1)
	end

	if (layers[#layers].page or 1) < 1 then
		table.remove(layers, #layers)
	end

	return layers
end

local function pageSlideValue(ss)
	if not ss then
		return 1
	end

	if (ss.pageSlideT or 0) <= 0 or (ss.pageSlideDir or 0) == 0 then
		return stagePage(ss)
	end

	local from = tonumber(ss.pageFrom or stagePage(ss)) or 1

	return from + ((tonumber(ss.pageTo or stagePage(ss)) or from) - from) * easeInOutCubic(pageSlideEase(ss))
end

local function setStagePage(ss, page)
	if not ss then
		return
	end

	local cur = stagePage(ss)

	if clamp(math.floor(tonumber(page or cur) or cur), 1, 2) == cur then
		return
	end

	ss.pageFrom = cur
	ss.pageTo = page
	ss.stagePage = page
	ss.pageSlideDir = cur < page and 1 or -1
	ss.pageSlideT = ss.pageSlideDur or 0.28
	ss.hoveredIndex = nil
	ss.pressedIndex = nil
	ss.stageRects = nil
	ss.hoverGraceT = 0
end

-- 难度卡片布局：与关卡卡片同式，边距取难度选择配置
local function difficultyCardsLayout(uiArg, winY)
	if not uiArg or not uiArg.virtual or not stageWindowImg or not diffCardEasyImg then
		return nil
	end

	local uiScale = uiArg and uiArg.scale or 1
	local winW = stageWindowImg:getWidth()
	local winH = stageWindowImg:getHeight()
	local cardW = diffCardEasyImg:getWidth()
	local cardH = diffCardEasyImg:getHeight()
	local cols = 3
	local cfg = uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.difficultySelect or {}
	local gap = math.floor((cfg.gapPx or 18) * uiScale + 0.5)
	local offsetX = math.floor((cfg.offsetX or 0) * uiScale + 0.5)
	local offsetY = math.floor((cfg.offsetY or 0) * uiScale + 0.5)
	local marginX = math.floor(math.min(64 * uiScale, winW * 0.12) + 0.5)
	local marginTop = math.floor(math.min(220 * uiScale, winH * 0.4) + 0.5)
	local marginBottom = math.floor(math.min(70 * uiScale, winH * 0.14) + 0.5)
	local scale = tonumber(cfg.scale or 1) or 1
	local x0 = math.floor(marginX + (math.max(1, winW - marginX * 2) - (cols * cardW * scale + (cols - 1) * gap)) * 0.5 + offsetX + 0.5)
	local y0 = math.floor(winY + marginTop + (math.max(1, winH - marginTop - marginBottom) - cardH * scale) * 0.5 + offsetY + 0.5)

	return {
		x0 = x0,
		y0 = y0,
		cardW = cardW,
		cardH = cardH,
		cols = cols,
		gap = gap,
		scale = scale
	}
end

local function runSaveSlotLayout(uiArg)
	if not uiArg or not uiArg.virtual or not saveSlotImg then
		return nil
	end

	local cfg = uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.runSaveSlot or {}
	local scale = math.max(0.5, tonumber(cfg.scale or 1.5) or 1.5)
	local imgW, imgH = saveSlotImg:getDimensions()

	return {
		x = math.floor(((uiArg.virtual.W or 1280) - imgW * scale) * 0.5 + (tonumber(cfg.offsetX or 0) or 0) + 0.5),
		y = math.floor((uiArg.virtual.H or 720) - imgH * scale - (tonumber(cfg.bottomMargin or 42) or 42) + (tonumber(cfg.offsetY or 0) or 0) + 0.5),
		w = imgW * scale,
		h = imgH * scale,
		scale = scale
	}
end

-- 关卡卡片命中：优先像素级（卡面图/关卡图），无图数据时退回矩形
local function hitTestStageCards(uiArg, ss, mx, my)
	if not uiArg or not ss or not ss.active then
		return nil
	end

	local layout = stageCardsLayout(uiArg, ss, math.floor((ss.y or 0) + 0.5))

	if not layout then
		return nil
	end

	for i = 1, layout.cols or 3 do
		local cardX = layout.x0 + (i - 1) * (layout.cardW * layout.scale + layout.gap)
		local cardY = layout.y0
		local img, data = stageArtFor(stageIndexFor(ss, i))
		local artX, artY = nil, nil

		if img then
			artX = math.floor(cardX + (layout.cardW * layout.scale - img:getWidth() * layout.scale) * 0.5 + 0.5)
			artY = math.floor(cardY + (layout.cardH * layout.scale - img:getHeight() * layout.scale) * 0.5 + 0.5)
		end

		local cardData = (i == 1 and stageCardData) or stageCardAltData

		if cardData then
			if imagePixelHit(cardData, mx, my, cardX, cardY, layout.scale, 3, 0.05) then
				return i
			end

			if data and artX and artY and imagePixelHit(data, mx, my, artX, artY, layout.scale, 3, 0.05) then
				return i
			end
		elseif cardX <= mx and mx <= cardX + layout.cardW * layout.scale and cardY <= my and my <= cardY + layout.cardH * layout.scale then
			return i
		end
	end

	return nil
end

local function openStageSelect(uiArg, opts)
	if not uiArg or not uiArg.virtual then
		return
	end

	local ss = M.stageSelect

	ss.active = true
	ss.phase = "enter"
	ss.selectedStage = nil
	ss.stageRects = nil
	ss.pressedIndex = nil
	ss.hoveredIndex = nil
	ss.hoverProg = nil
	ss.pressedProg = nil
	ss.clickFeedbacks = nil
	ss.shakeFeedbacks = nil
	ss.hoverGraceT = 0
	ss.stagePage = 1
	ss.pagePressed = nil
	ss.pageSlideT = 0
	ss.pageSlideDir = 0
	ss.pageFrom = 1
	ss.pageTo = 1
	ss.pageArrow = ss.pageArrow or {
		hovered = false,
		scale = 1
	}
	ss.pageArrow.rect = nil
	ss.pageArrow.hovered = false
	ss.pageArrow.scale = 1
	ss.diffActive = false
	ss.machineActive = false
	ss.machineClosing = false
	ss.endless = opts and opts.endless == true or ss.pendingEndless == true
	ss.pendingEndless = nil

	require("src.ui.flow").machine_select.reset()

	ss.diffY = uiArg.virtual.H
	ss.diffTargetY = uiArg.virtual.H
	ss.diffV = 0
	ss.diffAppearT = 0
	ss.diffAppearProg = {
		0,
		0,
		0
	}
	ss.saveSlotAppearTimer = 0
	ss.saveSlotAppearProg = 0
	ss.saveSlotRect = nil
	ss.saveSlotHovered = false
	ss.saveSlotPressed = false
	ss.saveSlotHoverProg = 0
	ss.saveSlotPressedProg = 0
	ss.saveSlotClickFeedback = 0

	if ss.back then
		ss.back.pressed = false
		ss.back.scale = 0.9
		ss.back.rect = nil
	end

	ss.y = -uiArg.virtual.H
	ss.targetY = 0
	ss.v = 0
	ss._dropSfxT = 0.2
	ss._dropSfxPlayed = false
	ss.titleAlpha = nil

	if opts and opts.fromMode then
		ss.y = 0
		ss._dropSfxT = nil
		ss.pageFrom = 0
		ss.pageTo = 1
		ss.pageSlideDir = 1
		ss.pageSlideT = ss.pageSlideDur or 0.28
		ss.titleAlpha = 0

		if ss.back then
			ss.back.alpha = 1
			ss.back.scale = 0.9
		end
	end
end

local function closeStageSelect(uiArg)
	if not uiArg or not uiArg.virtual then
		return
	end

	if not M.stageSelect or not M.stageSelect.active then
		return
	end

	local ss = M.stageSelect

	if ss.machineActive then
		if require("src.ui.flow").machine_select.closePicker() then
			return
		end

		if M._closeMachineSelect() and clickSfx then
			if clickSfx:isPlaying() then
				clickSfx:stop()
			end

			clickSfx:play()
		end

		return
	end

	if ss.diffActive then
		if stageTitleImgs[math.floor(tonumber(ss.selectedStage or 0) or 0)] then
			startDifficultyTitleOut(uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.difficultyTitle or nil)
		end

		ss.diffActive = false
		ss.diffTargetY = uiArg.virtual.H
		ss.diffClosing = true

		if clickSfx then
			if clickSfx:isPlaying() then
				clickSfx:stop()
			end

			clickSfx:play()
		end

		return
	end

	if ss.phase == "tomode" then
		return
	end

	if require("src.ui.flow").mode_select.isParked() and require("src.ui.flow").mode_select.look() == "B" then
		ss.phase = "tomode"
		ss.pageFrom = stagePage(ss)
		ss.pageTo = 0
		ss.pageSlideDir = -1
		ss.pageSlideT = ss.pageSlideDur or 0.28
		ss.titleAlpha = ss.titleAlpha or 1
		ss.pressedIndex = nil
		ss.stageRects = nil
		ss.hoveredIndex = nil
		ss.hoverGraceT = 0

		if ss.back then
			ss.back.pressed = false
		end

		require("src.ui.flow").mode_select.resume()

		return
	end

	ss.phase = "leave"
	ss.targetY = -uiArg.virtual.H

	playWoodDropUp()

	ss.pressedIndex = nil
	ss.stageRects = nil
	ss.hoveredIndex = nil
	ss.hoverProg = nil
	ss.hoverGraceT = 0

	if ss.back then
		ss.back.pressed = false
	end
end

local function beginStageFlow()
	if not M._stageSelectFlow then
		return
	end

	if M.stageSelect and M.stageSelect.active then
		return
	end

	local flow = M._stageSelectFlow

	flow.active = true
	flow.phase = "hide"
	flow.t = 0
	M.inputCooldown = math.max(M.inputCooldown or 0, 0.25)
	M._menuFadeAlpha = 1
	M._menuLogoOffsetY = 0
	M._menuButtonsOffsetY = 0
end

local function beginCollectionFlow()
	if not M._stageSelectFlow or M._stageSelectFlow.active or M.collection.isOpen() then
		return
	end

	local flow = M._stageSelectFlow

	flow.active = true
	flow.phase = "hide"
	flow.t = 0
	flow.target = "collection"
	M.inputCooldown = math.max(M.inputCooldown or 0, 0.25)
	M._menuFadeAlpha = 1
	M._menuLogoOffsetY = 0
	M._menuButtonsOffsetY = 0
end

-- 给图鉴/成就等子界面用的宿主回调（点击/悬停音效与存档可见性通知）
local function makeUiHost()
	local function playSfx(src)
		if not src then
			return
		end

		if src:isPlaying() then
			src:stop()
		end

		src:play()
	end

	return {
		click = function()
			playSfx(clickSfx)
		end,
		hover = function()
			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				playSfx(hoverSfx)
			end
		end,
		changed = function()
			if _G.__slotSaveCodexVisibility then
				_G.__slotSaveCodexVisibility()
			end
		end
	}
end

-- 主菜单 Logo 动画状态（菜单打开时从 -100 滑入到 0）
local logoAnim = {
	totalDur = 0.9,
	targetY = 0,
	startY = -100,
	y = -100,
	state = "anim",
	overshoot = 8,
	t = 0
}

-- 懒加载全部主菜单美术/音频资源（首次 update 时触发，只跑一次）
local function ensureAssetsLoaded()
	if assetsLoaded then
		return
	end

	local ok, img = pcall(love.graphics.newImage, "src/sprites/mainmenu/logo.png")

	if ok then
		img:setFilter("nearest", "nearest")

		logoImg = img
	end

	local function loadFirstImage(paths)
		local okPath, loaded = false, nil

		for _, path in ipairs(paths) do
			okPath, loaded = pcall(love.graphics.newImage, path)

			if okPath and loaded then
				break
			end
		end

		if okPath and loaded then
			loaded:setFilter("nearest", "nearest")
		end

		return okPath and loaded or nil
	end

	upgradeIcon = loadFirstImage({
		"src/sprites/icons/menu/upgrade.png",
		"sprites/icons/menu/upgrade.png"
	})
	discordIcon = loadFirstImage({
		"src/sprites/icons/menu/discord.png",
		"sprites/icons/menu/discord.png"
	})
	collectionIcon = loadFirstImage({
		"src/sprites/icons/menu/collection.png",
		"sprites/icons/menu/collection.png"
	})

	local function loadFirstImageIfExists(paths)
		local okPath, loaded = false, nil

		for _, path in ipairs(paths) do
			if love.filesystem.getInfo(path, "file") then
				okPath, loaded = pcall(love.graphics.newImage, path)

				if okPath and loaded then
					break
				end
			end
		end

		if okPath and loaded then
			loaded:setFilter("nearest", "nearest")
		end

		return okPath and loaded or nil
	end

	collectionOpenIcon = loadFirstImageIfExists({
		"src/sprites/icons/menu/collectionopen.png",
		"sprites/icons/menu/collectionopen.png"
	})
	achievementIcon = loadFirstImage({
		"src/sprites/icons/menu/achievement.png",
		"sprites/icons/menu/achievement.png"
	})
	achievementOpenIcon = loadFirstImageIfExists({
		"src/sprites/icons/menu/achievementopen.png",
		"sprites/icons/menu/achievementopen.png"
	})

	ok, img = pcall(love.graphics.newImage, "src/sprites/icons/menu/originite.png")

	if ok then
		img:setFilter("nearest", "nearest")

		originiteIcon = img
	end

	local okBtn, btnImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/menubutton.png")

	if okBtn then
		btnImg:setFilter("nearest", "nearest")

		menuButtonImg = btnImg
	end

	local okData, btnData = pcall(love.image.newImageData, "src/sprites/mainmenu/menubutton.png")

	if okData then
		menuButtonData = btnData
	end

	local function loadButton(paths)
		local okImg, loadedImg = false, nil

		for _, path in ipairs(paths) do
			okImg, loadedImg = pcall(love.graphics.newImage, path)

			if okImg and loadedImg then
				break
			end
		end

		if okImg and loadedImg then
			loadedImg:setFilter("nearest", "nearest")
		end

		local okDat, loadedData = false, nil

		for _, path in ipairs(paths) do
			okDat, loadedData = pcall(love.image.newImageData, path)

			if okDat and loadedData then
				break
			end
		end

		return okImg and loadedImg or nil, okDat and loadedData or nil
	end

	playButtonImg, playButtonData = loadButton({
		"src/sprites/mainmenu/playbutton.png",
		"sprites/mainmenu/playbutton.png"
	})
	optionButtonImg, optionButtonData = loadButton({
		"src/sprites/mainmenu/optionbutton.png",
		"sprites/mainmenu/optionbutton.png"
	})
	quitButtonImg, quitButtonData = loadButton({
		"src/sprites/mainmenu/quitbutton.png",
		"sprites/mainmenu/quitbutton.png"
	})

	local okBg, bgImg = false, nil

	for _, path in ipairs({
		"src/sprites/mainmenu/menubuttonbackground.png",
		"sprites/mainmenu/menubuttonbackground.png"
	}) do
		local okTry

		okTry, bgImg = pcall(love.graphics.newImage, path)

		if okTry then
			okBg = okTry

			break
		end
	end

	if okBg and bgImg then
		bgImg:setFilter("nearest", "nearest")

		menuButtonBgImg = bgImg
	end

	if not hoverSfx then
		local src = assets and assets.audio and assets.audio.buttonHover

		if not src then
			local okSrc, loadedSrc = pcall(love.audio.newSource, "src/audio/ui/buttonhover1.wav", "static")

			if not okSrc then
				okSrc, loadedSrc = pcall(love.audio.newSource, "audio/ui/buttonhover1.wav", "static")
			end

			if okSrc and loadedSrc then
				src = loadedSrc
			end
		end

		if src then
			local volume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1

			if src.setVolume then
				src:setVolume(volume * 1.6)
			end

			hoverSfx = src
		end
	end

	if not clickSfx then
		local src = assets and assets.audio and assets.audio.buttonClick

		if not src then
			local okSrc, loadedSrc = pcall(love.audio.newSource, "src/audio/ui/buttonclick1.wav", "static")

			if not okSrc then
				okSrc, loadedSrc = pcall(love.audio.newSource, "audio/ui/buttonclick1.wav", "static")
			end

			if okSrc and loadedSrc then
				src = loadedSrc
			end
		end

		if src then
			local volume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1

			if src.setVolume then
				src:setVolume(volume * 1.6)
			end

			clickSfx = src
		end
	end

	if not heavyHitSfx then
		local okSrc, loadedSrc = pcall(love.audio.newSource, "src/audio/ui/risingheavyhit.wav", "static")

		if not okSrc then
			okSrc, loadedSrc = pcall(love.audio.newSource, "audio/ui/risingheavyhit.wav", "static")
		end

		if okSrc and loadedSrc then
			local volume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1

			if loadedSrc.setVolume then
				loadedSrc:setVolume(volume * 1.8)
			end

			heavyHitSfx = loadedSrc
		end
	end

	local okWin, winImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagewindow.png")

	if okWin then
		winImg:setFilter("nearest", "nearest")

		stageWindowImg = winImg
	end

	local okRope, ropeImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagewindowrope.png")

	if okRope then
		ropeImg:setFilter("nearest", "nearest")

		stageWindowRopeImg = ropeImg
	end

	local okTitleBg, titleBgImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/titlebackground.png")

	if okTitleBg then
		titleBgImg:setFilter("nearest", "nearest")

		titleBackgroundImg = titleBgImg
	end

	for i = 1, 6 do
		local okTitle, titleImg = pcall(love.graphics.newImage, string.format("src/sprites/mainmenu/stage%dtitle.png", i))

		if okTitle and titleImg then
			titleImg:setFilter("nearest", "nearest")

			stageTitleImgs[i] = titleImg
		end
	end

	if not stageTitleImgs[4] then
		local okTitle4, title4Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage4title.png")

		if okTitle4 and title4Img then
			title4Img:setFilter("nearest", "nearest")

			stageTitleImgs[4] = title4Img
		end
	end

	stageTitleImg = loadFirstImage({
		"src/sprites/mainmenu/stagetitle.png",
		"sprites/mainmenu/stagetitle.png"
	})

	local okArrow, arrowLoaded = pcall(love.graphics.newImage, "src/sprites/mainmenu/arrow.png")

	if okArrow and arrowLoaded then
		arrowLoaded:setFilter("nearest", "nearest")

		arrowImg = arrowLoaded
	end

	local okBack, backImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/backbutton.png")

	if okBack then
		backImg:setFilter("nearest", "nearest")

		backButtonImg = backImg
	end

	local function loadMedal(path)
		local okMedal, medalImg = pcall(love.graphics.newImage, path)

		if okMedal and medalImg then
			medalImg:setFilter("nearest", "nearest")

			return medalImg
		end

		return nil
	end

	bronzeMedalImg = loadMedal("src/sprites/icons/menu/bronzemedal.png")
	silverMedalImg = loadMedal("src/sprites/icons/menu/silvermedal.png")
	goldMedalImg = loadMedal("src/sprites/icons/menu/goldmedal.png")

	local okCard, cardImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagecard.png")

	if okCard then
		cardImg:setFilter("nearest", "nearest")

		stageCardImg = cardImg
		stageCardAltImg = cardImg
	end

	local okStage1, stage1Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage1.png")

	if okStage1 then
		stage1Img:setFilter("nearest", "nearest")

		stageImgs[1] = stage1Img
	end

	local okStage2, stage2Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage2.png")

	if okStage2 then
		stage2Img:setFilter("nearest", "nearest")

		stageImgs[2] = stage2Img
	end

	local okStage3, stage3Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage3.png")

	if okStage3 then
		stage3Img:setFilter("nearest", "nearest")

		stageImgs[3] = stage3Img
	end

	local okStage4, stage4Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage4.png")

	if okStage4 then
		stage4Img:setFilter("nearest", "nearest")

		stageImgs[4] = stage4Img
	end

	local okStage5, stage5Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage5.png")

	if okStage5 then
		stage5Img:setFilter("nearest", "nearest")

		stageImgs[5] = stage5Img
	end

	local okStage6, stage6Img = pcall(love.graphics.newImage, "src/sprites/mainmenu/stage6.png")

	if okStage6 then
		stage6Img:setFilter("nearest", "nearest")

		stageImgs[6] = stage6Img
	end

	local okCardData, cardData = pcall(love.image.newImageData, "src/sprites/mainmenu/stagecard.png")

	if okCardData then
		stageCardData = cardData
		stageCardAltData = cardData
	end

	local okStageData1, stageData1 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage1.png")

	if okStageData1 then
		stageImgDatas[1] = stageData1
	end

	local okStageData2, stageData2 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage2.png")

	if okStageData2 then
		stageImgDatas[2] = stageData2
	end

	local okStageData3, stageData3 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage3.png")

	if okStageData3 then
		stageImgDatas[3] = stageData3
	end

	local okStageData4, stageData4 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage4.png")

	if okStageData4 then
		stageImgDatas[4] = stageData4
	end

	local okStageData5, stageData5 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage5.png")

	if okStageData5 then
		stageImgDatas[5] = stageData5
	end

	local okStageData6, stageData6 = pcall(love.image.newImageData, "src/sprites/mainmenu/stage6.png")

	if okStageData6 then
		stageImgDatas[6] = stageData6
	end

	local okEasy, easyImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagecard_easy.png")

	if okEasy then
		easyImg:setFilter("nearest", "nearest")

		diffCardEasyImg = easyImg
	end

	local okNormal, normalImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagecard_normal.png")

	if okNormal then
		normalImg:setFilter("nearest", "nearest")

		diffCardNormalImg = normalImg
	end

	local okHard, hardImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagecard_hard.png")

	if okHard then
		hardImg:setFilter("nearest", "nearest")

		diffCardHardImg = hardImg
	end

	local okLock, lockImg = pcall(love.graphics.newImage, "src/sprites/icons/stoneicon/000lock.png")

	if okLock then
		lockImg:setFilter("nearest", "nearest")

		difficultyLockImg = lockImg
	end

	local okLockAnim, lockAnimImg = pcall(love.graphics.newImage, "src/sprites/icons/stoneicon/000lockanimation.png")

	if okLockAnim then
		lockAnimImg:setFilter("nearest", "nearest")

		difficultyLockAnimImg = lockAnimImg
		difficultyLockAnimQuads = {}

		local lockW, lockH = lockAnimImg:getDimensions()

		for i = 1, 4 do
			difficultyLockAnimQuads[i] = love.graphics.newQuad((i - 1) * 16, 0, 16, 16, lockW, lockH)
		end
	end

	local okEasyData, easyData = pcall(love.image.newImageData, "src/sprites/mainmenu/stagecard_easy.png")

	if okEasyData then
		diffCardEasyData = easyData
	end

	local okNormalData, normalData = pcall(love.image.newImageData, "src/sprites/mainmenu/stagecard_normal.png")

	if okNormalData then
		diffCardNormalData = normalData
	end

	local okHardData, hardData = pcall(love.image.newImageData, "src/sprites/mainmenu/stagecard_hard.png")

	if okHardData then
		diffCardHardData = hardData
	end

	local okEndless, endlessImg = pcall(love.graphics.newImage, "src/sprites/mainmenu/stagecard_endless.png")

	if okEndless then
		endlessImg:setFilter("nearest", "nearest")
	end

	local okEndlessData, endlessData = pcall(love.image.newImageData, "src/sprites/mainmenu/stagecard_endless.png")

	M._endlessCard = {
		img = okEndless and endlessImg or nil,
		data = okEndlessData and endlessData or nil
	}

	local okSave, saveImg = pcall(love.graphics.newImage, "src/sprites/background/button/saveslot.png")

	if okSave and saveImg then
		saveImg:setFilter("nearest", "nearest")

		saveSlotImg = saveImg
	end

	local okSaveTitle, saveTitleImg = pcall(love.graphics.newImage, "src/sprites/background/button/savedatatitle.png")

	if okSaveTitle and saveTitleImg then
		saveTitleImg:setFilter("nearest", "nearest")

		saveDataTitleImg = saveTitleImg
	end

	M.reloadFonts()

	local bgCfg = ui and ui.mainMenuBackground or {}
	local layer1Speed = tonumber(bgCfg.mainlayers1ScrollSpeed)

	if layer1Speed == nil then
		layer1Speed = 18
	end

	local layer2Speed = tonumber(bgCfg.mainlayers2ScrollSpeed)

	if layer2Speed == nil then
		layer2Speed = layer1Speed
	end

	local layerIndex = 1
	local okLayer1, layer1Img = false, nil

	for _, path in ipairs({
		"src/sprites/mainmenu/mainbackground/mainlayers1.png",
		"sprites/mainmenu/mainbackground/mainlayers1.png"
	}) do
		okLayer1, layer1Img = pcall(love.graphics.newImage, path)

		if okLayer1 and layer1Img then
			break
		end
	end

	if okLayer1 and layer1Img then
		layer1Img:setFilter("nearest", "nearest")
		table.insert(bgLayers, layerIndex, {
			compositeW = 519,
			compositeH = 286,
			x = 0,
			scrollMatchComposite = true,
			img = layer1Img,
			speed = layer1Speed
		})

		layerIndex = layerIndex + 1
	end

	local okLayer2, layer2Img = false, nil

	for _, path in ipairs({
		"src/sprites/mainmenu/mainbackground/mainlayers2.png",
		"sprites/mainmenu/mainbackground/mainlayers2.png"
	}) do
		okLayer2, layer2Img = pcall(love.graphics.newImage, path)

		if okLayer2 and layer2Img then
			break
		end
	end

	if okLayer2 and layer2Img then
		layer2Img:setFilter("nearest", "nearest")
		table.insert(bgLayers, layerIndex, {
			compositeW = 519,
			compositeH = 286,
			x = 0,
			scrollMatchComposite = true,
			img = layer2Img,
			speed = layer2Speed
		})
	end

	local unitsFrameW = 353
	local goblinsFrameW = 166
	local compositeW = unitsFrameW + goblinsFrameW
	local compositeH = 286
	local sheetFrames = 9
	local sheetCfg = ui and ui.mainMenuBackground or {}
	local unitsFrameDur = tonumber(sheetCfg.unitsFrameDur) or 0.26
	local goblinsFrameDur = tonumber(sheetCfg.goblinsFrameDur) or 0.15

	local function loadSheet(paths)
		local okSheet, sheetImg = false, nil

		for _, path in ipairs(paths) do
			okSheet, sheetImg = pcall(love.graphics.newImage, path)

			if okSheet and sheetImg then
				break
			end
		end

		return okSheet and sheetImg or nil
	end

	local function addSheetLayer(sheetImg, opts)
		sheetImg:setFilter("nearest", "nearest")

		local sheetW, sheetH = sheetImg:getDimensions()
		local quads = {}

		for i = 1, sheetFrames do
			quads[i] = love.graphics.newQuad((i - 1) * opts.frameW, 0, opts.frameW, opts.frameH, sheetW, sheetH)
		end

		table.insert(bgLayers, {
			speed = 0,
			splitComposite = true,
			sheetAnim = true,
			fullscreenCover = false,
			x = 0,
			frameIndex = 1,
			animT = 0,
			img = sheetImg,
			compositeW = compositeW,
			compositeH = compositeH,
			offsetXInComposite = opts.offsetXInComposite,
			quads = quads,
			frameW = opts.frameW,
			frameH = opts.frameH,
			frameCount = sheetFrames,
			frameDur = opts.frameDur
		})
	end

	local unitsImg = loadSheet({
		"src/sprites/mainmenu/mainbackground/units-sheet.png",
		"sprites/mainmenu/mainbackground/units-sheet.png"
	})
	local goblinsImg = loadSheet({
		"src/sprites/mainmenu/mainbackground/goblins-sheet.png",
		"sprites/mainmenu/mainbackground/goblins-sheet.png"
	})

	if unitsImg and goblinsImg then
		addSheetLayer(unitsImg, {
			offsetXInComposite = 0,
			frameW = unitsFrameW,
			frameH = compositeH,
			frameDur = unitsFrameDur
		})
		addSheetLayer(goblinsImg, {
			frameW = goblinsFrameW,
			frameH = compositeH,
			offsetXInComposite = unitsFrameW,
			frameDur = goblinsFrameDur
		})
	else
		local fallbackW = 519
		local fallbackH = 286
		local fallbackDur = 0.17
		local okFallback, fallbackImg = false, nil

		for _, path in ipairs({
			"src/sprites/mainmenu/mainbackground/main-sheet.png",
			"sprites/mainmenu/mainbackground/main-sheet.png"
		}) do
			okFallback, fallbackImg = pcall(love.graphics.newImage, path)

			if okFallback then
				break
			end
		end

		if not okFallback or not fallbackImg then
			print("Failed to load main menu background (units+goblins or main-sheet fallback)")
		else
			fallbackImg:setFilter("nearest", "nearest")

			local fbW, fbH = fallbackImg:getDimensions()
			local quads = {}

			for i = 1, sheetFrames do
				quads[i] = love.graphics.newQuad((i - 1) * fallbackW, 0, fallbackW, fallbackH, fbW, fbH)
			end

			table.insert(bgLayers, {
				x = 0,
				animT = 0,
				frameIndex = 1,
				speed = 0,
				sheetAnim = true,
				fullscreenCover = true,
				img = fallbackImg,
				quads = quads,
				frameW = fallbackW,
				frameH = fallbackH,
				frameCount = sheetFrames,
				frameDur = fallbackDur
			})
		end
	end

	for i = 1, particleCount do
		local glow = love.math.random() < 0.42

		table.insert(bgParticles, {
			x = love.math.random(0, 1280),
			y = love.math.random(0, 720),
			glow = glow,
			phase = love.math.random() * math.pi * 2,
			speedX = (glow and love.math.random(-35, 35) or love.math.random(-50, 50)) / 10,
			speedY = (glow and love.math.random(-15, 15) or love.math.random(-20, 20)) / 10,
			alpha = love.math.random() * 0.45 + (glow and 0.35 or 0.22),
			t = love.math.random() * 100
		})
	end

	local okCloud, cloudLoaded = pcall(love.graphics.newShader, cloudShaderSrc)

	if okCloud then
		cloudShader = cloudLoaded
	end

	local okSilhouette, silhouetteLoaded = pcall(love.graphics.newShader, silhouetteShaderSrc)

	if okSilhouette then
		silhouetteShader = silhouetteLoaded
	end

	local okFlash, flashLoaded = pcall(love.graphics.newShader, flashShaderSrc)

	if okFlash then
		flashShader = flashLoaded
	end

	assetsLoaded = true
end

function M.padStagePage(dir)
	local ss = M.stageSelect

	if not ss or not ss.active or ss.diffActive or ss.phase == "leave" then
		return false
	end

	if (ss.pageSlideT or 0) > 0 or not ss.pageArrow or not ss.pageArrow.rect then
		return false
	end

	local cur = stagePage(ss)
	local target = clamp(cur + (dir or 0), 1, 2)

	if target == cur then
		return false
	end

	if clickSfx then
		if clickSfx:isPlaying() then
			clickSfx:stop()
		end

		clickSfx:play()
	end

	setStagePage(ss, target)

	return true
end

function M.refreshCollectionLock()
	local demoFn = rawget(_G, "isDemoMode")
	local isDemo = type(demoFn) ~= "function" or not not demoFn()
	local upgrade = package.loaded["src.ui.upgrade"]

	M.collectionNeedsUpgrade = not isDemo and type(upgrade) == "table" and upgrade.isCodexUnlocked ~= nil and not upgrade.isCodexUnlocked()
	M.collectionLocked = isDemo or M.collectionNeedsUpgrade

	return M.collectionLocked
end

function M.refreshAchievementLock()
	local demoFn = rawget(_G, "isDemoMode")

	M.achievementLocked = type(demoFn) ~= "function" or not not demoFn()

	return M.achievementLocked
end

function M.isCollectionOpen()
	return M.collection.isOpen()
end

function M.closeCollection()
	M.collection.close()
end

function M.collectionKeypressed(key)
	if not M.collection.isOpen() then
		return false
	end

	return M.collection.keypressed(key)
end

function M.collectionWheel(x, y)
	if not M.collection.isOpen() then
		return false
	end

	return M.collection.wheelmoved(x, y)
end

function M.isCollectionAvailable()
	return not M.refreshCollectionLock()
end

function M.openCollectionInGame()
	if M.collection.isOpen() or M.refreshCollectionLock() then
		return false
	end

	M.collection.open(ui, assets, makeUiHost())

	return true
end

function M.closeStageSelect(uiArg)
	closeStageSelect(uiArg or ui)
end

function M._machineHost()
	local function playSfx(src)
		if not src then
			return
		end

		if src:isPlaying() then
			src:stop()
		end

		src:play()
	end

	return {
		click = function()
			playSfx(clickSfx)
		end,
		hover = function()
			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				playSfx(hoverSfx)
			end
		end,
		locked = function()
			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				playSfx(clickSfx) -- [?]
			end
		end,
		originite = function()
			return M.getOriginiteAmount()
		end,
		endless = M.isEndlessWindow and M.isEndlessWindow() == true or false
	}
end

function M.isTutorialRun(stage, difficulty)
	return tonumber(stage) == 1 and tonumber(difficulty) == 1 and (not ui or not ui.menuSettings or ui.menuSettings.tutorialEnabled ~= false)
end

function M._openMachineSelect(ss, stage, difficulty)
	if M.isTutorialRun(stage, difficulty) then
		return false
	end

	if not require("src.ui.flow").machine_select.opens() then
		return false
	end

	ss.machineActive = true
	ss.machineClosing = false
	ss.machineDifficulty = difficulty
	ss.machineStage = stage
	ss.diffActive = false
	ss.diffPressedIdx = nil

	if stageTitleImgs[math.floor(tonumber(ss.selectedStage or 0) or 0)] then
		startDifficultyTitleOut(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or nil)
	end

	return true
end

function M.openRunPrep(stage, difficulty, endlessFlag)
	if not ui or not ui.virtual then
		return false
	end

	M.resetMenuState(ui)
	openStageSelect(ui, {
		endless = endlessFlag == true
	})

	local ss = M.stageSelect
	local flow = M._stageSelectFlow
	local uiScale = ui.scale or 1

	M._menuFadeAlpha = 0
	M._menuLogoOffsetY = -(flow.floatLogoPx or 18) * uiScale
	M._menuButtonsOffsetY = (flow.floatButtonsPx or 18) * uiScale

	local stageIdx = math.max(1, math.floor(tonumber(stage) or 1))
	local page = clamp(math.floor((stageIdx - 1) / 3) + 1, 1, 2)

	ss.pageSlideDir = 0
	ss.pageSlideT = 0
	ss.pageTo = page
	ss.pageFrom = page
	ss.stagePage = page
	ss.selectedStage = stageIdx
	ss._dropSfxT = nil
	ss.targetY = -ui.virtual.H
	ss.y = -ui.virtual.H
	ss.diffClosing = false
	ss.diffTargetY = 0
	ss.diffY = 0
	ss.diffAppearProg = {
		0,
		0,
		0
	}
	ss.diffTimers = {
		0,
		0,
		0
	}

	if not M._openMachineSelect(ss, stageIdx, difficulty) then
		M.resetMenuState(ui)

		return false
	end

	difficultyTitleAnim.state = "done"

	return true
end

function M._closeMachineSelect()
	local ss = M.stageSelect

	if not ss or not ss.machineActive then
		return false
	end

	if ss.machineClosing then
		return true
	end

	local function finishClose()
		ss.machineActive = false
		ss.machineClosing = false
		ss.diffActive = true

		if stageTitleImgs[math.floor(tonumber(ss.selectedStage or 0) or 0)] then
			startDifficultyTitleIn(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or nil)
		end
	end

	local machineSelect = require("src.ui.flow").machine_select

	if machineSelect.isActive() then
		ss.machineClosing = true
		machineSelect.close(finishClose)
	else
		finishClose()
	end

	return true
end

function M._updateMachineSelect(dt, mx, my)
	local ss = M.stageSelect

	if not ss or not ss.active then
		return nil
	end

	local machineSelect = require("src.ui.flow").machine_select

	if not ss.machineActive then
		if machineSelect.isActive() then
			machineSelect.update(dt, -10000, -10000, ui)
		end

		return nil
	end

	if not machineSelect.isActive() then
		if ss.machineClosing then
			return nil
		end

		if (ss.diffAppearProg and ss.diffAppearProg[1] or 0) <= 0.01 and (tonumber(ss.saveSlotAppearProg or 0) or 0) <= 0.01 then
			machineSelect.open(ss.machineStage, ss.machineDifficulty, M._machineHost())
		end

		return nil
	end

	local result = machineSelect.update(dt, mx, my, ui)

	if result and ss.newStages then
		ss.newStages[result.stage] = nil
	end

	if result then
		result.endless = M.isEndlessWindow() or nil
	end

	return result
end

function M.isMachineSelectOpen()
	return (M.stageSelect and M.stageSelect.active and M.stageSelect.machineActive) == true
end

function M._ms()
	return require("src.ui.flow").mode_select
end

function M._modeHost()
	local function playSfx(src)
		if not src then
			return
		end

		if src:isPlaying() then
			src:stop()
		end

		src:play()
	end

	return {
		click = function()
			playSfx(clickSfx)
		end,
		hover = function()
			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				playSfx(hoverSfx)
			end
		end,
		drop = playWoodDrop,
		up = playWoodDropUp,
		font = function()
			return fontMain
		end,
		lockedShader = function()
			return silhouetteShader
		end,
		menuAlpha = function()
			return M._menuFadeAlpha or 0
		end,
		stageActive = function()
			return (M.stageSelect and M.stageSelect.active) == true
		end
	}
end

function M._beginModeSelect()
	if M._ms().isActive() or M.stageSelect and M.stageSelect.active then
		return
	end

	local modeSelect = M._ms()

	if modeSelect.inPlace() then
		modeSelect.open(M._modeHost())
		M.inputCooldown = math.max(M.inputCooldown or 0, 0.2)

		return
	end

	if not M._stageSelectFlow or M._stageSelectFlow.active then
		return
	end

	local flow = M._stageSelectFlow

	flow.active = true
	flow.phase = "hide"
	flow.t = 0
	flow.target = "mode"
	M.inputCooldown = math.max(M.inputCooldown or 0, 0.25)
	M._menuFadeAlpha = 1
	M._menuLogoOffsetY = 0
	M._menuButtonsOffsetY = 0
end

function M._updateModeSelect(dt, mx, my)
	local modeSelect = M._ms()

	if not modeSelect.isActive() then
		return
	end

	if M.stageSelect and M.stageSelect.active then
		mx = -10000
		my = -10000
	end

	local result = modeSelect.update(dt, mx, my, ui)

	if result == "campaign" or result == "endless" then
		local endlessFlag = result == "endless"

		M.stageSelect.pendingEndless = endlessFlag

		if modeSelect.inPlace() then
			beginStageFlow()
		elseif modeSelect.look() == "B" then
			openStageSelect(ui, {
				fromMode = true,
				endless = endlessFlag
			})
		else
			openStageSelect(ui, {
				endless = endlessFlag
			})
		end
	end
end

function M.closeModeSelect()
	if not M._ms().isOpen() then
		return false
	end

	local modeSelect = M._ms()
	local wasInPlace = modeSelect.inPlace()
	local closed = modeSelect.close(function()
		if ui and M._stageSelectFlow then
			local flow = M._stageSelectFlow

			flow.active = true
			flow.phase = "show"
			flow.t = 0
		end
	end)

	if closed and clickSfx then
		if clickSfx:isPlaying() then
			clickSfx:stop()
		end

		clickSfx:play()
	end

	return wasInPlace
end

function M._resumeModeAfterStage()
	if not M._ms().isParked() then
		return false
	end

	local modeSelect = M._ms()

	modeSelect.resume()

	return not modeSelect.inPlace()
end

function M.setModeLook(look)
	if M._ms().look() == look then
		return
	end

	local modeSelect = M._ms()

	modeSelect.reset()
	modeSelect.setLook(look)

	if modeSelect.inPlace(look) and M._stageSelectFlow then
		local flow = M._stageSelectFlow

		flow.active = false
		flow.phase = "idle"
		flow.t = 0
	end

	modeSelect.open(M._modeHost())
end

function M.modeKeypressed(key)
	if not M._ms().isOpen() or M.stageSelect and M.stageSelect.active then
		return false
	end

	local modeSelect = M._ms()
	local numKey = tonumber(key)

	if numKey and modeSelect.LOOKS[numKey] then
		M.setModeLook(modeSelect.LOOKS[numKey])

		return true
	end

	if key == "escape" then
		M.closeModeSelect()

		return true
	end

	return false
end

function M.machineKeypressed(key)
	if not M.isMachineSelectOpen() then
		return false
	end

	return require("src.ui.flow").machine_select.keypressed(key)
end

function M.isModeSelectOpen()
	return M._ms().isOpen() and (not M.stageSelect or not M.stageSelect.active)
end

function M.modePadTargets(targets)
	if M.isModeSelectOpen() then
		M._ms().padTargets(targets)
	end
end

function M.isStageSelectOpen()
	return (M.stageSelect and M.stageSelect.active) == true
end

function M.resetMenuState(uiArg)
	uiArg = uiArg or ui
	pendingAction = nil
	pendingTimer = 0

	M.collection.reset()
	M._ms().reset()

	if M.stageSelect then
		local ss = M.stageSelect

		ss.active = false
		ss.phase = "idle"
		ss.v = 0
		ss.pressedIndex = nil
		ss.stageRects = nil
		ss.saveSlotRect = nil
		ss.saveSlotHovered = false
		ss.saveSlotPressed = false
		ss.saveSlotHoverProg = 0
		ss.saveSlotPressedProg = 0
		ss.saveSlotClickFeedback = 0
		ss.saveSlotAppearTimer = 0
		ss.saveSlotAppearProg = 0
		ss.machineActive = false
		ss.machineClosing = false

		require("src.ui.flow").machine_select.reset()

		if uiArg and uiArg.virtual and uiArg.virtual.H then
			ss.y = -uiArg.virtual.H
			ss.targetY = -uiArg.virtual.H
		else
			ss.y = 0
			ss.targetY = 0
		end

		if ss.back then
			ss.back.pressed = false
			ss.back.scale = 0.9
			ss.back.rect = nil
			ss.back.alpha = 0
			ss.back._drawScale = nil
		end
	end

	if M._stageSelectFlow then
		M._stageSelectFlow.active = false
		M._stageSelectFlow.phase = "idle"
		M._stageSelectFlow.t = 0
	end

	M._menuFadeAlpha = 1
	M._menuLogoOffsetY = 0
	M._menuButtonsOffsetY = 0
	M.inputCooldown = 0
end

function M.resetLogoAnim()
	logoAnim.t = 0
	logoAnim.state = "anim"
	logoAnim.y = logoAnim.startY
end

M.exitConfirm = {
	ulNoProg = 0,
	v = 0,
	targetY = 0,
	action = "exit",
	leaving = false,
	active = false,
	ulYesProg = 0,
	y = 720
}

function M.openConfirm(uiArg, action, prompt)
	local cfg = uiArg and uiArg.restartConfirm or {}
	local screenH = uiArg and uiArg.virtual and uiArg.virtual.H or 720

	M.exitConfirm.active = true
	M.exitConfirm.leaving = false
	M.exitConfirm.y = screenH + 10
	M.exitConfirm.v = 0
	M.exitConfirm.targetY = math.floor((cfg.centerY or math.floor(screenH * (cfg.centerFracY or 0.5) + 0.5)) - 160 * 0.5 + (cfg.boardOffsetY or 0) + 0.5)
	M.exitConfirm.rectYes = nil
	M.exitConfirm.rectNo = nil
	M.exitConfirm.ulYesProg = 0
	M.exitConfirm.ulNoProg = 0
	M.exitConfirm.action = action or "exit"
	M.exitConfirm.prompt = prompt
end

function M._beginNewRun(ss, stage, difficulty, endlessFlag)
	if M._openMachineSelect(ss, stage, difficulty) then
		return nil
	end

	if ss.newStages then
		ss.newStages[stage] = nil
	end

	return {
		type = "play",
		stage = stage,
		difficulty = difficulty,
		endless = endlessFlag or nil
	}
end

function M._askNewRunOverSave(stage, difficulty, endlessFlag)
	M.openConfirm(ui, "newrun", language.getText("menu_new_run_over_save_confirm", ui and ui.menuSettings and ui.menuSettings.language or _G.currentGameLang or "ko"))

	M.exitConfirm.newRun = {
		stage = stage,
		difficulty = difficulty,
		endless = endlessFlag == true
	}
end

function M._confirmPress(mx, my)
	local confirm = M.exitConfirm

	if confirm.leaving then
		return nil
	end

	local function pointInRect(rect)
		return rect and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h
	end

	local inNo = pointInRect(confirm.rectNo)
	local inYes = pointInRect(confirm.rectYes)

	if (inYes or inNo) and clickSfx then
		if clickSfx:isPlaying() then
			clickSfx:stop()
		end

		clickSfx:play()
	end

	if inYes then
		confirm.leaving = false
		confirm.active = false

		if confirm.action ~= "newrun" then
			return confirm.action or "exit"
		end

		local ss = M.stageSelect
		local newRun = confirm.newRun

		confirm.newRun = nil

		if not newRun or not ss or not ss.active or not ss.diffActive then
			return nil
		end

		return M._beginNewRun(ss, newRun.stage, newRun.difficulty, newRun.endless)
	elseif inNo then
		confirm.leaving = true
	end

	return nil
end

function M.cancelConfirm()
	if not M.exitConfirm.active or not M.stageSelect or not M.stageSelect.active then
		return false
	end

	M.exitConfirm.leaving = true

	return true
end

M.buttons = {
	{
		textKey = "menu_play",
		id = "play"
	},
	{
		textKey = "menu_settings",
		id = "settings"
	},
	{
		textKey = "menu_exit",
		id = "exit"
	}
}

local floatingTexts = {}
local pendingAction = nil
local pendingTimer = 0
local pendingDelay = 0.15
local inputCooldownDur = 0.3

function M.spendOriginite(amount)
	if amount <= 0 then
		return false
	end

	if originite < amount then
		return false
	end

	originite = originite - amount

	table.insert(floatingTexts, {
		dur = 1.12,
		yOffset = 0,
		xOffset = 0,
		exitDur = 0.35,
		holdDur = 0.65,
		enterDur = 0.12,
		alpha = 0,
		t = 0,
		text = "-" .. tostring(amount),
		color = {
			1,
			0.2,
			0.2,
			1
		}
	})

	return true
end

M.inputCooldown = 0

if M.collectionLocked == nil then
	M.collectionLocked = true
end

if M.achievementLocked == nil then
	M.achievementLocked = true
end

function M.getDebugCounts()
	return {
		particles = #bgParticles,
		floatingTexts = #floatingTexts,
		layers = #bgLayers
	}
end

function M.updateCurrency(dt)
	if originiteDisplay ~= originite then
		if math.abs(originite - originiteDisplay) < 0.5 then
			originiteDisplay = originite
		else
			originiteDisplay = originiteDisplay + (originite - originiteDisplay) * math.min(1, dt * 5)
		end
	end

	for i = #floatingTexts, 1, -1 do
		local ft = floatingTexts[i]

		ft.t = ft.t + dt

		local enterDur = math.max(0.001, ft.enterDur or 0.12)
		local holdDur = math.max(0, ft.holdDur or 0.65)
		local exitDur = math.max(0.001, ft.exitDur or 0.35)

		ft.dur = enterDur + holdDur + exitDur

		if ft.t < enterDur then
			local progress = easeOutCubic(ft.t / enterDur)

			ft.alpha = progress
			ft.xOffset = 0
			ft.yOffset = lerp(18, 10, progress)
		elseif ft.t < enterDur + holdDur then
			ft.alpha = 1
			ft.xOffset = 0
			ft.yOffset = 10
		else
			local progress = clamp((ft.t - enterDur - holdDur) / exitDur, 0, 1)

			ft.alpha = 1 - progress
			ft.xOffset = 0
			ft.yOffset = lerp(10, 20, easeOutCubic(progress))
		end

		if ft.dur <= ft.t then
			table.remove(floatingTexts, i)
		end
	end
end

function M.update(dt, mx, my)
	if package.loaded["src.ui.ranking"] and package.loaded["src.ui.ranking"].isOpen() then
		mx, my = -9999, -9999
	end

	if package.loaded["src.ui.achievements"] and package.loaded["src.ui.achievements"].isOpen() then
		mx, my = -9999, -9999
	end

	local confirm = M.exitConfirm

	confirm.py = nil
	confirm.px = nil

	if confirm.active and M.stageSelect and M.stageSelect.active then
		confirm.py = my
		confirm.px = mx
		mx, my = -9999, -9999
	end

	M.updateCurrency(dt)

	local sfxVolume = ui and ui.menuSettings and ui.menuSettings.sfxVolume or 1

	if hoverSfx and hoverSfx.setVolume then
		hoverSfx:setVolume(sfxVolume * 1.6)
	end

	if clickSfx and clickSfx.setVolume then
		clickSfx:setVolume(sfxVolume * 1.6)
	end

	if heavyHitSfx and heavyHitSfx.setVolume then
		heavyHitSfx:setVolume(sfxVolume * 1.8)
	end

	M.refreshCollectionLock()
	M.refreshAchievementLock()

	if M.collectionLocked and M.collection.isOpen() then
		M.collection.close()
	end

	if M.collection.isOpen() then
		if M.collection.update(dt, mx, my) == "closed" and M._stageSelectFlow then
			local flow = M._stageSelectFlow

			flow.active = true
			flow.phase = "show"
			flow.t = 0
		end

		mx, my = -10000, -10000
	end

	local ss = M.stageSelect
	local flow = M._stageSelectFlow
	local uiScale = ui and ui.scale or 1
	local floatLogo = (flow and flow.floatLogoPx or 18) * uiScale
	local floatButtons = (flow and flow.floatButtonsPx or 18) * uiScale

	if flow and flow.active and flow.phase == "hide" then
		flow.t = (flow.t or 0) + dt

		local progress = easeOutCubic((flow.t or 0) / math.max(0.001, flow.hideDur or 0.3))

		M._menuFadeAlpha = 1 - progress
		M._menuLogoOffsetY = -floatLogo * progress
		M._menuButtonsOffsetY = floatButtons * progress

		if (flow.t or 0) >= (flow.hideDur or 0.3) then
			M._menuFadeAlpha = 0
			M._menuLogoOffsetY = -floatLogo
			M._menuButtonsOffsetY = floatButtons
			flow.phase = "gap"
			flow.t = 0
		end
	elseif flow and flow.active and flow.phase == "gap" then
		flow.t = (flow.t or 0) + dt
		M._menuFadeAlpha = 0
		M._menuLogoOffsetY = -floatLogo
		M._menuButtonsOffsetY = floatButtons

		if (flow.t or 0) >= (flow.gapDur or 0.1) then
			if flow.target == "collection" then
				M.collection.open(ui, assets, makeUiHost())
			elseif flow.target == "mode" then
				M._ms().open(M._modeHost())
			else
				openStageSelect(ui)
			end

			flow.target = nil
			flow.phase = "idle"
			flow.active = false
			flow.t = 0
		end
	elseif flow and flow.active and flow.phase == "show" then
		flow.t = (flow.t or 0) + dt

		local progress = easeOutCubic((flow.t or 0) / math.max(0.001, flow.showDur or 0.22))

		M._menuFadeAlpha = progress
		M._menuLogoOffsetY = -floatLogo * (1 - progress)
		M._menuButtonsOffsetY = floatButtons * (1 - progress)

		if (flow.t or 0) >= (flow.showDur or 0.22) then
			M._menuFadeAlpha = 1
			M._menuLogoOffsetY = 0
			M._menuButtonsOffsetY = 0
			flow.phase = "idle"
			flow.active = false
			flow.t = 0
		end
	elseif ss and ss.active or M.collection.isOpen() or M._ms().hidesMenu() then
		M._menuFadeAlpha = 0
		M._menuLogoOffsetY = -floatLogo
		M._menuButtonsOffsetY = floatButtons
	elseif not flow or not flow.active then
		M._menuFadeAlpha = 1
		M._menuLogoOffsetY = 0
		M._menuButtonsOffsetY = 0
	end

	if ss and ss.active then
		local spring = ui and ui.pauseOverlay and ui.pauseOverlay.spring or {
			maxVel = 2000,
			k = 90,
			damping = 14
		}
		local springK = tonumber(spring.k or 90) or 90
		local springDamping = tonumber(spring.damping or 14) or 14
		local springMaxVel = tonumber(spring.maxVel or 2000) or 2000

		if ss.phase == "leave" then
			springK = springK * 1.35
			springDamping = springDamping * 1
			springMaxVel = springMaxVel * 1.5
		end

		ss.v = (ss.v or 0) + ((ss.targetY or 0) - (ss.y or 0)) * springK * dt
		ss.v = ss.v * math.exp(-springDamping * dt)
		ss.v = clamp(ss.v, -springMaxVel, springMaxVel)
		ss.y = (ss.y or 0) + ss.v * dt

		local snapEps = ss.snapEps or 0.5
		local velEps = 10

		if ss.phase == "leave" then
			snapEps = math.max(snapEps, 2)
			velEps = 35
		end

		if math.abs((ss.targetY or 0) - (ss.y or 0)) <= snapEps and math.abs(ss.v) <= velEps then
			ss.y = ss.targetY or 0
			ss.v = 0

			if ss.phase == "leave" then
				ss.active = false
				ss.phase = "idle"
				ss.stageRects = nil

				if not M._resumeModeAfterStage() and M._stageSelectFlow then
					local flowBack = M._stageSelectFlow

					flowBack.active = true
					flowBack.phase = "show"
					flowBack.t = 0
				end
			elseif ss.phase ~= "tomode" then
				ss.phase = "idle"
			end
		end

		if ss.diffActive or ss.diffY and ss.diffY < (ui.virtual.H or 720) then
			local screenH = ui and ui.virtual and ui.virtual.H or 720
			local diffTarget = (ss.diffActive or ss.diffClosing or ss.machineActive) and 0 or screenH
			local diffDelta = diffTarget - (ss.diffY or screenH)

			ss.diffV = (ss.diffV or 0) + diffDelta * 110 * dt
			ss.diffV = ss.diffV * math.exp(-16 * dt)
			ss.diffY = (ss.diffY or screenH) + ss.diffV * dt

			if math.abs(diffDelta) < 0.5 and math.abs(ss.diffV) < 10 then
				ss.diffY = diffTarget
				ss.diffV = 0
			end
		end

		ss.diffAppearProg = ss.diffAppearProg or {
			0,
			0,
			0
		}
		ss.diffTimers = ss.diffTimers or {
			0,
			0,
			0
		}

		local stageWindowGone = (ss.y or 0) <= -(ui and ui.virtual and ui.virtual.H or 720) * 0.8
		local hasSave = M.getRunSave(ss.selectedStage) ~= nil
		local saveSlotCfg = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.runSaveSlot or {}
		local appearAfter = tonumber(saveSlotCfg.appearAfterHardProgress or 0.18) or 0.18
		local appearSpeed = tonumber(saveSlotCfg.appearSpeed or 1.6) or 1.6

		ss.saveSlotAppearTimer = tonumber(ss.saveSlotAppearTimer or 0) or 0
		ss.saveSlotAppearProg = tonumber(ss.saveSlotAppearProg or 0) or 0

		for i = 1, 3 do
			local delay = (i - 1) * 0.22

			if ss.diffActive and stageWindowGone then
				ss.diffTimers[i] = math.min(1.5, ss.diffTimers[i] + dt * 1.6)
			elseif not ss.diffActive then
				local shrink = false

				if i == 3 then
					shrink = not hasSave or ss.saveSlotAppearProg <= 0.8
				elseif i == 2 then
					if ss.diffAppearProg and ss.diffAppearProg[3] <= 0.8 then
						shrink = true
					end
				elseif i == 1 and ss.diffAppearProg and ss.diffAppearProg[2] <= 0.8 then
					shrink = true
				end

				if shrink then
					ss.diffTimers[i] = math.max(0, ss.diffTimers[i] - dt * 3.5)
				end
			end

			ss.diffAppearProg[i] = clamp((ss.diffTimers[i] - delay) / 0.8, 0, 1.5)
		end

		if ss.diffActive and stageWindowGone and hasSave and appearAfter <= (ss.diffAppearProg[3] or 0) then
			ss.saveSlotAppearTimer = math.min(1.2, ss.saveSlotAppearTimer + dt * appearSpeed)
		elseif not ss.diffActive or not hasSave then
			ss.saveSlotAppearTimer = math.max(0, ss.saveSlotAppearTimer - dt * 3.5)
		end

		ss.saveSlotAppearProg = clamp(ss.saveSlotAppearTimer / 0.8, 0, 1.5)

		if ss.diffClosing and ss.diffAppearProg and ss.diffAppearProg[1] <= 0.01 then
			ss.targetY = 0
			ss.diffClosing = false
		end

		if ss._dropSfxT ~= nil and not ss._dropSfxPlayed then
			ss._dropSfxT = ss._dropSfxT - dt

			if ss._dropSfxT <= 0 then
				playWoodDrop()

				ss._dropSfxPlayed = true
			end
		end

		local screenH = ui and ui.virtual and ui.virtual.H or 720
		local backTarget = ss.phase == "leave" and 0 or math.max(clamp(((ss.y or 0) + screenH) / math.max(1, screenH), 0, 1), clamp((screenH - (ss.diffY or screenH)) / math.max(1, screenH), 0, 1))

		if ss.back then
			ss.back.alpha = lerp(ss.back.alpha or 0, backTarget, dt * 10)
		end

		if backButtonImg and ss.back then
			local mouseX = mx or -9999
			local mouseY = my or -9999
			local backImgW, backImgH = backButtonImg:getDimensions()
			local backScale = ss.back.scale or 0.9
			local rectW = backImgW * backScale
			local rectH = backImgH * backScale

			ss.back.rect = {
				x = 60 - rectW / 2,
				y = 60 - rectH / 2,
				w = rectW,
				h = rectH
			}

			local backRect = ss.back.rect
			local backHovered = backRect.x <= mouseX and mouseX <= backRect.x + backRect.w and backRect.y <= mouseY and mouseY <= backRect.y + backRect.h

			if clamp(ss.back.alpha or 0, 0, 1) > 0.05 and backHovered and not ss.back._hovered and hoverSfx then
				if hoverSfx:isPlaying() then
					hoverSfx:stop()
				end

				if not Controller or not Controller.muteHover or not Controller.muteHover() then
					hoverSfx:play()
				end
			end

			ss.back._hovered = backHovered

			if ss.back.pressed then
				ss.back.scale = ss.back.scale + (0.85 - ss.back.scale) * math.min(1, dt * 20)
			elseif backHovered then
				ss.back.scale = ss.back.scale + (1 - ss.back.scale) * math.min(1, dt * 12)
			else
				ss.back.scale = ss.back.scale + (0.9 - ss.back.scale) * math.min(1, dt * 10)
			end

			ss.back._drawScale = (ss.back.scale or 0.9) * lerp(0.82, 1, backTarget)
		end

		require("src.ui.ranking").menuCrownUpdate(dt, mx or -9999, my or -9999, ss.diffActive == true and not ss.machineActive and not ss.diffClosing, ss.back and ss.back.alpha or 0)
		require("src.ui.ranking").menuPlaceUpdate(mx or -9999, my or -9999, ss.diffActive == true and not ss.machineActive and not ss.diffClosing)

		if (ss.pageSlideT or 0) > 0 then
			ss.pageSlideT = math.max(0, (ss.pageSlideT or 0) - dt)

			if ss.pageSlideT <= 0 then
				ss.pageSlideDir = 0
				ss.pageFrom = stagePage(ss)
				ss.pageTo = stagePage(ss)

				if ss.phase == "tomode" then
					ss.active = false
					ss.phase = "idle"
					ss.stageRects = nil
					ss.titleAlpha = nil

					M._resumeModeAfterStage()
				end
			end
		end

		if ss.titleAlpha ~= nil then
			if ss.phase == "tomode" then
				ss.titleAlpha = math.max(0, ss.titleAlpha - dt / 0.25)
			elseif ss.titleAlpha < 1 then
				ss.titleAlpha = math.min(1, ss.titleAlpha + dt / 0.35)
			end
		end

		ss.pageArrow = ss.pageArrow or {
			hovered = false,
			scale = 1
		}

		local arrowRect = not ss.diffActive and stageTitleLayout(ui, ss, stageCardsLayout(ui, ss, math.floor((ss.y or 0) + 0.5))) or nil

		ss.pageArrow.rect = arrowRect

		local arrowMouseX = mx or -9999
		local arrowMouseY = my or -9999
		local arrowHovered = false

		if arrowRect and (ss.pageSlideT or 0) <= 0 then
			arrowHovered = arrowRect.x <= arrowMouseX and arrowMouseX <= arrowRect.x + arrowRect.w and arrowRect.y <= arrowMouseY and arrowMouseY <= arrowRect.y + arrowRect.h
		end

		if arrowHovered and not ss.pageArrow.hovered and hoverSfx then
			if hoverSfx:isPlaying() then
				hoverSfx:stop()
			end

			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				hoverSfx:play()
			end
		end

		ss.pageArrow.hovered = arrowHovered
		ss.pageArrow.scale = lerp(ss.pageArrow.scale or 1, ss.pagePressed and 0.9 or arrowHovered and 1.1 or 1, dt * (ss.pagePressed and 20 or 12))

		local mouseX = mx or -9999
		local mouseY = my or -9999
		local layout = stageCardsLayout(ui, ss, math.floor((ss.y or 0) + 0.5))
		local prevHovered = ss.hoveredIndex
		local hovered = nil

		if not layout then
			ss.stageRects = nil
		else
			ss.stageRects = {}

			for i = 1, layout.cols or 3 do
				local stageKey = stageIndexFor(ss, i)
				local cardX = layout.x0 + (i - 1) * (layout.cardW * layout.scale + layout.gap)
				local cardY = layout.y0
				local rect = {
					x = cardX,
					yBase = cardY,
					y = cardY,
					w = layout.cardW * layout.scale,
					h = layout.cardH * layout.scale,
					s = layout.scale,
					stageKey = stageKey
				}
				local artImg, artData = stageArtFor(stageKey)

				if artImg then
					local artY = math.floor(cardY + (layout.cardH * layout.scale - artImg:getHeight() * layout.scale) * 0.5 + 0.5)

					rect.stageArtX = math.floor(cardX + (layout.cardW * layout.scale - artImg:getWidth() * layout.scale) * 0.5 + 0.5)
					rect.stageArtYBase = artY
					rect.stageArtY = artY
					rect.stageArtData = artData
				end

				ss.stageRects[i] = rect

				local cardData = (i == 1 and stageCardData) or stageCardAltData

				if cardData and (ss.pageSlideT or 0) <= 0 then
					if imagePixelHit(cardData, mouseX, mouseY, cardX, cardY, layout.scale, prevHovered == i and 2 or 1, 0.05) then
						hovered = i
					elseif rect.stageArtData and rect.stageArtX and rect.stageArtYBase and imagePixelHit(rect.stageArtData, mouseX, mouseY, rect.stageArtX, rect.stageArtYBase, layout.scale, prevHovered == i and 2 or 1, 0.05) then -- [?]
						hovered = i
					end
				elseif (ss.pageSlideT or 0) <= 0 and cardX <= mouseX and mouseX <= cardX + layout.cardW * layout.scale and cardY <= mouseY and mouseY <= cardY + layout.cardH * layout.scale then
					hovered = i
				end
			end
		end

		local grace = 0.1

		if hovered ~= nil or prevHovered == nil then
			ss.hoverGraceT = 0
		else
			ss.hoverGraceT = (ss.hoverGraceT or 0) + dt

			if grace >= (ss.hoverGraceT or 0) then
				hovered = prevHovered
			end
		end

		ss.hoveredIndex = hovered

		if hovered and hovered ~= prevHovered and hoverSfx then
			if hoverSfx:isPlaying() then
				hoverSfx:stop()
			end

			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				hoverSfx:play()
			end
		end

		ss.hoverProg = ss.hoverProg or {}
		ss.pressedProg = ss.pressedProg or {}
		ss.clickFeedbacks = ss.clickFeedbacks or {}

		local cols = layout and layout.cols or 3

		for i = 1, cols do
			ss.hoverProg[i] = lerp(ss.hoverProg[i] or 0, ss.hoveredIndex == i and 1 or 0, dt * 14)

			if ss.clickFeedbacks[i] and ss.clickFeedbacks[i] > 0 then
				ss.clickFeedbacks[i] = ss.clickFeedbacks[i] - dt

				if ss.clickFeedbacks[i] < 0 then
					ss.clickFeedbacks[i] = 0
				end
			end

			ss.shakeFeedbacks = ss.shakeFeedbacks or {}

			if ss.shakeFeedbacks[i] and ss.shakeFeedbacks[i] > 0 then
				ss.shakeFeedbacks[i] = ss.shakeFeedbacks[i] - dt

				if ss.shakeFeedbacks[i] < 0 then
					ss.shakeFeedbacks[i] = 0
				end
			end

			ss.pressedProg[i] = lerp(ss.pressedProg[i] or 0, (ss.pressedIndex == i or ss.clickFeedbacks[i] and ss.clickFeedbacks[i] > 0) and 1 or 0, dt * 25)
		end

		ss.unlockedStages = ss.unlockedStages or {
			true,
			false,
			false,
			false,
			false,
			false
		}

		if not ss.prevUnlockedStages then
			ss.prevUnlockedStages = {}

			for k, v in pairs(ss.unlockedStages) do
				ss.prevUnlockedStages[k] = v
			end
		end

		ss.unlockAnims = ss.unlockAnims or {}
		ss.pendingStageUnlockAnims = ss.pendingStageUnlockAnims or {}
		ss.newStages = ss.newStages or {}

		for stage = 1, ss.maxStages or 6 do
			local demoLocked = _G.isDemoContentLocked and _G.isDemoContentLocked(stage, 1)
			local unlocked = ss.unlockedStages[stage] == true and not demoLocked
			local wasUnlocked = ss.prevUnlockedStages[stage] == true

			if demoLocked then
				ss.unlockedStages[stage] = false
			end

			if unlocked and not wasUnlocked then
				ss.pendingStageUnlockAnims[stage] = true
				ss.newStages[stage] = true
			elseif demoLocked or not unlocked and wasUnlocked then
				ss.unlockAnims[stage] = nil
				ss.pendingStageUnlockAnims[stage] = nil
				ss.newStages[stage] = nil
			end

			ss.prevUnlockedStages[stage] = unlocked
		end

		if layout and (ss.pageSlideT or 0) <= 0 and not ss.diffActive then
			for i = 1, layout.cols or 3 do
				local stageKey = stageIndexFor(ss, i)

				if ss.pendingStageUnlockAnims[stageKey] and ss.unlockedStages[stageKey] == true then
					ss.unlockAnims[stageKey] = {
						active = true,
						duration = 1.6,
						t = 0
					}
					ss.pendingStageUnlockAnims[stageKey] = nil
				end
			end
		end

		for stage = 1, ss.maxStages or 6 do
			local anim = ss.unlockAnims[stage]

			if anim and anim.active then
				anim.t = anim.t + dt

				if anim.duration <= anim.t then
					anim.active = false
					anim.t = anim.duration
				end
			end
		end

		if ss.diffY and ss.diffY < (ui.virtual.H or 720) then
			local mouseX = mx or -9999
			local mouseY = my or -9999
			local diffHovered = nil

			if difficultyCardsLayout(ui, 0) then
				ss.diffRects = {}

				for i = 1, 3 do
					local cardImg, cardData = M._diffCard(i)
					local cardW = cardImg and cardImg:getWidth() or layout.cardW

					ss.diffRects[i] = {
						x = layout.x0 + (i - 1) * (layout.cardW * layout.scale + layout.gap) - math.floor((cardW - layout.cardW) * 0.5 * layout.scale + 0.5),
						y = layout.y0,
						w = cardW * layout.scale,
						h = layout.cardH * layout.scale,
						s = layout.scale,
						hidden = cardImg == nil or nil
					}

					local rect = ss.diffRects[i]

					if cardData and imagePixelHit(cardData, mouseX, mouseY, rect.x, rect.y, layout.scale, 1, 0.05) then
						diffHovered = i
					end
				end
			else
				ss.diffRects = nil
			end

			ss.diffHoverIdx = diffHovered
			ss.diffHoverProg = ss.diffHoverProg or {
				0,
				0,
				0
			}
			ss.diffPressedProg = ss.diffPressedProg or {
				0,
				0,
				0
			}
			ss.diffClickFeedbacks = ss.diffClickFeedbacks or {
				0,
				0,
				0
			}

			for i = 1, 3 do
				ss.diffHoverProg[i] = lerp(ss.diffHoverProg[i] or 0, ss.diffHoverIdx == i and 1 or 0, dt * 14)

				if ss.diffClickFeedbacks[i] and ss.diffClickFeedbacks[i] > 0 then
					ss.diffClickFeedbacks[i] = ss.diffClickFeedbacks[i] - dt
				end

				ss.diffShakeFeedbacks = ss.diffShakeFeedbacks or {}

				if ss.diffShakeFeedbacks[i] and ss.diffShakeFeedbacks[i] > 0 then
					ss.diffShakeFeedbacks[i] = ss.diffShakeFeedbacks[i] - dt

					if ss.diffShakeFeedbacks[i] < 0 then
						ss.diffShakeFeedbacks[i] = 0
					end
				end

				ss.diffPressedProg[i] = lerp(ss.diffPressedProg[i] or 0, (ss.diffPressedIdx == i or ss.diffClickFeedbacks[i] and ss.diffClickFeedbacks[i] > 0) and 1 or 0, dt * 25)
			end

			local saveRect = M.getRunSave(ss.selectedStage) and ss.diffActive and (ss.saveSlotAppearProg or 0) >= 0.35 and runSaveSlotLayout(ui) or nil

			ss.saveSlotRect = saveRect
			ss.saveSlotHovered = saveRect ~= nil and saveRect.x <= mouseX and mouseX <= saveRect.x + saveRect.w and saveRect.y <= mouseY and mouseY <= saveRect.y + saveRect.h
			ss.saveSlotHoverProg = lerp(ss.saveSlotHoverProg or 0, ss.saveSlotHovered and 1 or 0, dt * 14)
			ss.saveSlotClickFeedback = math.max(0, (tonumber(ss.saveSlotClickFeedback or 0) or 0) - dt)
			ss.saveSlotPressedProg = lerp(ss.saveSlotPressedProg or 0, (ss.saveSlotPressed or (ss.saveSlotClickFeedback or 0) > 0) and 1 or 0, dt * 25)

			if not saveRect then
				ss.saveSlotPressed = false
				ss.saveSlotClickFeedback = 0
				ss.saveSlotHoverProg = lerp(ss.saveSlotHoverProg or 0, 0, dt * 14)
				ss.saveSlotPressedProg = lerp(ss.saveSlotPressedProg or 0, 0, dt * 25)
			end
		end
	end

	local machineResult = M._updateMachineSelect(dt, mx, my)

	if machineResult then
		return machineResult
	end

	M._updateModeSelect(dt, mx, my)

	if M.inputCooldown and M.inputCooldown > 0 then
		M.inputCooldown = M.inputCooldown - dt

		if M.inputCooldown < 0 then
			M.inputCooldown = 0
		end
	end

	if M.collectionShake then
		M.collectionShake.t = (M.collectionShake.t or 0) + dt

		if (M.collectionShake.dur or 0) > 0 and (M.collectionShake.dur or 0) <= (M.collectionShake.t or 0) then
			M.collectionShake = nil
		end
	end

	if M.achievementShake then
		M.achievementShake.t = (M.achievementShake.t or 0) + dt

		if (M.achievementShake.dur or 0) > 0 and (M.achievementShake.dur or 0) <= (M.achievementShake.t or 0) then
			M.achievementShake = nil
		end
	end

	if pendingAction then
		pendingTimer = pendingTimer - dt

		if pendingTimer <= 0 then
			local action = pendingAction

			pendingAction = nil

			if action == "open_exit_modal" then
				M.openConfirm(ui, "exit", language.getText("menu_exit_confirm", ui and ui.menuSettings and ui.menuSettings.language or "ko"))

				return nil
			elseif action == "play" then
				if not M.exitConfirm or not M.exitConfirm.active then
					M._beginModeSelect()
				end

				return nil
			elseif action == "collection" then
				if (not M.exitConfirm or not M.exitConfirm.active) and not M.collectionLocked then
					beginCollectionFlow()
				end

				return nil
			end

			return action
		end
	end

	if not assetsLoaded then
		ensureAssetsLoaded()
	end

	for _, layer in ipairs(bgLayers) do
		if layer.sheetAnim then
			layer.animT = (layer.animT or 0) + dt

			local frameDur = layer.frameDur or 0.17

			while frameDur <= layer.animT do
				layer.animT = layer.animT - frameDur
				layer.frameIndex = (layer.frameIndex or 1) % (layer.frameCount or 1) + 1
			end
		end

		layer.x = (layer.x - layer.speed * dt) % layer.img:getWidth()
	end

	for _, particle in ipairs(bgParticles) do
		particle.x = particle.x + particle.speedX * dt
		particle.y = particle.y + particle.speedY * dt
		particle.t = particle.t + dt

		if particle.x < 0 then
			particle.x = 1280
		end

		if particle.x > 1280 then
			particle.x = 0
		end

		if particle.y < 0 then
			particle.y = 720
		end

		if particle.y > 720 then
			particle.y = 0
		end
	end

	stepAnim(logoAnim, dt)

	if isDiffTitleVisible(ss) then
		configureDifficultyTitleAnim(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or {})
		stepAnim(difficultyTitleAnim, dt)
	end

	if M.exitConfirm.active then
		local confirmCfg = ui and ui.restartConfirm or {}
		local spring = confirmCfg.spring or {}
		local springK = spring.k or 90
		local springDamping = spring.damping or 12
		local springMaxVel = spring.maxVel or 2000
		local targetY = confirm.targetY

		if confirm.leaving then
			targetY = ui and ui.virtual and ui.virtual.H or 720
		end

		confirm.v = confirm.v + ((targetY - confirm.y) * springK - springDamping * confirm.v) * dt

		if springMaxVel < confirm.v then
			confirm.v = springMaxVel
		elseif confirm.v < -springMaxVel then
			confirm.v = -springMaxVel
		end

		confirm.y = confirm.y + confirm.v * dt

		if confirm.leaving then
			if confirm.y >= (ui and ui.virtual and ui.virtual.H or 720) - 1 then
				confirm.active = false
				confirm.leaving = false
			end
		elseif math.abs(confirm.v) < 0.02 and math.abs(targetY - confirm.y) < 0.5 then
			confirm.y = targetY
			confirm.v = 0
		end

		if confirmCfg.hoverUnderline and confirmCfg.enabled ~= false and not confirm.leaving then
			confirm.ulYesProg = confirm.ulYesProg or 0
			confirm.ulNoProg = confirm.ulNoProg or 0

			local px = confirm.px or mx or 0
			local py = confirm.py or my or 0

			local function pointInRect(rect)
				return rect and rect.x <= px and px <= rect.x + rect.w and rect.y <= py and py <= rect.y + rect.h
			end

			local inNo = pointInRect(confirm.rectNo)
			local drawStep = dt / math.max(confirmCfg.drawDurSec or 0.15, 0.001)
			local retractStep = dt / math.max(confirmCfg.retractDurSec or 0.1, 0.001)

			if not pointInRect(confirm.rectYes) then
				confirm.ulYesProg = confirm.ulYesProg - retractStep
			else
				confirm.ulYesProg = confirm.ulYesProg + drawStep
			end

			if inNo then
				confirm.ulNoProg = confirm.ulNoProg + drawStep
			else
				confirm.ulNoProg = confirm.ulNoProg - retractStep
			end

			if confirm.ulYesProg < 0 then
				confirm.ulYesProg = 0
			elseif confirm.ulYesProg > 1 then
				confirm.ulYesProg = 1
			end

			if confirm.ulNoProg < 0 then
				confirm.ulNoProg = 0
			elseif confirm.ulNoProg > 1 then
				confirm.ulNoProg = 1
			end
		end
	end

	local menuActive = (tonumber(M._menuFadeAlpha or 1) or 1) > 0.05 and (not M.stageSelect or not M.stageSelect.active) and (not M.exitConfirm or not M.exitConfirm.active) and not M._ms().isActive()

	if menuActive and M.buttons and (menuButtonImg or playButtonImg or optionButtonImg or quitButtonImg) then
		local hoveredIdx = M.inputCooldown == 0 and nearestIndex(M.buttons, mx or -9999, my or -9999) or nil
		local hoveredId = nil

		for i, button in ipairs(M.buttons) do
			button.scale = button.scale or 1

			local isHovered = hoveredIdx == i

			if button.pressed and M.inputCooldown == 0 then
				button.scale = button.scale + (0.9130434782608696 - button.scale) * math.min(1, dt * 20)
			elseif isHovered then
				button.scale = button.scale + (1.1304347826086958 - button.scale) * math.min(1, dt * 12)
			else
				button.scale = button.scale + (1 - button.scale) * math.min(1, dt * 10)
			end

			if M.inputCooldown > 0 then
				button.pressed = false
			end

			if isHovered then
				hoveredId = button.id or i
			end
		end

		if hoveredId ~= M._lastMenuHoverId then
			if hoveredId and hoverSfx then
				if hoverSfx:isPlaying() then
					hoverSfx:stop()
				end

				if not Controller or not Controller.muteHover or not Controller.muteHover() then
					hoverSfx:play()
				end
			end

			M._lastMenuHoverId = hoveredId
		end
	else
		M._lastMenuHoverId = nil
	end

	local function playHoverOnce()
		if hoverSfx then
			if hoverSfx:isPlaying() then
				hoverSfx:stop()
			end

			if not Controller or not Controller.muteHover or not Controller.muteHover() then
				hoverSfx:play()
			end
		end
	end

	M.upgradeState = M.upgradeState or {
		scale = 1
	}
	M.collectionState = M.collectionState or {
		scale = 1
	}
	M.achievementState = M.achievementState or {
		scale = 1
	}
	M.discordState = M.discordState or {
		scale = 1
	}

	if menuActive then
		local mouseX = mx or -9999
		local mouseY = my or -9999
		local upgradeHovered = M.upgradeRect and M.upgradeRect.x <= mouseX and mouseX <= M.upgradeRect.x + M.upgradeRect.w and M.upgradeRect.y <= mouseY and mouseY <= M.upgradeRect.y + M.upgradeRect.h
		local collectionHovered = M.collectionRect and M.collectionRect.x <= mouseX and mouseX <= M.collectionRect.x + M.collectionRect.w and M.collectionRect.y <= mouseY and mouseY <= M.collectionRect.y + M.collectionRect.h
		local achievementHovered = M.achievementRect and M.achievementRect.x <= mouseX and mouseX <= M.achievementRect.x + M.achievementRect.w and M.achievementRect.y <= mouseY and mouseY <= M.achievementRect.y + M.achievementRect.h
		local discordHovered = M.discordRect and M.discordRect.x <= mouseX and mouseX <= M.discordRect.x + M.discordRect.w and M.discordRect.y <= mouseY and mouseY <= M.discordRect.y + M.discordRect.h

		if upgradeHovered and not M._upgradeHovering then
			playHoverOnce()
		end

		if collectionHovered and not M._collectionHovering then
			playHoverOnce()
		end

		if achievementHovered and not M._achievementHovering then
			playHoverOnce()
		end

		if discordHovered and not M._discordHovering then
			playHoverOnce()
		end

		M._upgradeHovering = upgradeHovered
		M._collectionHovering = collectionHovered
		M._achievementHovering = achievementHovered
		M._discordHovering = discordHovered
		M.upgradeState = updateButtonState(M.upgradeState, M.upgradeRect, dt, mouseX, mouseY, M.inputCooldown)
		M.collectionState = updateButtonState(M.collectionState, M.collectionRect, dt, mouseX, mouseY, M.inputCooldown)
		M.achievementState = updateButtonState(M.achievementState, M.achievementRect, dt, mouseX, mouseY, M.inputCooldown)
		M.discordState = updateButtonState(M.discordState, M.discordRect, dt, mouseX, mouseY, M.inputCooldown)
	else
		M._upgradeHovering = nil
		M._collectionHovering = nil
		M._achievementHovering = nil
		M._discordHovering = nil
	end

	M._collectionHintAlpha = M._collectionHintAlpha or 0
	M._collectionHintAlpha = M._collectionHintAlpha + ((menuActive and M.collectionLocked and M._collectionHovering and 1 or 0) - M._collectionHintAlpha) * math.min(1, dt * 14)
	M._achievementHintAlpha = M._achievementHintAlpha or 0
	M._achievementHintAlpha = M._achievementHintAlpha + ((menuActive and M.achievementLocked and M._achievementHovering and 1 or 0) - M._achievementHintAlpha) * math.min(1, dt * 14)

	M._updateEndlessMedalHints(dt, mx, my)
end

local function drawLockedHint(uiArg, screenW, _unused, alphaScale, lang, rect, cfg, alphaBase, textKey)
	local alpha = (alphaBase or 0) * alphaScale

	if alpha < 0.02 or not rect then
		return
	end

	cfg = cfg or {}

	local text = language.getText(textKey, lang)

	if not text or text == textKey then
		text = language.getText("menu_full_version_locked_hint", lang)
	end

	local font = fontMain or fontLine or love.graphics.getFont()

	love.graphics.setFont(font)

	local scale = tonumber(cfg.lockedHintScale) or 0.95
	local pad = tonumber(cfg.lockedHintPadPx) or 6
	local offsetY = tonumber(cfg.lockedHintTextOffsetY) or -2
	local textW = font:getWidth(text) * scale
	local textH = font:getHeight() * scale
	local boxW = math.ceil(textW + pad * 2)
	local boxH = math.ceil(textH + pad * 2)
	local gap = tonumber(cfg.lockedHintGapPx) or 8
	local boxX = math.floor(rect.x + rect.w / 2 - boxW / 2)
	local boxY = math.floor(rect.y - gap - boxH)

	if boxX < 6 then
		boxX = 6
	end

	if boxX + boxW > screenW - 6 then
		boxX = screenW - 6 - boxW
	end

	if boxY < 6 then
		boxY = 6
	end

	local fg = {
		0.95,
		0.9,
		0.78,
		alpha
	}
	local bg = {
		0.06,
		0.05,
		0.08,
		0.92 * alpha
	}
	local tooltip = uiArg and uiArg.tooltip

	if tooltip and tooltip.drawPixelRoundedRect then
		tooltip:drawPixelRoundedRect(boxX, boxY, boxW, boxH, bg, bg)
	else
		love.graphics.setColor(bg)
		love.graphics.rectangle("fill", boxX, boxY, boxW, boxH)
	end

	love.graphics.setColor(fg)
	love.graphics.print(text, math.floor(boxX + (boxW - textW) * 0.5 + 0.5), math.floor(boxY + pad + offsetY + 0.5), 0, scale, scale)
	love.graphics.setColor(1, 1, 1, 1)
end

local function lockedHintText(lang)
	return language.getText("menu_full_version_locked_hint", lang)
end

function M._drawLockedCardHint(uiArg, rect, text, alpha, below)
	if not rect or not text then
		return
	end

	local screenW = uiArg and uiArg.virtual and uiArg.virtual.W or 1280
	local screenH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
	local font = fontMain or love.graphics.getFont()
	local savedFont = love.graphics.getFont()

	love.graphics.setFont(font)

	local scale = 0.9
	local padX = 8
	local padY = 5
	local boxW = math.ceil(font:getWidth(text) * scale + padX * 2)
	local boxH = math.ceil(font:getHeight() * scale + padY * 2)
	local boxX = math.floor(rect.x + rect.w * 0.5 - boxW * 0.5 + 0.5)
	local boxY = math.floor(rect.y - boxH - 8 + 0.5)

	if below then
		boxY = math.floor(rect.y + rect.h + 8 + 0.5)
	end

	if boxX < 8 then
		boxX = 8
	end

	if boxX + boxW > screenW - 8 then
		boxX = screenW - 8 - boxW
	end

	if below and boxY + boxH > screenH - 8 then
		boxY = math.floor(rect.y - boxH - 8 + 0.5)
	end

	if boxY < 8 then
		boxY = math.floor(rect.y + rect.h + 8 + 0.5)
	end

	local alphaEff = math.min(1, alpha or 1)
	local bg = {
		0.06,
		0.05,
		0.08,
		0.92 * alphaEff
	}
	local tooltip = uiArg and uiArg.tooltip

	if tooltip and tooltip.drawPixelRoundedRect then
		tooltip:drawPixelRoundedRect(boxX, boxY, boxW, boxH, bg, bg)
	else
		love.graphics.setColor(bg)
		love.graphics.rectangle("fill", boxX, boxY, boxW, boxH)
	end

	love.graphics.setColor(0.95, 0.9, 0.78, alphaEff)
	love.graphics.print(text, math.floor(boxX + padX + 0.5), math.floor(boxY + padY - 1 + 0.5), 0, scale, scale)
	love.graphics.setFont(savedFont)
	love.graphics.setColor(1, 1, 1, 1)
end

local function drawStageLockedHint(uiArg, rect, alpha, stage)
	if not uiArg or not rect or not alpha or alpha <= 0.02 then
		return
	end

	local savedFont = love.graphics.getFont()
	local font = fontMain or love.graphics.getFont()

	love.graphics.setFont(font)

	local screenW = uiArg.virtual and uiArg.virtual.W or 1280
	local scale = 0.9
	local pad = 7
	local text = language.getText(_G.isDemoContentLocked and _G.isDemoContentLocked(stage, 1) and "menu_full_version_locked_hint" or stage == 3 and "menu_stage_3_locked_hint" or stage == 2 and "menu_stage_2_locked_hint" or "menu_stage_locked_hint", uiArg.menuSettings and uiArg.menuSettings.language or "ko")
	local boxW = math.ceil(font:getWidth(text) * scale + pad * 2)
	local boxH = math.ceil(font:getHeight() * scale + pad * 2)
	local boxX = math.floor(rect.x + rect.w * 0.5 - boxW * 0.5 + 0.5)
	local boxY = math.floor(rect.y + rect.h + 10 + 0.5)

	if boxX < 8 then
		boxX = 8
	end

	if boxX + boxW > screenW - 8 then
		boxX = screenW - 8 - boxW
	end

	if boxY + boxH > (uiArg.virtual and uiArg.virtual.H or 720) - 8 then
		boxY = math.floor(rect.y - boxH - 10 + 0.5)
	end

	if boxY < 8 then
		boxY = 8
	end

	local alphaEff = math.min(1, alpha)
	local bg = {
		0.06,
		0.05,
		0.08,
		0.92 * alphaEff
	}
	local fg = {
		0.95,
		0.9,
		0.78,
		alphaEff
	}
	local tooltip = uiArg.tooltip

	if not tooltip or not tooltip.drawPixelRoundedRect then
		love.graphics.setColor(bg)
		love.graphics.rectangle("fill", boxX, boxY, boxW, boxH)
	else
		tooltip:drawPixelRoundedRect(boxX, boxY, boxW, boxH, bg, bg)
	end

	love.graphics.setColor(fg)
	love.graphics.print(text, math.floor(boxX + pad + 0.5), math.floor(boxY + pad - 1 + 0.5), 0, scale, scale)
	love.graphics.setFont(savedFont)
	love.graphics.setColor(1, 1, 1, 1)
end

local function refreshUnlockedStages()
	if not M.stageSelect then
		return
	end

	local ss = M.stageSelect

	if ss.unlockedStages == nil then
		ss.unlockedStages = {
			true,
			false,
			false,
			false,
			false,
			false
		}
	end

	local cleared = ss.clearedDifficulties or {}

	ss.unlockedStages[1] = true
	ss.unlockedStages[2] = cleared[1] and cleared[1][2] == true
	ss.unlockedStages[3] = cleared[2] and cleared[2][2] == true
	ss.unlockedStages[4] = cleared[3] and cleared[3][2] == true or false
	ss.unlockedStages[5] = cleared[4] and cleared[4][2] == true
	ss.unlockedStages[6] = cleared[5] and cleared[5][2] == true

	for stage = 1, ss.maxStages or 6 do
		if _G.isDemoContentLocked and _G.isDemoContentLocked(stage, 1) then
			ss.unlockedStages[stage] = false

			if ss.unlockAnims then
				ss.unlockAnims[stage] = nil
			end

			if ss.pendingStageUnlockAnims then
				ss.pendingStageUnlockAnims[stage] = nil
			end

			if ss.newStages then
				ss.newStages[stage] = nil
			end
		end
	end
end

local function isStageUnlocked(stage)
	if not M.stageSelect then
		return true
	end

	if _G.isDemoContentLocked and _G.isDemoContentLocked(stage, 1) then
		return false
	end

	refreshUnlockedStages()

	if stage == 1 then
		return true
	end

	return M.stageSelect.unlockedStages[stage] == true
end

local function isDifficultyUnlocked(stage, difficulty)
	if not M.stageSelect then
		return true
	end

	if _G.isDemoContentLocked and _G.isDemoContentLocked(stage, difficulty) then
		return false
	end

	if difficulty == 1 then
		return true
	end

	local ss = M.stageSelect

	if ss.unlockedDifficulties == nil then
		ss.unlockedDifficulties = {
			{
				true,
				false,
				false
			},
			{
				true,
				false,
				false
			},
			{
				true,
				false,
				false
			}
		}
	end

	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))

	if not ss.unlockedDifficulties[stageIdx] then
		ss.unlockedDifficulties[stageIdx] = {
			true,
			false,
			false
		}
	end

	local cleared = ss.clearedDifficulties and ss.clearedDifficulties[stageIdx] or {}

	ss.unlockedDifficulties[stageIdx][1] = true
	ss.unlockedDifficulties[stageIdx][2] = cleared[1] == true
	ss.unlockedDifficulties[stageIdx][3] = cleared[1] == true and cleared[2] == true

	return ss.unlockedDifficulties[stageIdx][difficulty] == true
end

local function refreshUnlockedDifficulties(stage)
	if not M.stageSelect then
		return
	end

	local ss = M.stageSelect
	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))

	ss.unlockedDifficulties = ss.unlockedDifficulties or {
		{
			true,
			false,
			false
		},
		{
			true,
			false,
			false
		},
		{
			true,
			false,
			false
		}
	}

	local cleared = ss.clearedDifficulties and ss.clearedDifficulties[stageIdx] or {}

	ss.unlockedDifficulties[stageIdx] = ss.unlockedDifficulties[stageIdx] or {}
	ss.unlockedDifficulties[stageIdx][1] = true
	ss.unlockedDifficulties[stageIdx][2] = cleared[1] == true
	ss.unlockedDifficulties[stageIdx][3] = cleared[1] == true and cleared[2] == true
end

local function unlockNextDifficulty(stage, difficulty)
	if not M.stageSelect then
		return
	end

	local ss = M.stageSelect
	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))
	local diffIdx = math.max(1, math.floor(tonumber(difficulty or 1) or 1))

	if diffIdx >= 3 then
		return
	end

	ss.unlockedDifficulties = ss.unlockedDifficulties or {
		{
			true,
			false,
			false
		},
		{
			true,
			false,
			false
		},
		{
			true,
			false,
			false
		}
	}
	ss.unlockedDifficulties[stageIdx] = ss.unlockedDifficulties[stageIdx] or {
		true,
		false,
		false
	}
	ss.unlockedDifficulties[stageIdx][diffIdx + 1] = true
end

local function getClearedDifficulties()
	if not M.stageSelect then
		return nil
	end

	local ss = M.stageSelect

	ss.clearedDifficulties = ss.clearedDifficulties or {}

	for i = 1, 3 do
		ss.clearedDifficulties[i] = ss.clearedDifficulties[i] or {}
	end

	return ss.clearedDifficulties
end

function M.markDifficultyCleared(stage, difficulty)
	local cleared = getClearedDifficulties()

	if not cleared then
		return false
	end

	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))
	local diffIdx = math.max(1, math.floor(tonumber(difficulty or 1) or 1))

	cleared[stageIdx] = cleared[stageIdx] or {}

	refreshUnlockedDifficulties(stageIdx, diffIdx)

	if cleared[stageIdx][diffIdx] == true then
		return false
	end

	cleared[stageIdx][diffIdx] = true

	if M.stageSelect then
		local ss = M.stageSelect

		ss.pendingClearMedalReveals = ss.pendingClearMedalReveals or {}
		ss.pendingClearMedalReveals[stageIdx] = ss.pendingClearMedalReveals[stageIdx] or {}
		ss.pendingClearMedalReveals[stageIdx][diffIdx] = true

		if diffIdx < 3 and (not _G.isDemoContentLocked or not _G.isDemoContentLocked(stageIdx, diffIdx + 1)) then
			ss.pendingDifficultyUnlockAnims = ss.pendingDifficultyUnlockAnims or {}
			ss.pendingDifficultyUnlockAnims[stageIdx] = ss.pendingDifficultyUnlockAnims[stageIdx] or {}
			ss.pendingDifficultyUnlockAnims[stageIdx][diffIdx + 1] = true
		end

		refreshUnlockedStages()
	end

	return true
end

function M.toggleDifficultyCleared(stage, difficulty)
	local cleared = getClearedDifficulties()

	if not cleared then
		return false
	end

	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))
	local diffIdx = math.max(1, math.floor(tonumber(difficulty or 1) or 1))

	cleared[stageIdx] = cleared[stageIdx] or {}
	cleared[stageIdx][diffIdx] = cleared[stageIdx][diffIdx] ~= true

	refreshUnlockedDifficulties(stageIdx)

	if cleared[stageIdx][diffIdx] == true and M.stageSelect then
		M.stageSelect.pendingClearMedalReveals = M.stageSelect.pendingClearMedalReveals or {}
		M.stageSelect.pendingClearMedalReveals[stageIdx] = M.stageSelect.pendingClearMedalReveals[stageIdx] or {}
		M.stageSelect.pendingClearMedalReveals[stageIdx][diffIdx] = true

		if diffIdx < 3 and (not _G.isDemoContentLocked or not _G.isDemoContentLocked(stageIdx, diffIdx + 1)) then
			M.stageSelect.pendingDifficultyUnlockAnims = M.stageSelect.pendingDifficultyUnlockAnims or {}
			M.stageSelect.pendingDifficultyUnlockAnims[stageIdx] = M.stageSelect.pendingDifficultyUnlockAnims[stageIdx] or {}
			M.stageSelect.pendingDifficultyUnlockAnims[stageIdx][diffIdx + 1] = true
		end
	end

	refreshUnlockedStages()

	return cleared[stageIdx][diffIdx] == true
end

function M.isDifficultyCleared(stage, difficulty)
	local cleared = getClearedDifficulties()
	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))

	return cleared and cleared[stageIdx] and cleared[stageIdx][math.max(1, math.floor(tonumber(difficulty or 1) or 1))] == true
end

function M.isStageCleared(stage)
	local stageIdx = math.max(1, math.floor(tonumber(stage or 1) or 1))
	local cleared = getClearedDifficulties()

	if not cleared or not cleared[stageIdx] then
		return false
	end

	for difficulty = 1, 3 do
		if cleared[stageIdx][difficulty] == true then
			return true
		end
	end

	return false
end

local function difficultyCleared(stage, difficulty)
	return M.isDifficultyCleared and M.isDifficultyCleared(stage, difficulty)
end

local function medalImageFor(difficulty)
	if difficulty == 2 then
		return silverMedalImg or bronzeMedalImg
	end

	if difficulty == 3 then
		return goldMedalImg or bronzeMedalImg
	end

	return bronzeMedalImg
end

local function clearMedalAnim(stage, difficulty)
	if not M.stageSelect then
		return nil
	end

	local ss = M.stageSelect

	ss.clearMedalRevealAnims = ss.clearMedalRevealAnims or {}
	ss.pendingClearMedalReveals = ss.pendingClearMedalReveals or {}
	ss.clearMedalRevealAnims[stage] = ss.clearMedalRevealAnims[stage] or {}

	if ss.pendingClearMedalReveals[stage] and ss.pendingClearMedalReveals[stage][difficulty] then
		ss.pendingClearMedalReveals[stage][difficulty] = nil
		ss.clearMedalRevealAnims[stage][difficulty] = {
			dur = 1.22,
			t0 = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + 0.28
		}
	end

	local anim = ss.clearMedalRevealAnims[stage] and ss.clearMedalRevealAnims[stage][difficulty]

	if not anim then
		return nil
	end

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0
	local elapsed = now - (anim.t0 or now)
	local dur = anim.dur or 0.82

	if elapsed < 0 then
		anim.t = 0
		anim.p = 0

		return anim
	end

	if dur <= elapsed then
		ss.clearMedalRevealAnims[stage][difficulty] = nil

		return nil
	end

	anim.t = elapsed
	anim.p = math.max(0, math.min(1, elapsed / math.max(0.001, dur)))

	return anim
end

local function hasPendingMedalReveal(stage, difficulty)
	local ss = M.stageSelect

	return ss and ss.pendingClearMedalReveals and ss.pendingClearMedalReveals[stage] and ss.pendingClearMedalReveals[stage][difficulty] == true
end

local function hasPendingDifficultyUnlock(stage, difficulty)
	local ss = M.stageSelect

	return ss and ss.pendingDifficultyUnlockAnims and ss.pendingDifficultyUnlockAnims[stage] and ss.pendingDifficultyUnlockAnims[stage][difficulty] == true
end

local function difficultyUnlockAnim(stage, difficulty)
	if not M.stageSelect then
		return nil
	end

	local ss = M.stageSelect

	ss.difficultyUnlockAnims = ss.difficultyUnlockAnims or {}
	ss.pendingDifficultyUnlockAnims = ss.pendingDifficultyUnlockAnims or {}
	ss.difficultyUnlockAnims[stage] = ss.difficultyUnlockAnims[stage] or {}

	if ss.pendingDifficultyUnlockAnims[stage] and ss.pendingDifficultyUnlockAnims[stage][difficulty] then
		ss.pendingDifficultyUnlockAnims[stage][difficulty] = nil
		ss.difficultyUnlockAnims[stage][difficulty] = {
			dur = 0.92,
			t0 = (love.timer and love.timer.getTime and love.timer.getTime() or 0) + 0.1
		}
	end

	local anim = ss.difficultyUnlockAnims[stage] and ss.difficultyUnlockAnims[stage][difficulty]

	if not anim then
		return nil
	end

	local now = love.timer and love.timer.getTime and love.timer.getTime() or 0
	local elapsed = now - (anim.t0 or now)
	local dur = anim.dur or 0.68

	if elapsed < 0 then
		anim.t = 0
		anim.p = 0

		return anim
	end

	if dur <= elapsed then
		ss.difficultyUnlockAnims[stage][difficulty] = nil

		return nil
	end

	anim.t = elapsed
	anim.p = math.max(0, math.min(1, elapsed / math.max(0.001, dur)))

	return anim
end

local sparkMesh = nil

local function getSparkMesh()
	if not sparkMesh then
		sparkMesh = love.graphics.newMesh({
			{
				-2,
				6,
				0,
				0,
				1,
				1,
				1,
				0
			},
			{
				2,
				6,
				0,
				0,
				1,
				1,
				1,
				0
			},
			{
				-4.1,
				14,
				0,
				0,
				1,
				1,
				1,
				0.7
			},
			{
				4.1,
				14,
				0,
				0,
				1,
				1,
				1,
				0.7
			},
			{
				-7.1,
				25,
				0,
				0,
				1,
				1,
				1,
				0.2
			},
			{
				7.1,
				25,
				0,
				0,
				1,
				1,
				1,
				0.2
			},
			{
				-10,
				36,
				0,
				0,
				1,
				1,
				1,
				0
			},
			{
				10,
				36,
				0,
				0,
				1,
				1,
				1,
				0
			}
		}, "strip", "static")
	end

	return sparkMesh
end

local function drawDifficultyUnlockFx(cx, cy, scaleX, scaleY, alpha, anim)
	if not difficultyLockAnimImg or not difficultyLockAnimQuads or not anim then
		return
	end

	local quad = difficultyLockAnimQuads[math.max(1, math.min(4, math.floor((anim.p or 0) * 4) + 1))]

	if not quad then
		return
	end

	local p = anim.p or 0
	local y = cy - math.floor(12 * (1 - (1 - p) * (1 - p)) + 0.5)
	local flashP = p < 0.15 and 1 or math.max(0, 1 - (p - 0.15) / 0.5)
	local mainAlpha = (alpha or 1) * (p > 0.64 and math.max(0, 1 - (p - 0.64) / 0.36) or 1)
	local sparkP = math.min(1, p / 0.95)
	local sparkAlpha = (alpha or 1) * math.max(0, 1 - sparkP * sparkP) * 1.25

	if sparkAlpha > 0.01 then
		local avgScale = (math.abs(scaleX) + math.abs(scaleY)) * 0.5
		local mesh = getSparkMesh()

		if mesh then
			local blendMode, blendAlphaMode = love.graphics.getBlendMode()

			love.graphics.setBlendMode("add", "alphamultiply")
			love.graphics.setColor(1, 1, 1, sparkAlpha * 0.75)

			local baseRot = sparkP * 1.2

			for i = 1, 7 do
				love.graphics.draw(mesh, cx, y, baseRot + (i - 1) * 2 * math.pi / 7, avgScale, avgScale)
			end

			love.graphics.setBlendMode(blendMode, blendAlphaMode)
		end
	end

	love.graphics.setColor(1, 1, 1, mainAlpha)

	local bounce = math.sin(math.min(1, p / 0.26) * math.pi)
	local bounceY = math.floor(2 * bounce + 0.5)
	local scaleFactor = 2.2 * (1 + 0.18 * bounce + 0.035 * math.sin(p * math.pi * 10) * math.max(0, 1 - p * 1.8))

	love.graphics.draw(difficultyLockAnimImg, quad, cx, y + bounceY, 0, scaleX * scaleFactor, scaleY * scaleFactor, 8, 8)

	if flashShader and flashP > 0.01 then
		flashShader:send("mixFactor", 1)
		love.graphics.setShader(flashShader)
		love.graphics.setBlendMode("add", "alphamultiply")
		love.graphics.setColor(1, 1, 1, (alpha or 1) * flashP)
		love.graphics.draw(difficultyLockAnimImg, quad, cx, y + bounceY, 0, scaleX * scaleFactor, scaleY * scaleFactor, 8, 8)
		love.graphics.setBlendMode("alpha")
		love.graphics.setShader()
	end
end

local function drawMedal(difficulty, cx, cy, alpha, opts)
	local img = medalImageFor(difficulty)

	if not img then
		return
	end

	local imgW, imgH = img:getDimensions()

	opts = opts or {}

	local scale = 1.8 * (opts.scaleMul or 1)
	local alphaEff = (alpha or 1) * (opts.alphaMul or 1)

	if opts.whiteMix and opts.whiteMix > 0 and flashShader then
		flashShader:send("mixFactor", math.max(0, math.min(1, opts.whiteMix)))
		love.graphics.setShader(flashShader)
	end

	love.graphics.setColor(1, 1, 1, alphaEff)
	love.graphics.draw(img, cx, cy, 0, scale, scale, imgW * 0.5, imgH * 0.5)

	if opts.whiteMix and opts.whiteMix > 0 and flashShader then
		love.graphics.setShader()
	end

	if opts.flashAlpha and opts.flashAlpha > 0 and flashShader then
		local blendMode, blendAlphaMode = love.graphics.getBlendMode()

		love.graphics.setBlendMode("add", "alphamultiply")
		flashShader:send("mixFactor", 1)
		love.graphics.setShader(flashShader)
		love.graphics.setColor(1, 1, 1, opts.flashAlpha * (alpha or 1))
		love.graphics.draw(img, cx, cy, 0, scale, scale, imgW * 0.5, imgH * 0.5)
		love.graphics.setShader()
		love.graphics.setBlendMode(blendMode, blendAlphaMode)
	end
end

local function drawMedalTransformed(difficulty, tx, ty, rot, scaleX, scaleY, cx, cy, alpha, opts)
	if not medalImageFor(difficulty) then
		return
	end

	opts = opts or {}

	love.graphics.push()
	love.graphics.translate(tx, ty)
	love.graphics.rotate(rot or 0)
	love.graphics.scale(scaleX or 1, scaleY or scaleX or 1)
	drawMedal(difficulty, cx + (opts.offsetX or 0), cy + (opts.offsetY or 0), alpha, opts)
	love.graphics.pop()
end

function M.toggleDebugUnlockPanel()
	if M.stageSelect and M.stageSelect.active then
		M.stageSelect.showDebugUnlockPanel = not M.stageSelect.showDebugUnlockPanel
	end
end

function M.applyDevUpgradePreset(stage, mode)
	if not M.stageSelect then
		return nil
	end

	stage = math.max(1, math.min(6, math.floor(tonumber(stage) or 1)))

	local full = mode == "full"
	local ss = M.stageSelect

	ss.clearedDifficulties = {}
	ss.unlockedStages = ss.unlockedStages or {}
	ss.unlockedDifficulties = ss.unlockedDifficulties or {}

	for i = 1, 6 do
		ss.unlockedStages[i] = i <= stage

		if i < stage then
			ss.clearedDifficulties[i] = {
				true,
				true,
				full or nil
			}
			ss.unlockedDifficulties[i] = {
				true,
				true,
				true
			}
		elseif i == stage then
			ss.unlockedDifficulties[i] = {
				true,
				true,
				false
			}
		else
			ss.unlockedDifficulties[i] = {
				true,
				false,
				false
			}
		end
	end

	local result = require("src.ui.upgrade").devPreset(stage, mode)

	if not full then
		M.setOriginiteAmount(result.left)
	end

	ss.debugPresetNote = string.format("S%d %s: %d nodes, %d / %s", stage, full and "full" or "tight", result.bought, result.spent, full and "-" or tostring(result.budget))

	local saveFn = rawget(_G, "saveCurrentProgressNow")

	if saveFn then
		pcall(saveFn, {
			captureRun = false
		})
	end

	return result
end

local function drawStageSelect(uiArg)
	local ss = M.stageSelect

	if not ss or not ss.active then
		return
	end

	if not uiArg or not uiArg.virtual then
		return
	end

	love.graphics.setStencilTest()
	love.graphics.setShader()

	local screenW = uiArg.virtual.W
	local screenH = uiArg.virtual.H
	local selectedStage = ss.selectedStage
	local fade = clamp(1 - (M._menuFadeAlpha or 0), 0, 1)

	if fade > 0 then
		love.graphics.setColor(0, 0, 0, 0.65 * fade)
		love.graphics.rectangle("fill", 0, 0, screenW, screenH)
	end

	local winY = math.floor((ss.y or 0) + 0.5)

	if backButtonImg and ss.back and clamp(ss.back.alpha or 0, 0, 1) > 0.001 then
		local backAlpha = clamp(ss.back.alpha or 0, 0, 1)
		local drawScale = ss.back._drawScale or ss.back.scale or 0.9
		local imgW, imgH = backButtonImg:getDimensions()
		local centerX, centerY = 60, 60
		local rectW = imgW * drawScale
		local rectH = imgH * drawScale

		ss.back.rect = {
			x = centerX - rectW / 2,
			y = centerY - rectH / 2,
			w = rectW,
			h = rectH
		}

		love.graphics.setColor(1, 1, 1, backAlpha)
		love.graphics.draw(backButtonImg, centerX, centerY, 0, drawScale, drawScale, imgW / 2, imgH / 2)
	end

	require("src.ui.ranking").drawMenuCrown(ss.selectedStage, not M.isEndlessWindow())

	if stageWindowImg then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(stageWindowImg, 0, winY)
	end

	local cardsCfg = uiArg and uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.stageCards or nil

	if stageCardImg and stageCardAltImg and stageWindowImg and (cardsCfg == nil or cardsCfg.enabled ~= false) then
		local winW = stageWindowImg:getWidth()
		local winH = stageWindowImg:getHeight()
		local virtH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
		local windowAlpha = clamp(((ss.y or 0) + virtH) / math.max(1, virtH), 0, 1)

		if windowAlpha > 0.001 then
			local uiScale = uiArg and uiArg.scale or 1
			local cardW = stageCardImg:getWidth()
			local cardH = stageCardImg:getHeight()
			local cols = 3
			local marginX = math.floor(math.min(64 * uiScale, winW * 0.12) + 0.5)
			local marginTop = math.floor(math.min(220 * uiScale, winH * 0.4) + 0.5)
			local gap = math.floor((cardsCfg and cardsCfg.gapPx or 18) * uiScale + 0.5)
			local layoutScale = 1
			local x0 = math.floor(marginX + (math.max(1, winW - marginX * 2) - (cols * cardW * layoutScale + (cols - 1) * gap)) * 0.5 + math.floor((cardsCfg and cardsCfg.offsetX or 0) * uiScale + 0.5) + 0.5)
			local y0 = math.floor(winY + marginTop + (math.max(1, winH - marginTop - math.floor(math.min(70 * uiScale, winH * 0.14) + 0.5)) - cardH * layoutScale) * 0.5 + math.floor((cardsCfg and cardsCfg.offsetY or 0) * uiScale + 0.5) + 0.5)

			love.graphics.stencil(function()
				love.graphics.rectangle("fill", 0, winY, screenW, screenH)
			end, "replace", 1)
			love.graphics.setStencilTest("greater", 0)

			for _, layer in ipairs(pageSlideLayers(uiArg, ss, {
				cardW = cardW,
				cardH = cardH,
				cols = cols,
				gap = gap,
				scale = layoutScale
			})) do
				local layerPage = layer.page or stagePage(ss)
				local layerScale = layer.scale or 1
				local cardAlpha = windowAlpha * (layer.alpha or 1)

				love.graphics.setColor(1, 1, 1, cardAlpha)

				for j = 0, cols - 1 do
					local idx = j + 1
					local stageKey = (layerPage - 1) * 3 + j + 1
					local cardX = x0 + j * (cardW * layoutScale + gap) + (layer.x or 0)
					local cardImg = j == 0 and stageCardImg or stageCardAltImg
					local hoverP = ss and ss.hoverProg and ss.hoverProg[idx] or 0
					local pressP = ss and ss.pressedProg and ss.pressedProg[idx] or 0
					local baseScale = layoutScale * (1 + 0.08 * hoverP) * (1 - 0.1 * pressP)
					local shakeX = 0

					if ss and ss.shakeFeedbacks and ss.shakeFeedbacks[idx] and ss.shakeFeedbacks[idx] > 0 then
						local shakeT = 0.28 - ss.shakeFeedbacks[idx]

						shakeX = math.sin(shakeT * 58) * 2.5 * (1 - math.min(1, shakeT / 0.28))
					end

					local scaleMulX, scaleMulY = 1, 1
					local rot, offX, offY, pivotAdj, dropAdj = 0, 0, 0, 0, 0
					local unlockAnim = ss and ss.unlockAnims and ss.unlockAnims[stageKey]

					if (not _G.isDemoContentLocked or not _G.isDemoContentLocked(stageKey, 1)) and unlockAnim and unlockAnim.active then
						local t = unlockAnim.t

						if t < 0.35 then
							local grow = 0.22 * math.sin(t / 0.35 * math.pi * 0.5)

							scaleMulX = 1 + grow
							scaleMulY = 1 + grow
						elseif t < 0.45 then
							local u = (t - 0.35) / 0.1
							local grow = 0.22 * (1 - u * u)

							scaleMulX = 1 + grow
							scaleMulY = 1 + grow
						else
							local u = (t - 0.45) / 0.38

							if u < 1 then
								local wob = 0.16 * math.exp(-6.5 * u) * math.sin(u * math.pi * 2.2)

								scaleMulX = 1 + wob
								pivotAdj = cardH * baseScale * wob * 0.5
								dropAdj = math.min(0, -12 * math.exp(-6 * u) * math.sin(u * math.pi * 2.2))
							end

							if u < 0.35 then
								local decay = (1 - u / 0.35) ^ 2

								rot = math.sin(u * 65) * 0.08 * decay
								offX = math.cos(u * 65 * 1.2) * 14 * decay
								offY = math.abs(math.sin(u * 65 * 0.8)) * 8 * decay
							end
						end
					end

					local drawScaleX = baseScale * scaleMulX * layerScale
					local drawScaleY = baseScale * scaleMulY * layerScale
					local cx = cardX + cardW * layoutScale * 0.5 + shakeX + offX
					local cy = y0 + (layer.y or 0) + cardH * layoutScale * 0.5 + offY + pivotAdj + dropAdj
					local flash = false
					local flashAmt = 0

					if unlockAnim and unlockAnim.active then
						local t = unlockAnim.t

						if t < 0.35 + 0.1 then
							flash = true
							flashAmt = math.min(1, t / 0.25) -- [?]
						elseif t < 0.45 + 0.48 then
							flash = true
							flashAmt = 1 - (t - 0.45) / 0.48
						end
					end

					local artImg = stageArtFor(stageKey)

					if artImg then
						local artW = artImg:getWidth()
						local artH = artImg:getHeight()
						local shaderSet = false

						if flash and flashShader then
							flashShader:send("mixFactor", flashAmt)
							love.graphics.setShader(flashShader)

							shaderSet = true
						elseif not isStageUnlocked(stageKey) and (not unlockAnim or not unlockAnim.active) and silhouetteShader then
							love.graphics.setShader(silhouetteShader)
							silhouetteShader:send("time", love.timer.getTime() % 10000)
							silhouetteShader:send("tintColor", {
								0.38,
								0.22,
								0.55,
								1
							})

							shaderSet = true
						end

						love.graphics.setColor(1, 1, 1, cardAlpha)
						love.graphics.draw(artImg, cx, cy, rot, drawScaleX, drawScaleY, artW * 0.5, artH * 0.5)

						if shaderSet then
							love.graphics.setShader()
						end
					end

					love.graphics.setColor(1, 1, 1, cardAlpha)
					love.graphics.draw(cardImg, cx, cy, rot, drawScaleX, drawScaleY, cardW * 0.5, cardH * 0.5)

					if M.isEndlessWindow() then
						M._drawEndlessStageBest(stageKey, cx, cy, rot, drawScaleX, drawScaleY, cardW, cardH, cardAlpha)
					elseif M.isStageCleared and M.isStageCleared(stageKey) then
						local medalOffX = -cardW * 0.5 + 21
						local medalOffY = -cardH * 0.5 + 24
						local medalStep = 25

						for difficulty = 1, 3 do
							if difficultyCleared(stageKey, difficulty) then
								local canReveal = cardAlpha >= 0.98 and ss.phase ~= "leave" and ss.diffActive ~= true
								local pending = hasPendingMedalReveal(stageKey, difficulty)
								local anim = nil

								if not pending or canReveal then
									anim = clearMedalAnim(stageKey, difficulty)
								end

								local medalOpts = nil

								if not pending or canReveal then
									if anim then
										local p = anim.p or 0
										local q1 = math.max(0, math.min(1, (p - 0.55) / 0.22))
										local q2 = math.max(0, math.min(1, (p - 0.66) / 0.34))
										local flashPeak = math.max(0, 1 - math.abs(p - 0.58) / 0.18)

										medalOpts = {
											offsetY = -12 * (1 - (1 - (1 - math.min(1, p / 0.62)) ^ 3)) + -7 * math.exp(-6 * q2) * math.sin(q2 * math.pi * 3.2),
											scaleMul = 1 + 0.26 * math.sin(math.min(1, p / 0.62) * math.pi) - 0.13 * math.exp(-5 * q1) * math.sin(q1 * math.pi),
											alphaMul = math.min(1, p * 5),
											whiteMix = math.max(flashPeak * 0.96, math.max(0, 1 - p / 0.38) * 0.5),
											flashAlpha = flashPeak * 0.78
										}
									end
								end

								drawMedalTransformed(difficulty, cx, cy, rot, drawScaleX, drawScaleY, medalOffX + (difficulty - 1) * medalStep, medalOffY, cardAlpha, medalOpts)
							end
						end
					end

					if fontMain then
						local savedFont = love.graphics.getFont()

						love.graphics.setFont(fontMain)

						local titleDef = stageTitleDefFor(uiArg, stageKey)

						if not titleDef or titleDef.enabled ~= false then
							local titleText = stageNameText(uiArg, stageKey)
							local titleScale = tonumber(titleDef and titleDef.scale or 1.15) or 1.15
							local titleBase = baseScale * layerScale
							local titleUiScale = uiArg and uiArg.scale or 1
							local titleOffX = (tonumber(titleDef and titleDef.offsetX or 0) or 0) * titleUiScale * titleBase * scaleMulX
							local titleOffY = ((tonumber(titleDef and titleDef.yPx or 194) or 194) * layoutScale + (tonumber(titleDef and titleDef.offsetY or 0) or 0) * titleUiScale - cardH * layoutScale * 0.5) * titleBase * scaleMulY

							love.graphics.setColor(1, 1, 1, cardAlpha)

							local textFit = require("src.ui.widgets").text_fit
							local fitW = math.max(16, ((stageCardImg and stageCardImg:getWidth() or 91) - 12) * layoutScale - 10)

							love.graphics.push()
							love.graphics.translate(math.floor(cx + titleOffX * math.cos(rot) - titleOffY * math.sin(rot) + 0.5), math.floor(cy + titleOffX * math.sin(rot) + titleOffY * math.cos(rot) + 0.5))
							love.graphics.rotate(rot)
							love.graphics.scale(titleBase * scaleMulX, titleBase * scaleMulY)
							textFit.draw(textFit.fit(titleText, fitW, fontMain, {
								maxLines = 2,
								maxH = 20,
								scale = titleScale,
								steps = {
									1
								}
							}), -math.floor(fitW * 0.5 + 0.5), math.floor(fontMain:getHeight() * titleScale * 0.5 - 11 + 0.5), fitW, 22, {
								lineGap = 2,
								align = "center",
								key = "stage_title:" .. titleText
							})
							love.graphics.pop()
						end

						love.graphics.setFont(savedFont)
						love.graphics.setColor(1, 1, 1, cardAlpha)
					end
				end
			end

			love.graphics.setStencilTest()
			love.graphics.setColor(1, 1, 1, 1)

			if ss and ss.hoveredIndex and ss.stageRects and ss.stageRects[ss.hoveredIndex] and not isStageUnlocked(ss.stageRects[ss.hoveredIndex].stageKey or stageIndexFor(ss, ss.hoveredIndex)) and ss.stageRects and ss.stageRects[ss.hoveredIndex] then
				drawStageLockedHint(uiArg, ss.stageRects[ss.hoveredIndex], (ss.hoverProg and ss.hoverProg[ss.hoveredIndex] or 1) * windowAlpha, stageIndexFor(ss, ss.hoveredIndex))
			end
		end
	end

	local arrowRect = nil

	if arrowImg and stageTitleImg and not ss.diffActive then
		arrowRect = stageTitleLayout(uiArg, ss, stageCardsLayout(uiArg, ss, winY))
	end

	if arrowRect and (ss.pageSlideT or 0) <= 0 then
		ss.pageArrow = ss.pageArrow or {
			scale = 1
		}
		ss.pageArrow.rect = arrowRect

		local virtH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
		local arrowScale = ss.pageArrow.scale or 1
		local imgW, imgH = arrowImg:getDimensions()

		love.graphics.setColor(1, 1, 1, clamp(((ss.y or 0) + virtH) / math.max(1, virtH), 0, 1))
		love.graphics.draw(arrowImg, arrowRect.cx, arrowRect.cy, 0, arrowRect.scale * arrowScale * arrowRect.dir, arrowRect.scale * arrowScale, imgW * 0.5, imgH * 0.5)
		love.graphics.setColor(1, 1, 1, 1)
	end

	local layout = stageCardsLayout(uiArg, ss, winY)

	if layout and not ss.diffActive then
		local virtH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
		local dotsAlpha = clamp(((ss.y or 0) + virtH) / math.max(1, virtH), 0, 1) * (ss.titleAlpha or 1)

		if dotsAlpha > 0.001 then
			local pages = math.max(1, stagePageCount())
			local dotsY = layout.y0 + layout.cardH * layout.scale + math.floor(12 * (uiArg and uiArg.scale or 1) + 0.5)
			local trackW = pages * 18
			local trackH = pages
			local trackX = math.floor(layout.x0 + ((layout.cols or 3) * layout.cardW * layout.scale + ((layout.cols or 3) - 1) * layout.gap) * 0.5 - trackW * 0.5 + 0.5)

			love.graphics.setColor(0.34, 0.34, 0.34, dotsAlpha * 0.9)
			love.graphics.rectangle("fill", trackX, math.floor(dotsY - trackH * 0.5 + 0.5), trackW, trackH)

			local thumbW = pages * 6
			local thumbH = trackH

			love.graphics.setColor(0.78, 0.78, 0.78, dotsAlpha)
			love.graphics.rectangle("fill", math.floor(trackX + (trackW - thumbW) * clamp((stagePage(ss) - 1) / 1, 0, 1) + 0.5), math.floor(dotsY - thumbH * 0.5 + 0.5), thumbW, thumbH)
			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	local titleCfg = uiArg and uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.title or nil

	if stageTitleImg and titleCfg and titleCfg.enabled ~= false then
		local virtH = uiArg and uiArg.virtual and uiArg.virtual.H or 720
		local titleScale = tonumber(titleCfg.spriteScale or titleCfg.scale or 1) or 1
		local titleImgW, titleImgH = stageTitleImg:getDimensions()
		local titleY = winY + math.floor((titleCfg.yFrac or 0.18) * (stageWindowImg and stageWindowImg.getHeight and stageWindowImg:getHeight() or screenH) + 0.5)

		love.graphics.setColor(1, 1, 1, clamp(((ss.y or 0) + virtH) / math.max(1, virtH), 0, 1) * (ss.titleAlpha or 1))
		love.graphics.draw(stageTitleImg, math.floor(screenW * 0.5 + (titleCfg.offsetX or 0) + 0.5), math.floor(titleY + (titleCfg.offsetY or 0) + 0.5), 0, titleScale, titleScale, titleImgW * 0.5, 0)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if stageWindowRopeImg then
		local ropeY = 0

		if uiArg and uiArg.pauseOverlay and uiArg.pauseOverlay.ropeYOffsetPx ~= nil then
			ropeY = uiArg.pauseOverlay.ropeYOffsetPx
		elseif ui and ui.pauseOverlay and ui.pauseOverlay.ropeYOffsetPx ~= nil then -- [?]
			ropeY = ui.pauseOverlay.ropeYOffsetPx
		end

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(stageWindowRopeImg, 0, winY + math.floor(ropeY + 0.5))
	end

	love.graphics.setColor(1, 1, 1, 1)

	if ss.diffY and ss.diffY < screenH then
		local diffP = clamp((screenH - ss.diffY) / screenH, 0, 1)
		local lang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"
		local titleImg = titleBackgroundImg
		local perStage = false

		if stageTitleImgs[math.floor(tonumber(selectedStage or 0) or 0)] then
			titleImg = stageTitleImgs[math.floor(tonumber(selectedStage or 0) or 0)]
			perStage = true
		end

		if titleImg then
			local imgW, imgH = titleImg:getDimensions()
			local titleScale = 1
			local centerW = uiArg.virtual and uiArg.virtual.W or stageWindowImg and stageWindowImg:getWidth() + 100 or 1280
			local titleX = math.floor((centerW - imgW * titleScale) / 2)
			local targetY = tonumber((uiArg and uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.difficultyTitle or {}).targetY) or 25
			local titleY = targetY
			local titleAlpha = diffP
			local titleShown = ss.diffActive or difficultyTitleAnim.state == "anim" or difficultyTitleAnim.state == "idle"

			if perStage and titleShown then
				titleY = math.floor((difficultyTitleAnim.y or titleY) + 0.5)
				titleAlpha = animAlpha(difficultyTitleAnim) * diffP
			end

			if titleShown or not perStage then
				love.graphics.setColor(1, 1, 1, titleAlpha)
				love.graphics.draw(titleImg, titleX, titleY, 0, titleScale, titleScale)
			end

			if not perStage then
				local names = (uiArg and uiArg.stageSelectOverlay or {}).stageNames or {}
				local stageIdx = selectedStage or 1
				local stageText = language.getText("menu_stage_name_" .. tostring(stageIdx), lang)

				if stageText == "menu_stage_name_" .. tostring(stageIdx) then
					stageText = names[stageIdx] or "STAGE " .. tostring(stageIdx)
				end

				local font = fontMain or love.graphics.getFont()

				love.graphics.setFont(font)

				local nameScale = 1.15

				love.graphics.print(stageText, math.floor(titleX + (imgW * titleScale - font:getWidth(stageText) * nameScale) / 2), math.floor(titleY + (imgH * titleScale - font:getHeight() * nameScale) / 2), 0, nameScale, nameScale)
				love.graphics.setFont(love.graphics.getFont())
			end
		end

		local diffLayout = difficultyCardsLayout(uiArg, 0)

		if diffLayout then
			local cardW = diffLayout.cardW
			local cardH = diffLayout.cardH
			local dScale = diffLayout.scale
			local gap = diffLayout.gap
			local lockedHintInfo = nil

			for i = 1, 3 do
				local cardImg = M._diffCard(i)

				if cardImg then
					local cardX = diffLayout.x0 + (i - 1) * (cardW * dScale + gap)
					local cardY = diffLayout.y0
					local appearP = ss.diffAppearProg and ss.diffAppearProg[i] or 0
					local hoverP = ss.diffHoverProg and ss.diffHoverProg[i] or 0
					local pressP = ss.diffPressedProg and ss.diffPressedProg[i] or 0
					local bounce = 0

					if appearP > 0 then
						bounce = 1 - math.exp(-6.5 * appearP) * math.cos(2.5 * math.pi * appearP)
					end

					local wobble = 1 + math.exp(-4 * appearP) * 0.4 * math.sin(appearP * 15)
					local hoverScale = (1 + 0.08 * hoverP) * (1 - 0.1 * pressP)
					local scaleX = dScale * bounce * hoverScale * (2 - wobble)
					local scaleY = dScale * bounce * hoverScale * wobble
					local shakeX = 0

					if ss and ss.diffShakeFeedbacks and ss.diffShakeFeedbacks[i] and ss.diffShakeFeedbacks[i] > 0 then
						local shakeT = 0.28 - ss.diffShakeFeedbacks[i]

						shakeX = math.sin(shakeT * 58) * 2.5 * (1 - math.min(1, shakeT / 0.28))
					end

					local cx = cardX + cardW * dScale * 0.5 + shakeX
					local cy = cardY + cardH * dScale * 0.5
					local alphaP = clamp(appearP * 8, 0, 1)

					if not ss.diffActive then
						alphaP = clamp(appearP * 100, 0, 1)
					end

					local stage = ss.selectedStage or 1
					local endless = M.isEndlessWindow()
					local demoLocked = _G.isDemoContentLocked and _G.isDemoContentLocked(stage, i)
					local locked = not endless and (demoLocked or not isDifficultyUnlocked(stage, i))
					local pendingUnlock = hasPendingDifficultyUnlock(stage, i)
					local unlockAnim = not locked and not endless and (ss.diffActive == true and (ss.diffAppearProg and ss.diffAppearProg[1] or 0) >= 1 and (ss.diffAppearProg and ss.diffAppearProg[2] or 0) >= 1 and (ss.diffAppearProg and ss.diffAppearProg[3] or 0) >= 1) and difficultyUnlockAnim(stage, i) or nil
					local animP = unlockAnim and (unlockAnim.p or 0) or 0
					local grayed = locked or not locked and not endless and pendingUnlock or unlockAnim ~= nil

					if locked and ss.diffHoverIdx == i and diffP * alphaP > 0.05 then
						lockedHintInfo = {
							x = cx - cardW * math.abs(scaleX) * 0.5,
							y = cy - cardH * math.abs(scaleY) * 0.5,
							w = cardW * math.abs(scaleX),
							h = cardH * math.abs(scaleY),
							alpha = diffP * alphaP,
							fullVersion = demoLocked == true
						}
					end

					if not grayed then
						love.graphics.setColor(1, 1, 1, diffP * alphaP)
					else
						local gray = 0.4 + 0.6 * (unlockAnim and math.max(0, math.min(1, animP)) or 0)

						love.graphics.setColor(gray, gray, gray, diffP * alphaP)
					end

					love.graphics.draw(cardImg, cx, cy, 0, scaleX, scaleY, cardImg:getWidth() * 0.5, cardH * 0.5)

					if endless then
						M._drawEndlessCardRecord(stage, cardX + cardW * dScale * 0.5, cy, dScale, dScale, cardImg:getWidth(), cardH, diffP * alphaP, ss.diffHoverIdx == i)
					elseif not locked and M.isDifficultyCleared and M.isDifficultyCleared(ss.selectedStage or 1, i) then
						drawMedalTransformed(i, cx, cy, 0, scaleX, scaleY, cardW * 0.5 - 15, -cardH * 0.5 + 24, diffP * alphaP)
						M._drawCampaignRecord(stage, i, cardX + cardW * dScale * 0.5, cy, dScale, cardH, diffP * alphaP)
					end

					if (locked or pendingUnlock and not unlockAnim) and difficultyLockImg then
						local lockW, lockH = difficultyLockImg:getDimensions()

						love.graphics.setColor(1, 1, 1, diffP * alphaP)
						love.graphics.draw(difficultyLockImg, cx, cy + 3 * scaleY, 0, scaleX * 2.2, scaleY * 2.2, lockW * 0.5, lockH * 0.5)
					elseif unlockAnim then
						drawDifficultyUnlockFx(cx, cy + 3 * scaleY, scaleX, scaleY, diffP * alphaP, unlockAnim)
					end
				end
			end

			if lockedHintInfo then
				local hintLang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"

				M._drawLockedCardHint(uiArg, lockedHintInfo, lockedHintInfo.fullVersion and lockedHintText(hintLang) or language.getText("menu_difficulty_locked_hint", hintLang), lockedHintInfo.alpha)
			end
		end

		local save = M.getRunSave(ss.selectedStage)
		local saveLayout = runSaveSlotLayout(uiArg)

		if (save and (ss.diffActive or (tonumber(ss.saveSlotAppearProg or 0) or 0) > 0.001) and saveLayout or nil) and saveSlotImg then
			local appearP = tonumber(ss.saveSlotAppearProg or 0) or 0

			ss.saveSlotRect = ss.diffActive and appearP >= 0.35 and saveLayout or nil

			local bounce = 0

			if appearP > 0 then
				bounce = 1 - math.exp(-6.5 * appearP) * math.cos(2.5 * math.pi * appearP)
			end

			local alphaP = clamp(appearP * 8, 0, 1)

			if not ss.diffActive then
				alphaP = clamp(appearP * 100, 0, 1)
			end

			local alpha = diffP * alphaP
			local layoutScale = saveLayout.scale
			local motion = bounce * (1 + (ss.saveSlotHoverProg or 0) * 0.08) * (1 - (ss.saveSlotPressedProg or 0) * 0.1)
			local drawScale = layoutScale * motion
			local imgW, imgH = saveSlotImg:getDimensions()
			local centerX = saveLayout.x + saveLayout.w * 0.5
			local centerY = saveLayout.y + saveLayout.h * 0.5
			local drawX = saveLayout.x + saveLayout.w * 0.5 - imgW * layoutScale * 0.5
			local drawY = saveLayout.y + saveLayout.h * 0.5 - imgH * layoutScale * 0.5
			local lang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"
			local stageNum = math.max(1, math.floor(tonumber(save.stage or ss.selectedStage or 1) or 1))
			local diffIdx = math.max(1, math.min(3, math.floor(tonumber(save.difficulty or 1) or 1)))
			local stageKey = "menu_stage_name_" .. tostring(stageNum)
			local stageText = language.getText(stageKey, lang)

			if stageText == stageKey then
				stageText = "STAGE " .. tostring(stageNum)
			end

			local diffText = language.getText(({
				"difficulty_easy",
				"difficulty_normal",
				"difficulty_hard"
			})[diffIdx], lang)

			if M.isEndlessWindow() then
				diffText = language.getText("difficulty_endless", lang)
			end

			local titleText = language.getText("run_save_title", lang)
			local waveText = language.getText("run_save_wave", lang):gsub("{wave}", tostring(math.max(1, math.floor(tonumber(save.wave or 1) or 1))))
			local sep = " - "
			local stageLine = stageText .. sep .. diffText
			local savedFont = love.graphics.getFont()
			local font = fontMain or love.graphics.getFont()

			love.graphics.setFont(font)

			local cfg = uiArg.stageSelectOverlay and uiArg.stageSelectOverlay.runSaveSlot or {}
			local infoScale = tonumber(cfg.infoTextScale or (stageTitleDefFor(uiArg, stageNum) or {}).scale or 1.15) or 1.15
			local titleScale = infoScale
			local subScale = infoScale
			local rightX = drawX + imgW * (tonumber(cfg.textRightFrac or 0.963) or 0.963) * layoutScale
			local centerTitleY = drawY + imgH * (tonumber(cfg.titleCenterYFrac or 0.283) or 0.283) * layoutScale
			local titleTextY = centerTitleY - font:getHeight() * titleScale * 0.5
			local subY = drawY + imgH * (tonumber(cfg.subtitleCenterYFrac or 0.696) or 0.696) * layoutScale - font:getHeight() * infoScale * 0.5 + (tonumber(cfg.infoTextOffsetY or 0) or 0)
			local spriteScale = nil
			local spriteW = 0
			local titleH = font:getHeight() * titleScale
			local leftX = drawX + imgW * (tonumber(cfg.textLeftFrac or 0.226) or 0.226) * layoutScale
			local titleX = leftX
			local spriteX = leftX
			local spriteY = titleTextY

			if saveDataTitleImg then
				local spW, spH = saveDataTitleImg:getDimensions()

				spriteScale = tonumber(cfg.titleSpriteScale or 1.5) or 1.5
				spriteW = spW * spriteScale
				spriteX = titleX + (tonumber(cfg.titleSpriteOffsetX or 0) or 0)
				spriteY = centerTitleY - spH * spriteScale * 0.5 + (tonumber(cfg.titleSpriteOffsetY or 0) or 0)
			end

			local stageTextX = titleX + (tonumber(cfg.stageTextOffsetX or 0) or 0)
			local waveX = rightX - font:getWidth(waveText) * titleScale + (tonumber(cfg.waveTextOffsetX or 0) or 0)

			if stageTextX + font:getWidth(stageLine) * subScale > waveX - 6 then
				sep = ""
				stageLine = diffText
			end

			local function motionX(value)
				return centerX + (value - centerX) * motion
			end

			local function motionY(value)
				return centerY + (value - centerY) * motion
			end

			ss._runSaveTextDebug = {
				spriteX = motionX(drawX),
				spriteY = motionY(drawY),
				spriteW = imgW * drawScale,
				spriteH = imgH * drawScale,
				panelLeft = motionX(titleX),
				panelRight = motionX(rightX),
				topY = motionY(titleTextY),
				topH = titleH * motion,
				bottomY = motionY(subY),
				bottomH = font:getHeight() * subScale * motion,
				stageTextX = motionX(stageTextX),
				subtitleRight = motionX(stageTextX + font:getWidth(stageLine) * subScale),
				waveLeft = motionX(waveX),
				waveY = motionY(subY),
				motionScale = motion,
				titleTextScale = titleScale * motion,
				subtitleTextScale = subScale * motion,
				titleSpriteUsed = saveDataTitleImg ~= nil,
				titleSpriteX = motionX(spriteX),
				titleRight = motionX(spriteX + spriteW)
			}

			local function printText(text, x, y, printScale)
				love.graphics.push()
				love.graphics.translate(math.floor(x + 0.5), math.floor(y + 0.5))
				love.graphics.scale(printScale, printScale)
				love.graphics.print(text, 0, 0)
				love.graphics.pop()
			end

			local diffColor = (cfg.difficultyTextColors or {})[({
				"easy",
				"normal",
				"hard"
			})[diffIdx]] or ({
				{
					0.5607843137254902,
					0.8117647058823529,
					0.5294117647058824,
					1
				},
				{
					0.9098039215686274,
					0.7843137254901961,
					0.4588235294117647,
					1
				},
				{
					0.9098039215686274,
					0.47058823529411764,
					0.47058823529411764,
					1
				}
			})[diffIdx]

			if M.isEndlessWindow() then
				diffColor = require("src.game.endless").COLOR
			end

			local function printSub(x, y, printScale)
				love.graphics.push()
				love.graphics.translate(math.floor(x + 0.5), math.floor(y + 0.5))
				love.graphics.scale(printScale, printScale)
				love.graphics.setColor(0.84, 0.76, 0.66, alpha)
				love.graphics.print(stageText, 0, 0)
				love.graphics.setColor(diffColor[1] or 1, diffColor[2] or 1, diffColor[3] or 1, (diffColor[4] or 1) * alpha)
				love.graphics.print(sep .. diffText, font:getWidth(stageText), 0)
				love.graphics.pop()
			end

			love.graphics.push()
			love.graphics.translate(centerX, centerY)
			love.graphics.scale(motion, motion)
			love.graphics.translate(-centerX, -centerY)
			love.graphics.setColor(1, 1, 1, alpha)
			love.graphics.draw(saveSlotImg, math.floor(drawX + 0.5), math.floor(drawY + 0.5), 0, layoutScale, layoutScale)
			love.graphics.setColor(0.96, 0.9, 0.78, alpha)

			if not saveDataTitleImg or not spriteScale then
				printText(titleText, titleX, titleTextY, titleScale)
			else
				love.graphics.setColor(1, 1, 1, alpha)
				love.graphics.draw(saveDataTitleImg, math.floor(spriteX + 0.5), math.floor(spriteY + 0.5), 0, spriteScale, spriteScale)
				love.graphics.setColor(0.96, 0.9, 0.78, alpha)
			end

			love.graphics.setColor(0.84, 0.76, 0.66, alpha)
			printSub(stageTextX, subY, subScale)
			love.graphics.setColor(0.84, 0.76, 0.66, alpha)
			printText(waveText, waveX, subY, titleScale)
			love.graphics.pop()
			love.graphics.setFont(savedFont)
			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	if ss.machineActive or require("src.ui.flow").machine_select.isActive() then
		require("src.ui.flow").machine_select.draw(uiArg, assets, {
			font = fontMain,
			lockedHint = M._drawLockedCardHint
		})
	end

	if ss.showDebugUnlockPanel then
		local panelW = ss.diffActive and 660 or 760
		local panelH = ss.diffActive and 150 or 138
		local panelX = (screenW - panelW) * 0.5
		local panelY = 20

		love.graphics.setColor(0, 0, 0, 0.75)
		love.graphics.rectangle("fill", panelX, panelY, panelW, panelH, 6, 6)
		love.graphics.setLineWidth(1.5)
		love.graphics.setColor(0.4, 0.4, 0.4, 0.8)
		love.graphics.rectangle("line", panelX, panelY, panelW, panelH, 6, 6)

		local btnW = 200
		local btnH = 34
		local btnGap = 40
		local btnY = panelY + ((ss.diffActive and 92 or panelH) - 34) * 0.5
		local btn1X = panelX + (panelW - (btnW * 2 + btnGap)) * 0.5
		local btn2X = btn1X + btnW + btnGap
		local rawMouseX, rawMouseY = love.mouse.getPosition()
		local mouseX, mouseY = rawMouseX, rawMouseY

		if _G.toVirtual then
			mouseX, mouseY = _G.toVirtual(rawMouseX, rawMouseY)
		end

		local hover1 = btn1X <= mouseX and mouseX <= btn1X + btnW and btnY <= mouseY and mouseY <= btnY + btnH
		local hover2 = btn2X <= mouseX and mouseX <= btn2X + btnW and btnY <= mouseY and mouseY <= btnY + btnH

		if ss.diffActive then
			local stage = ss.selectedStage or 1
			local savedFont = love.graphics.getFont()
			local unlocked2 = isDifficultyUnlocked(stage, 2)

			love.graphics.setColor(hover1 and {
				0.3,
				0.35,
				0.4,
				0.9
			} or {
				0.15,
				0.15,
				0.15,
				0.8
			})
			love.graphics.rectangle("fill", btn1X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(unlocked2 and {
				0.2,
				0.8,
				0.2,
				0.9
			} or {
				0.8,
				0.2,
				0.2,
				0.9
			})
			love.graphics.rectangle("line", btn1X, btnY, btnW, btnH, 4, 4)
			love.graphics.setFont(fontResolver.developerFont(fontMain or love.graphics.getFont()))
			love.graphics.setColor(1, 1, 1, 1)

			local text1 = "일반: " .. (unlocked2 and "해금" or "잠김")

			love.graphics.print(text1, math.floor(btn1X + (btnW - love.graphics.getFont():getWidth(text1)) * 0.5 + 0.5), math.floor(btnY + (btnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

			local unlocked3 = isDifficultyUnlocked(stage, 3)

			love.graphics.setColor(hover2 and {
				0.3,
				0.35,
				0.4,
				0.9
			} or {
				0.15,
				0.15,
				0.15,
				0.8
			})
			love.graphics.rectangle("fill", btn2X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(unlocked3 and {
				0.2,
				0.8,
				0.2,
				0.9
			} or {
				0.8,
				0.2,
				0.2,
				0.9
			})
			love.graphics.rectangle("line", btn2X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(1, 1, 1, 1)

			local text2 = "어려움: " .. (unlocked3 and "해금" or "잠김")

			love.graphics.print(text2, math.floor(btn2X + (btnW - love.graphics.getFont():getWidth(text2)) * 0.5 + 0.5), math.floor(btnY + (btnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

			ss.debugMedalButtons = {}

			local medalBtnW = 180
			local medalBtnH = 28
			local medalGap = 18
			local medalY = panelY + 56
			local medalX0 = math.floor(panelX + (panelW - (180 * 3 + 18 * 2)) * 0.5 + 0.5)
			local medalLabels = {
				"쉬움 메달",
				"일반 메달",
				"어려움 메달"
			}

			for difficulty = 1, 3 do
				local bx = medalX0 + (difficulty - 1) * (medalBtnW + medalGap)
				local cleared = M.isDifficultyCleared and M.isDifficultyCleared(stage, difficulty)
				local hovered = bx <= mouseX and mouseX <= bx + medalBtnW and medalY <= mouseY and mouseY <= medalY + medalBtnH

				love.graphics.setColor(hovered and {
					0.3,
					0.35,
					0.4,
					0.92
				} or {
					0.15,
					0.15,
					0.15,
					0.84
				})
				love.graphics.rectangle("fill", bx, medalY, medalBtnW, medalBtnH, 4, 4)
				love.graphics.setColor(cleared and {
					0.75,
					0.62,
					0.28,
					0.95
				} or {
					0.45,
					0.38,
					0.48,
					0.95
				})
				love.graphics.rectangle("line", bx, medalY, medalBtnW, medalBtnH, 4, 4)
				love.graphics.setColor(1, 1, 1, 1)

				local label = medalLabels[difficulty] .. ": " .. (cleared and "획득" or "미획득")

				love.graphics.print(label, math.floor(bx + (medalBtnW - love.graphics.getFont():getWidth(label)) * 0.5 + 0.5), math.floor(medalY + (medalBtnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

				ss.debugMedalButtons[difficulty] = {
					x = bx,
					y = medalY,
					w = medalBtnW,
					h = medalBtnH,
					diffKey = difficulty,
					hovered = hovered
				}
			end

			ss.debugPresetButtons = {}

			local presetBtnW = 200
			local presetBtnH = 26
			local presetGap = 40
			local presetY = panelY + 94
			local presetX0 = math.floor(panelX + (panelW - (200 * 2 + 40)) * 0.5 + 0.5)
			local presetLabels = {
				"S" .. stage .. " 진입: 빠듯하게",
				"S" .. stage .. " 진입: 전부 구매"
			}

			for i, mode in ipairs({
				"tight",
				"full"
			}) do
				local bx = presetX0 + (i - 1) * (presetBtnW + presetGap)
				local hovered = mouseX >= bx and mouseX <= bx + presetBtnW and presetY <= mouseY and mouseY <= presetY + presetBtnH

				love.graphics.setColor(hovered and {
					0.3,
					0.35,
					0.4,
					0.92
				} or {
					0.15,
					0.15,
					0.15,
					0.84
				})
				love.graphics.rectangle("fill", bx, presetY, presetBtnW, presetBtnH, 4, 4)
				love.graphics.setColor(0.45, 0.62, 0.85, 0.95)
				love.graphics.rectangle("line", bx, presetY, presetBtnW, presetBtnH, 4, 4)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.print(presetLabels[i], math.floor(bx + (presetBtnW - love.graphics.getFont():getWidth(presetLabels[i])) * 0.5 + 0.5), math.floor(presetY + (presetBtnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

				ss.debugPresetButtons[i] = {
					x = bx,
					y = presetY,
					w = presetBtnW,
					h = presetBtnH,
					mode = mode
				}
			end

			if ss.debugPresetNote then
				love.graphics.setColor(0.85, 0.85, 0.85, 1)
				love.graphics.print(ss.debugPresetNote, math.floor(panelX + (panelW - love.graphics.getFont():getWidth(ss.debugPresetNote)) * 0.5 + 0.5), presetY + presetBtnH + 4)
			end

			if savedFont then
				love.graphics.setFont(savedFont)
			end
		else
			ss.debugMedalButtons = nil

			local savedFont = love.graphics.getFont()
			local unlocked2 = isStageUnlocked(2)

			love.graphics.setColor(hover1 and {
				0.3,
				0.35,
				0.4,
				0.9
			} or {
				0.15,
				0.15,
				0.15,
				0.8
			})
			love.graphics.rectangle("fill", btn1X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(unlocked2 and {
				0.2,
				0.8,
				0.2,
				0.9
			} or {
				0.8,
				0.2,
				0.2,
				0.9
			})
			love.graphics.rectangle("line", btn1X, btnY, btnW, btnH, 4, 4)
			love.graphics.setFont(fontResolver.developerFont(fontMain or love.graphics.getFont()))
			love.graphics.setColor(1, 1, 1, 1)

			local text1 = "스테이지 2: " .. (unlocked2 and "해금" or "잠김")

			love.graphics.print(text1, math.floor(btn1X + (btnW - love.graphics.getFont():getWidth(text1)) * 0.5 + 0.5), math.floor(btnY + (btnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

			local unlocked3 = isStageUnlocked(3)

			love.graphics.setColor(hover2 and {
				0.3,
				0.35,
				0.4,
				0.9
			} or {
				0.15,
				0.15,
				0.15,
				0.8
			})
			love.graphics.rectangle("fill", btn2X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(unlocked3 and {
				0.2,
				0.8,
				0.2,
				0.9
			} or {
				0.8,
				0.2,
				0.2,
				0.9
			})
			love.graphics.rectangle("line", btn2X, btnY, btnW, btnH, 4, 4)
			love.graphics.setColor(1, 1, 1, 1)

			local text2 = "스테이지 3: " .. (unlocked3 and "해금" or "잠김")

			love.graphics.print(text2, math.floor(btn2X + (btnW - love.graphics.getFont():getWidth(text2)) * 0.5 + 0.5), math.floor(btnY + (btnH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

			ss.debugMedalButtons = {}

			local rowH = 24
			local rowGap = 6
			local cellW = 72
			local cellGap = 8
			local labelW = 64
			local diffLabels = {
				"쉬움",
				"일반",
				"어려움"
			}
			local rowsY = panelY + 56
			local gridX0 = math.floor(panelX + (panelW - (64 + 72 * 3 + 8 * 2)) * 0.5 + 0.5)

			for stageRow = 1, 3 do
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.print("스테이지 " .. tostring(stageRow), gridX0, math.floor(rowsY + (stageRow - 1) * (rowH + rowGap) + 3 + 0.5))

				for difficulty = 1, 3 do
					local bx = gridX0 + labelW + (difficulty - 1) * (cellW + cellGap)
					local by = rowsY + (stageRow - 1) * (rowH + rowGap)
					local cleared = M.isDifficultyCleared and M.isDifficultyCleared(stageRow, difficulty)
					local hovered = bx <= mouseX and mouseX <= bx + cellW and by <= mouseY and mouseY <= by + rowH

					love.graphics.setColor(hovered and {
						0.3,
						0.35,
						0.4,
						0.92
					} or {
						0.15,
						0.15,
						0.15,
						0.84
					})
					love.graphics.rectangle("fill", bx, by, cellW, rowH, 4, 4)
					love.graphics.setColor(cleared and {
						0.75,
						0.62,
						0.28,
						0.95
					} or {
						0.45,
						0.38,
						0.48,
						0.95
					})
					love.graphics.rectangle("line", bx, by, cellW, rowH, 4, 4)
					love.graphics.setColor(1, 1, 1, 1)

					local label = diffLabels[difficulty] .. ":" .. (cleared and "획득" or "미획득")

					love.graphics.print(label, math.floor(bx + (cellW - love.graphics.getFont():getWidth(label)) * 0.5 + 0.5), math.floor(by + (rowH - love.graphics.getFont():getHeight()) * 0.5 + 0.5))

					ss.debugMedalButtons[#ss.debugMedalButtons + 1] = {
						x = bx,
						y = by,
						w = cellW,
						h = rowH,
						stageKey = stageRow,
						diffKey = difficulty,
						hovered = hovered
					}
				end
			end

			if savedFont then
				love.graphics.setFont(savedFont)
			end
		end

		ss.debugButtons = ss.debugButtons or {}
		ss.debugButtons[1] = {
			stageKey = 2,
			x = btn1X,
			y = btnY,
			w = btnW,
			h = btnH,
			hovered = hover1
		}
		ss.debugButtons[2] = {
			stageKey = 3,
			x = btn2X,
			y = btnY,
			w = btnW,
			h = btnH,
			hovered = hover2
		}
	end
end

local function drawParticles(viewW, viewH)
	local scale = viewH / 720
	local spanW = 1280 * scale
	local size = math.max(1, math.floor(stagePageCount() * particleSizeMul * scale + 0.5))
	local blendMode, blendAlphaMode = love.graphics.getBlendMode()

	for _, particle in ipairs(bgParticles) do
		local py = math.floor(math.floor(particle.y) * scale + 0.5)
		local px = math.floor(particle.x) * scale % spanW - spanW

		while viewW > px do
			local drawX = math.floor(px + 0.5)

			if not particle.glow then
				love.graphics.setColor(1, 0.95, 0.8, clamp(particle.alpha + math.sin(particle.t * 2) * 0.1, 0.06, 1))
				love.graphics.rectangle("fill", drawX, py, size, size)
			else
				local glowAlpha = clamp((particle.alpha or 0.5) * (0.52 + 0.48 * math.sin(particle.t * 2.6 + (particle.phase or 0))), 0.08, 1)

				love.graphics.setBlendMode("add", "alphamultiply")

				for dy = -1, 1 do
					for dx = -1, 1 do
						local rx = drawX + dx * size
						local ry = py + dy * size
						local dist = math.abs(dx) + math.abs(dy)

						if dist == 0 then
							love.graphics.setColor(1, 0.95, 0.82, glowAlpha * 0.5)
						elseif dist == 1 then
							love.graphics.setColor(1, 0.78, 0.42, glowAlpha * 0.27)
						else
							love.graphics.setColor(1, 0.72, 0.38, glowAlpha * 0.13)
						end

						love.graphics.rectangle("fill", rx, ry, size, size)
					end
				end

				love.graphics.setBlendMode(blendMode, blendAlphaMode)
			end

			px = px + spanW
		end
	end

	love.graphics.setBlendMode(blendMode, blendAlphaMode)
end

function M.drawBackground(viewW, viewH)
	if not assetsLoaded then
		ensureAssetsLoaded()
	end

	local bg = constants.colors.bg

	love.graphics.setColor(bg[1], bg[2], bg[3], 1)
	love.graphics.rectangle("fill", 0, 0, viewW, viewH)
	love.graphics.setColor(1, 1, 1, 1)

	if cloudShader then
		cloudShader:send("time", love.timer.getTime() % 100)
		love.graphics.setShader(cloudShader)
	end

	for _, layer in ipairs(bgLayers) do
		local img = layer.img
		local imgW, imgH = img:getDimensions()

		if imgW > 0 and imgH > 0 then
			if layer.sheetAnim and layer.quads then
				local frameW = layer.frameW or math.floor(imgW / (layer.frameCount or 1))
				local frameH = layer.frameH or imgH
				local quad = layer.quads[clamp(layer.frameIndex or 1, 1, layer.frameCount or 1)]

				if quad then
					if not layer.splitComposite or not layer.compositeW or not layer.compositeH then
						local coverScale = math.max(viewW / frameW, viewH / frameH)

						love.graphics.draw(img, quad, math.floor((viewW - frameW * coverScale) * 0.5 + 0.5), math.floor((viewH - frameH * coverScale) * 0.5 + 0.5), 0, coverScale, coverScale)
					else
						local compW = layer.compositeW
						local compH = layer.compositeH
						local coverScale = math.max(viewW / compW, viewH / compH)

						love.graphics.draw(img, quad, math.floor((viewW - compW * coverScale) * 0.5 + 0.5) + math.floor((layer.offsetXInComposite or 0) * coverScale + 0.5), math.floor((viewH - compH * coverScale) * 0.5 + 0.5), 0, coverScale, coverScale)
					end
				end
			elseif layer.scrollMatchComposite then
				local compH = layer.compositeH or 286
				local coverScale = math.max(viewW / (layer.compositeW or 519), viewH / compH)
				local drawY = math.floor((viewH - compH * coverScale) * 0.5 + 0.5)
				local tileW = math.max(1, math.floor(imgW * coverScale + 0.5))
				local step = math.floor(imgW * coverScale)
				local startX = -tileW + math.floor(((layer.x or 0) % imgW + imgW) % imgW * coverScale + 0.5) % tileW
				local limit = math.ceil(viewW + tileW + math.max(1, tileW - 1))

				while startX < limit do
					love.graphics.draw(img, startX, drawY, 0, coverScale, coverScale)

					startX = startX + step
				end
			elseif layer.fullscreenCover then
				local coverScale = math.max(viewW / imgW, viewH / imgH)

				love.graphics.draw(img, math.floor((viewW - imgW * coverScale) * 0.5 + 0.5), math.floor((viewH - imgH * coverScale) * 0.5 + 0.5), 0, coverScale, coverScale)
			else
				local coverScale = viewH / imgH
				local tileW = imgW * coverScale
				local startX = -tileW + layer.x * coverScale % tileW

				while viewW > startX do
					love.graphics.draw(img, startX, 0, 0, coverScale, coverScale)

					startX = startX + tileW
				end
			end
		end
	end

	love.graphics.setShader()
	drawParticles(viewW, viewH)
end

function M.drawCurrency(uiArg)
	local screenW = uiArg.virtual.W
	local fontTitle = uiArg.fontTitle or love.graphics.getFont()

	if originiteIcon then
		local imgW, imgH = originiteIcon:getDimensions()
		local imgScale = 1.5
		local rightPad = 20
		local gap = 10
		local amountText = tostring(math.floor(originiteDisplay))
		local font = fontMain or fontLine or fontTitle

		love.graphics.setFont(font)

		local textScale = 1.1
		local amountW = font:getWidth(amountText) * textScale
		local textX = screenW - rightPad - (imgW * imgScale + gap + amountW)
		local topY = rightPad
		local fontH = font:getHeight()
		local textY = topY + (imgH * imgScale - fontH * textScale) / 2

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(originiteIcon, math.floor(textX), math.floor(topY), 0, imgScale, imgScale)
		love.graphics.print(amountText, math.floor(textX + imgW * imgScale + gap), math.floor(textY), 0, textScale, textScale)

		for _, ft in ipairs(floatingTexts) do
			love.graphics.setColor(ft.color[1], ft.color[2], ft.color[3], clamp(tonumber(ft.alpha or 1 - ft.t / (ft.dur or 1)) or 1, 0, 1))
			love.graphics.print(ft.text, math.floor(textX + imgW * imgScale + gap + amountW - font:getWidth(ft.text) * textScale + (ft.xOffset or 0)), math.floor(textY + fontH * textScale + ft.yOffset), 0, textScale, textScale)
		end
	end
end

local function drawVersion(uiArg, width, height, alpha)
	local edition = rawget(_G, "GameEditionMode")
	local versionText = "v" .. require("src.data.constants").VERSION

	if (tonumber(require("src.data.constants").HOTFIX) or 0) > 0 then
		versionText = versionText .. " (" .. require("src.data.constants").HOTFIX .. ")"
	end

	local text = (edition == "demo" or edition == "semi_demo") and "Demo " .. versionText or versionText

	if require("src.save").isReviewBuild() then
		text = versionText .. " for review"
	end

	local font = fontMain or fontLine or uiArg and uiArg.font or love.graphics.getFont()

	if not font then
		return
	end

	love.graphics.setFont(font)
	love.graphics.setColor(0.6862745098039216, 0.6588235294117647, 0.6039215686274509, alpha or 1)

	local scale = 1

	love.graphics.print(text, math.floor(8 + 0.5), math.floor(height - font:getHeight() * scale - 8 + 0.5), 0, scale, scale)
end

function M.drawUI(uiArg)
	local screenW = uiArg.virtual.W
	local screenH = uiArg.virtual.H
	local fontTitle = uiArg.fontTitle or love.graphics.getFont()
	local fade = clamp(tonumber(M._menuFadeAlpha or 1) or 1, 0, 1)
	local logoOffY = math.floor((M._menuLogoOffsetY or 0) + 0.5)
	local btnOffY = math.floor((M._menuButtonsOffsetY or 0) + 0.5)
	local logoCfg = uiArg and uiArg.mainMenuLogo or {}

	logoAnim.targetY = tonumber(logoCfg.targetY) or 0

	if logoImg then
		love.graphics.setColor(1, 1, 1, fade)

		local imgW, imgH = logoImg:getDimensions()
		local logoScale = tonumber(logoCfg.scale) or 1.7

		love.graphics.draw(logoImg, math.floor((screenW - imgW * logoScale) / 2 + math.floor((logoCfg.offsetX or 0) + 0.5)), math.floor(logoAnim.y + logoOffY + math.floor((logoCfg.offsetY or 0) + 0.5)), 0, logoScale, logoScale)
	else
		local text = "Slot Tactics"

		love.graphics.setFont(fontTitle)

		local textScale = 2
		local textH = fontTitle:getHeight() * textScale

		love.graphics.setColor(1, 0.8, 0.2, fade)
		love.graphics.print(text, (screenW - fontTitle:getWidth(text) * textScale) / 2, screenH * 0.15, 0, textScale, textScale)
	end

	local startY = screenH * 0.35 + math.floor(screenH * 0.012 + 10 + 0.5)
	local gap = 37
	local plateOffY = math.floor(screenH * 0.028 - 10)
	local font = fontMain or fontTitle

	love.graphics.setFont(font)

	local lang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"
	local btnW, btnH = nil, nil

	if menuButtonImg then
		btnW = menuButtonImg:getWidth()
		btnH = menuButtonImg:getHeight()
	else
		btnW = font:getWidth(language.getText(M.buttons[1].textKey, lang)) + 40
		btnH = font:getHeight() + 20
	end

	if menuButtonBgImg then
		love.graphics.setColor(1, 1, 1, fade)

		local plateW, plateH = menuButtonBgImg:getDimensions()

		if plateW > 0 and plateH > 0 then
			M._ms().drawPlate(menuButtonBgImg, math.floor(screenW / 2), math.floor((math.floor(startY + 0 * gap + btnH / 2 + btnOffY) + math.floor(startY + 2 * gap + btnH / 2 + btnOffY)) / 2 + plateOffY + 0.5))
		end
	end

	love.graphics.setColor(1, 1, 1, fade)

	local centerX = math.floor(screenW / 2)

	M._ms().setPanel({
		cx = centerX,
		startY = startY,
		gap = gap,
		layoutBH = btnH,
		offY = btnOffY,
		plateOffY = plateOffY
	})

	for i, button in ipairs(M.buttons) do
		local text = language.getText(button.textKey, lang)
		local textW = font:getWidth(text)
		local textH = font:getHeight()
		local btnScale = button.scale or 1
		local playImg = button.id == "play" and playButtonImg
		local settingsImg = button.id == "settings" and optionButtonImg
		local exitImg = button.id == "exit" and quitButtonImg
		local imgScaleDiv = (playImg or settingsImg or exitImg) and 2 or 1
		local imgW, imgH = nil, nil

		if playImg then
			imgW = playButtonImg:getWidth()
			imgH = playButtonImg:getHeight()
		elseif settingsImg then
			imgW = optionButtonImg:getWidth()
			imgH = optionButtonImg:getHeight()
		elseif exitImg then
			imgW = quitButtonImg:getWidth()
			imgH = quitButtonImg:getHeight()
		elseif menuButtonImg then
			imgW = menuButtonImg:getWidth()
			imgH = menuButtonImg:getHeight()
		else
			imgW = textW + 40
			imgH = textH + 20
		end

		local rectW = imgW * btnScale * imgScaleDiv
		local rectH = imgH * btnScale * imgScaleDiv
		local rowCenterX = math.floor(screenW / 2)
		local rowCenterY = math.floor(startY + (i - 1) * gap + btnH / 2 + btnOffY)

		button.rect = {
			x = math.floor(screenW / 2) - rectW / 2,
			y = rowCenterY - rectH / 2,
			w = rectW,
			h = rectH
		}

		if M._ms().oldRowScale(i) < 0.02 then
			button.rect = nil
		end

		local rowScale = M._ms().oldRowScale(i)

		love.graphics.push()
		love.graphics.translate(rowCenterX, rowCenterY)
		love.graphics.scale(1, math.max(0, rowScale))
		love.graphics.translate(-rowCenterX, -rowCenterY)
		love.graphics.setColor(1, 1, 1, rowScale < 0.02 and 0 or fade)

		if playImg then
			love.graphics.draw(playButtonImg, rowCenterX, rowCenterY, 0, btnScale * imgScaleDiv, btnScale * imgScaleDiv, math.floor(imgW / 2), math.floor(imgH / 2))
		elseif settingsImg then
			love.graphics.draw(optionButtonImg, rowCenterX, rowCenterY, 0, btnScale * imgScaleDiv, btnScale * imgScaleDiv, math.floor(imgW / 2), math.floor(imgH / 2))
		elseif exitImg then
			love.graphics.draw(quitButtonImg, rowCenterX, rowCenterY, 0, btnScale * imgScaleDiv, btnScale * imgScaleDiv, math.floor(imgW / 2), math.floor(imgH / 2))
		elseif menuButtonImg then
			love.graphics.draw(menuButtonImg, rowCenterX, rowCenterY, 0, btnScale, btnScale, math.floor(imgW / 2), math.floor(imgH / 2))

			local printScale = btnScale * 1.1

			love.graphics.print(text, rowCenterX, math.floor(rowCenterY - 2), 0, printScale, printScale, math.floor(textW / 2), math.floor(textH / 2))
		else
			local printScale = btnScale * 1.1

			love.graphics.print(text, rowCenterX, math.floor(rowCenterY - 2), 0, printScale, printScale, math.floor(textW / 2), math.floor(textH / 2))
		end

		love.graphics.pop()
	end

	M._ms().drawPanel(fade)
	love.graphics.setColor(1, 1, 1, fade)

	local iconAlpha = fade * (1 - M._ms().panelSwap())
	local labelFont = fontLine or fontMain or font

	love.graphics.setFont(labelFont)

	M.upgradeRect = nil
	M.collectionRect = nil
	M.achievementRect = nil
	M.discordRect = nil

	local upgradeLayout = nil
	local collectionLayout = nil
	local textFitUpper = require("src.ui.widgets").text_fit.upper
	local upgradeText = textFitUpper(language.getText("upgrade_title", lang) or "")
	local collectionText = textFitUpper(language.getText("menu_collection", lang) or "")
	local achievementText = textFitUpper(language.getText("menu_achievement", lang) or "")
	local shiftX = 0
	local achieveShiftX = 0

	if upgradeIcon and collectionIcon then
		local upgradeCfg = uiArg and uiArg.mainMenuUpgradeButton or {}
		local collectionCfg = uiArg and uiArg.mainMenuCollectionButton or {}
		local achievementCfg = uiArg and uiArg.mainMenuAchievementButton or {}
		local hoverMul = 1.1304347826086958
		local upgradeLabelW = labelFont:getWidth(upgradeText) * (tonumber(upgradeCfg.labelScale) or 1.1)
		local collectionLabelW = labelFont:getWidth(collectionText) * (tonumber(collectionCfg.labelScale) or 1.1)

		local upgradeIconW = upgradeIcon:getWidth() * (tonumber(upgradeCfg.iconScale) or tonumber(upgradeCfg.drawMul) or 1.5)
		local collectionIconW = collectionIcon:getWidth() * (tonumber(collectionCfg.iconScale) or tonumber(collectionCfg.drawMul) or 1.5)

		shiftX = math.max(0, math.ceil(math.max(upgradeLabelW * hoverMul + collectionLabelW, upgradeLabelW + collectionLabelW * hoverMul) / 2 + 10 - ((tonumber(collectionCfg.offsetX) or 0) - (tonumber(collectionCfg.gapFromUpgradePx) or 24) - (upgradeIconW + collectionIconW) / 2)))

		if achievementIcon then
			local achievementLabelW = labelFont:getWidth(achievementText) * (tonumber(achievementCfg.labelScale) or 1.1)

			achieveShiftX = math.max(0, math.ceil(math.max(collectionLabelW * hoverMul + achievementLabelW, collectionLabelW + achievementLabelW * hoverMul) / 2 + 10 - (collectionIconW / 2 + (tonumber(achievementCfg.gapFromCollectionPx) or 24) + achievementIcon:getWidth() * (tonumber(achievementCfg.iconScale) or tonumber(achievementCfg.drawMul) or 1.5) / 2 + (tonumber(achievementCfg.offsetX) or 0))))
		end

		local totalShift = math.max(shiftX, achievementIcon and achieveShiftX or 0)

		achieveShiftX = totalShift
		shiftX = totalShift
	end

	local upgradePadBottom = nil

	if upgradeIcon then
		local upgradeCfg = uiArg and uiArg.mainMenuUpgradeButton or {}
		local padRight = tonumber(upgradeCfg.paddingRight)

		if padRight == nil then
			padRight = 40
		end

		local padBottom = tonumber(upgradeCfg.paddingBottom)

		if padBottom == nil then
			padBottom = padRight
		end

		upgradePadBottom = padBottom

		local offsetX = tonumber(upgradeCfg.offsetX) or 0
		local offsetY = tonumber(upgradeCfg.offsetY) or 0
		local iconScale = tonumber(upgradeCfg.iconScale) or tonumber(upgradeCfg.drawMul) or 1.5
		local iconW, iconH = upgradeIcon:getDimensions()

		M.upgradeState = M.upgradeState or {
			scale = 1
		}
		upgradeLayout = iconLayout(upgradeCfg, upgradeIcon, upgradeText, labelFont, math.floor(screenW - padRight - iconW * iconScale / 2 + math.floor(offsetX + 0.5)) - shiftX, math.floor(screenH - padBottom - iconH * iconScale / 2 + btnOffY + math.floor(offsetY + 0.5)))
		M.upgradeRect = drawIconButton(upgradeLayout, upgradeIcon, upgradeText, labelFont, iconAlpha, M.upgradeState.scale or 1, 0, false)
	end

	if discordIcon then
		local discordCfg = uiArg and uiArg.mainMenuDiscordButton or {}
		local iconScale = tonumber(discordCfg.iconScale) or tonumber(discordCfg.drawMul) or 1.5
		local iconW, iconH = discordIcon:getDimensions()
		local discordText = language.getText("menu_discord", lang) or "Discord"

		M.discordState = M.discordState or {
			scale = 1
		}
		M.discordRect = drawIconButton(iconLayout(discordCfg, discordIcon, discordText, labelFont, math.floor((tonumber(discordCfg.paddingLeft) or 26) + math.max(iconW * iconScale, labelFont:getWidth(discordText) * (tonumber(discordCfg.labelScale) or 1.1)) / 2 + (tonumber(discordCfg.offsetX) or 0)), math.floor(screenH - (tonumber(discordCfg.paddingBottom) or 40) - iconH * iconScale / 2 + btnOffY + (tonumber(discordCfg.offsetY) or 0))), discordIcon, discordText, labelFont, iconAlpha, M.discordState.scale or 1, 0, false)
	end

	if collectionIcon then
		local collectionCfg = uiArg and uiArg.mainMenuCollectionButton or {}
		local layoutCx, layoutCy = nil, nil

		if upgradeLayout then
			local gapFromUpgrade = tonumber(collectionCfg.gapFromUpgradePx) or 24
			local iconScale = tonumber(collectionCfg.iconScale) or tonumber(collectionCfg.drawMul) or 1.5
			local iconW = collectionIcon:getDimensions()

			layoutCx = math.floor(upgradeLayout.iconScreenCx - upgradeLayout.idleIconW / 2 - gapFromUpgrade - iconW * iconScale / 2 + (tonumber(collectionCfg.offsetX) or 0)) + achieveShiftX
			layoutCy = math.floor(upgradeLayout.iconScreenCy + (tonumber(collectionCfg.offsetY) or 0))
		else
			local padRight = tonumber(collectionCfg.paddingRight) or 40
			local padBottom = tonumber(collectionCfg.paddingBottom) or padRight
			local iconScale = tonumber(collectionCfg.iconScale) or 1.5
			local iconW, iconH = collectionIcon:getDimensions()

			layoutCx = math.floor(screenW - padRight - iconW * iconScale / 2 + (tonumber(collectionCfg.offsetX) or 0))
			layoutCy = math.floor(screenH - padBottom - iconH * iconScale / 2 + btnOffY + (tonumber(collectionCfg.offsetY) or 0))
		end

		collectionLayout = iconLayout(collectionCfg, collectionIcon, collectionText, labelFont, layoutCx, layoutCy)

		M.collectionState = M.collectionState or {
			scale = 1
		}

		local shakeX = 0

		if M.collectionShake then
			local shakeT = M.collectionShake.t or 0

			shakeX = math.sin(shakeT * (M.collectionShake.freq or 58)) * (M.collectionShake.amp or 2.5) * (1 - math.min(1, shakeT / math.max(0.001, M.collectionShake.dur or 0.28)))
		end

		local iconImg = collectionIcon

		if collectionOpenIcon and (M._collectionHovering or M.collectionState and M.collectionState.pressed) then
			iconImg = collectionOpenIcon
		end

		M.collectionRect = drawIconButton(collectionLayout, iconImg, collectionText, labelFont, iconAlpha, M.collectionState.scale or 1, shakeX, M.collectionLocked == true)
	end

	if achievementIcon and collectionLayout then
		local achievementCfg = uiArg and uiArg.mainMenuAchievementButton or {}
		local layout = iconLayout(achievementCfg, achievementIcon, achievementText, labelFont, nextIconCenterX(collectionLayout, collectionLayout.idleIconW, tonumber(achievementCfg.gapFromCollectionPx) or 24, achievementIcon, achievementCfg) + achieveShiftX, math.floor(collectionLayout.iconScreenCy + (tonumber(achievementCfg.offsetY) or 0)))

		M.achievementState = M.achievementState or {
			scale = 1
		}

		local shakeX = 0

		if M.achievementShake then
			local shakeT = M.achievementShake.t or 0

			shakeX = math.sin(shakeT * (M.achievementShake.freq or 58)) * (M.achievementShake.amp or 2.5) * (1 - math.min(1, shakeT / math.max(0.001, M.achievementShake.dur or 0.28)))
		end

		local iconImg = achievementIcon

		if achievementOpenIcon and (M._achievementHovering or M.achievementState and M.achievementState.pressed) then
			iconImg = achievementOpenIcon
		end

		M.achievementRect = drawIconButton(layout, iconImg, achievementText, labelFont, iconAlpha, M.achievementState.scale or 1, shakeX, M.achievementLocked == true)
	end

	if M.collectionLocked then
		drawLockedHint(uiArg, screenW, screenH, iconAlpha, lang, M.collectionRect, uiArg and uiArg.mainMenuCollectionButton, M._collectionHintAlpha, M.collectionNeedsUpgrade and "menu_collection_upgrade_hint" or "menu_collection_locked_hint")
	end

	if M.achievementLocked then
		drawLockedHint(uiArg, screenW, screenH, iconAlpha, lang, M.achievementRect, uiArg and uiArg.mainMenuAchievementButton, M._achievementHintAlpha, "menu_achievement_locked_hint")
	end

	drawVersion(uiArg, screenW, screenH, fade)
	drawStageSelect(uiArg)
	M._drawEndlessMedalHints(uiArg)
	M._ms().draw(uiArg)

	if M.collection.isOpen() then
		M.collection.draw(uiArg, 1 - (M._menuFadeAlpha or 0))
	end

	if package.loaded["src.ui.ranking"] and package.loaded["src.ui.ranking"].isOpen() then
		package.loaded["src.ui.ranking"].draw()
	end

	if package.loaded["src.ui.achievements"] and package.loaded["src.ui.achievements"].isOpen() then
		package.loaded["src.ui.achievements"].draw()
	end
end

function M.drawMessageWindow(img, x, y, uiArg, alpha)
	if not img then
		return
	end

	local alphaEff = alpha or 1

	x = math.floor(x + 0.5)
	y = math.floor(y + 0.5)

	local shadowCfg = (uiArg and uiArg.restartConfirm or {}).shadow or {}

	if shadowCfg.enabled ~= false then
		local offsetX = shadowCfg.offsetX or 5
		local shadowColor = shadowCfg.color or {
			0,
			0,
			0,
			0.55
		}

		love.graphics.setColor(shadowColor[1] or 0, shadowColor[2] or 0, shadowColor[3] or 0, (shadowColor[4] or 0.55) * alphaEff)
		love.graphics.draw(img, x + math.floor(offsetX + 0.5), y + math.floor((shadowCfg.offsetY or 5) + 0.5))
	end

	love.graphics.setColor(1, 1, 1, alphaEff)
	love.graphics.draw(img, x, y)
end

function M.drawExitConfirm(uiArg, assetsArg)
	if not M.exitConfirm.active then
		return
	end

	if not (assetsArg and assetsArg.ui and assetsArg.ui.messageWindow) then
		return
	end

	local confirm = M.exitConfirm
	local cfg = uiArg and uiArg.restartConfirm or {}
	local screenW = uiArg.virtual.W
	local boardImg = assetsArg.ui.messageWindow
	local boardW = boardImg:getWidth()
	local boardH = boardImg:getHeight()

	confirm.targetY = math.floor((cfg.centerY or math.floor(uiArg.virtual.H * (cfg.centerFracY or 0.5) + 0.5)) - boardH * 0.5 + (cfg.boardOffsetY or 0) + 0.5)

	local boardX = math.floor((cfg.centerX or math.floor(screenW * (cfg.centerFracX or 0.5) + 0.5)) - boardW * 0.5 + (cfg.boardOffsetX or 0) + 0.5)
	local boardY = math.floor(confirm.y + 0.5)

	M.drawMessageWindow(boardImg, boardX, boardY, uiArg, 1)

	local font = cfg.font or uiArg.coreMessage and uiArg.coreMessage.font or uiArg.font or love.graphics.getFont()

	love.graphics.setFont(font)

	local lang = uiArg and uiArg.menuSettings and uiArg.menuSettings.language or "ko"
	local prompt = confirm.prompt or language.getText("menu_exit_confirm", lang)
	local promptW = font:getWidth(prompt)
	local fontH = font:getHeight()
	local promptCfg = cfg.prompt or {}
	local promptX = math.floor((screenW - promptW) * 0.5 + (promptCfg.offsetX or 0) + 0.5)
	local promptY = boardY + math.max(promptCfg.topPadMinPx or 16, math.floor(boardH * (promptCfg.yFrac or 0.24))) + (promptCfg.offsetY or 0)

	love.graphics.setColor(promptCfg.color or {
		0.898,
		0.886,
		0.941,
		1
	})

	local ink = require("src.ui.widgets").ink
	local inkBox = ink.text(font, prompt)
	local fitW = boardW - 32

	if promptW > boardW - 32 or not not prompt:find("\n", 1, true) then
		local textFit = require("src.ui.widgets").text_fit
		local fitX = math.floor((screenW - fitW) * 0.5 + (promptCfg.offsetX or 0) + 0.5)
		local lines = {}

		for line in (prompt .. "\n"):gmatch("([^\n]*)\n") do
			lines[#lines + 1] = line
		end

		if #lines ~= 1 then
			local minT, maxB = nil, nil

			for _, line in ipairs(lines) do
				local box = ink.text(font, line)

				if box then
					minT = math.min(minT or box.t, box.t)
					maxB = math.max(maxB or box.b, box.b)
				end
			end

			maxB = maxB or fontH - 1
			minT = minT or 0

			local lineH = maxB - minT + 1
			local firstY = math.floor(promptY + (minT + maxB) * 0.5 - ((lineH + 4) * (#lines - 1) + lineH - 1) * 0.5 + 0.5) - minT
			local lineStep = lineH + 4

			for i, line in ipairs(lines) do
				local lineY = firstY + (i - 1) * lineStep
				local box = ink.text(font, line)

				if not box or font:getWidth(line) > fitW then
					textFit.draw(textFit.fit(line, fitW, font, {
						lang = lang
					}), fitX, lineY, fitW, fontH, {
						align = "center",
						key = "menu_confirm" .. i
					})
				else
					love.graphics.setFont(font)
					love.graphics.print(line, ink.centreX(box, boardX, boardW) + (promptCfg.offsetX or 0), lineY)
				end
			end
		else
			textFit.draw(textFit.fit(prompt, fitW, font, {
				maxLines = 2,
				lang = lang
			}), fitX, math.floor(promptY + fontH * 0.5 - 20 + 0.5), fitW, 40, {
				key = "menu_confirm",
				align = "center"
			})
		end

		love.graphics.setFont(font)
	else
		if inkBox then
			promptX = ink.centreX(inkBox, boardX, boardW) + (promptCfg.offsetX or 0)
		end

		love.graphics.print(prompt, promptX, promptY)
	end

	local yesText = language.getText("menu_yes", lang)
	local noText = language.getText("menu_no", lang)
	local yesW = font:getWidth(yesText)
	local noW = font:getWidth(noText)
	local hitPadX = cfg.hitPad and cfg.hitPad.x or 12
	local hitPadY = cfg.hitPad and cfg.hitPad.y or 6
	local yesCfg = cfg.yes or {}
	local noCfg = cfg.no or {}
	local buttonsY = boardY + boardH - fontH - math.max(cfg.bottomPadMinPx or 10, math.floor(boardH * (yesCfg.yFracFromBottom or 0.1)))
	local sidePadYes = math.max(cfg.sidePadMinPx or 10, math.floor(boardW * (yesCfg.xFrac or 0.06)))
	local sidePadNo = math.max(cfg.sidePadMinPx or 10, math.floor(boardW * (noCfg.xFrac or 0.06)))
	local yesX = boardX + sidePadYes + (yesCfg.offsetX or 0)
	local noX = boardX + boardW - sidePadNo - noW + (noCfg.offsetX or 0)
	local yesInk = ink.text(font, yesText)

	if yesInk then
		yesX = boardX + sidePadYes + (yesCfg.offsetX or 0) - yesInk.l
	end

	local noInk = ink.text(font, noText)

	if noInk then
		noX = boardX + boardW - sidePadNo + (noCfg.offsetX or 0) - 1 - noInk.r
	end

	local yesY = buttonsY + (yesCfg.offsetY or 0)
	local noY = buttonsY + (noCfg.offsetY or 0)

	love.graphics.setColor(yesCfg.color or {
		0.949,
		0.902,
		0.788,
		1
	})
	love.graphics.print(yesText, yesX, yesY)
	love.graphics.setColor(noCfg.color or {
		0.949,
		0.902,
		0.788,
		1
	})
	love.graphics.print(noText, noX, noY)

	confirm.rectYes = {
		x = yesX - hitPadX,
		y = yesY - hitPadY,
		w = yesW + hitPadX * 2,
		h = fontH + hitPadY * 2
	}
	confirm.rectNo = {
		x = noX - hitPadX,
		y = noY - hitPadY,
		w = noW + hitPadX * 2,
		h = fontH + hitPadY * 2
	}

	local underlineCfg = cfg.hoverUnderline

	if cfg.hoverUnderline and underlineCfg.enabled ~= false and not confirm.leaving then
		local thickness = math.max(1, math.floor((underlineCfg.thicknessSourcePx or 1) * (uiArg and uiArg.battle and uiArg.battle.unitScale or 1) + 0.5))
		local gapPx = underlineCfg.gapPx or 2
		local padX = underlineCfg.padX or 0

		love.graphics.setColor(underlineCfg.color or {
			0.9490196078431372,
			0.6509803921568628,
			0.3686274509803922,
			1
		})

		if confirm.ulYesProg and confirm.ulYesProg > 0 then
			love.graphics.rectangle("fill", math.floor(yesX - hitPadX - padX + 0.5), math.floor(yesY + fontH + gapPx + 0.5), math.max(1, math.floor((yesW + hitPadX * 2 + padX * 2) * confirm.ulYesProg + 0.5)), thickness)
		end

		if confirm.ulNoProg and confirm.ulNoProg > 0 then
			love.graphics.rectangle("fill", math.floor(noX - hitPadX - padX + 0.5), math.floor(yesY + fontH + gapPx + 0.5), math.max(1, math.floor((noW + hitPadX * 2 + padX * 2) * confirm.ulNoProg + 0.5)), thickness)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

function M.mousepressed(mx, my, button)
	if package.loaded["src.ui.ranking"] and package.loaded["src.ui.ranking"].isOpen() then
		package.loaded["src.ui.ranking"].mousepressed(mx, my, button)

		return nil
	end

	if package.loaded["src.ui.achievements"] and package.loaded["src.ui.achievements"].isOpen() then
		package.loaded["src.ui.achievements"].mousepressed(mx, my, button)

		return nil
	end

	if M.collection.isOpen() then
		M.collection.mousepressed(mx, my, button)

		return nil
	end

	if M.isModeSelectOpen() then
		M._ms().mousepressed(mx, my, button)

		return nil
	end

	if button == 2 and M.stageSelect and M.stageSelect.active and M.stageSelect.machineActive and require("src.ui.flow").machine_select.mousepressed(mx, my, button) then
		return nil
	end

	if button == 1 then
		if M.stageSelect and M.stageSelect.active then
			local ss = M.stageSelect

			if M.exitConfirm.active then
				return M._confirmPress(mx, my)
			end

			if ss.showDebugUnlockPanel then
				local panelW = 500
				local btnW = 200
				local btnH = 34
				local btnGap = 40
				local btnY = 20 + (50 - 34) * 0.5
				local btn1X = (ui.virtual.W - panelW) * 0.5 + (panelW - (btnW * 2 + btnGap)) * 0.5
				local btn2X = btn1X + btnW + btnGap

				if ss.diffActive and ss.debugPresetButtons then
					for _, presetBtn in ipairs(ss.debugPresetButtons) do
						if presetBtn.x <= mx and mx <= presetBtn.x + presetBtn.w and presetBtn.y <= my and my <= presetBtn.y + presetBtn.h then
							M.applyDevUpgradePreset(ss.selectedStage or 1, presetBtn.mode)

							if clickSfx then
								if clickSfx:isPlaying() then
									clickSfx:stop()
								end

								clickSfx:play()
							end

							return nil
						end
					end
				end

				if ss.debugMedalButtons then
					for _, medalBtn in ipairs(ss.debugMedalButtons) do
						if medalBtn.x <= mx and mx <= medalBtn.x + medalBtn.w and medalBtn.y <= my and my <= medalBtn.y + medalBtn.h then
							if M.toggleDifficultyCleared then
								M.toggleDifficultyCleared(medalBtn.stageKey or ss.selectedStage or 1, medalBtn.diffKey or 1)
							end

							if clickSfx then
								if clickSfx:isPlaying() then
									clickSfx:stop()
								end

								clickSfx:play()
							end

							return nil
						end
					end
				end

				if ss.diffActive then
					if btn1X <= mx and mx <= btn1X + btnW and btnY <= my and my <= btnY + btnH then
						ss.unlockedDifficulties = ss.unlockedDifficulties or {
							{
								true,
								false,
								false
							},
							{
								true,
								false,
								false
							},
							{
								true,
								false,
								false
							}
						}

						local stage = ss.selectedStage or 1

						ss.unlockedDifficulties[stage] = ss.unlockedDifficulties[stage] or {
							true,
							false,
							false
						}
						ss.unlockedDifficulties[stage][2] = not ss.unlockedDifficulties[stage][2]

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						return nil
					end

					if btn2X <= mx and mx <= btn2X + btnW and btnY <= my and my <= btnY + btnH then
						ss.unlockedDifficulties = ss.unlockedDifficulties or {
							{
								true,
								false,
								false
							},
							{
								true,
								false,
								false
							},
							{
								true,
								false,
								false
							}
						}

						local stage = ss.selectedStage or 1

						ss.unlockedDifficulties[stage] = ss.unlockedDifficulties[stage] or {
							true,
							false,
							false
						}
						ss.unlockedDifficulties[stage][3] = not ss.unlockedDifficulties[stage][3]

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						return nil
					end
				else
					if btn1X <= mx and mx <= btn1X + btnW and btnY <= my and my <= btnY + btnH then
						ss.unlockedStages = ss.unlockedStages or {
							true,
							false,
							false
						}
						ss.unlockedStages[2] = not ss.unlockedStages[2]

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						return nil
					end

					if btn2X <= mx and mx <= btn2X + btnW and btnY <= my and my <= btnY + btnH then
						ss.unlockedStages = ss.unlockedStages or {
							true,
							false,
							false
						}
						ss.unlockedStages[3] = not ss.unlockedStages[3]

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						return nil
					end
				end
			end

			if ss.machineActive and require("src.ui.flow").machine_select.mousepressed(mx, my, button) then
				return nil
			end

			if ss.diffActive then
				local saveRect = ss.saveSlotRect

				if M.getRunSave(ss.selectedStage) and saveRect and saveRect.x <= mx and mx <= saveRect.x + saveRect.w and saveRect.y <= my and my <= saveRect.y + saveRect.h then
					ss.saveSlotPressed = true

					return nil
				end

				if ss.diffRects then
					for i, rect in ipairs(ss.diffRects) do
						local _, cardData = M._diffCard(i)

						if rect.hidden then
							-- Nothing
						elseif cardData then
							if imagePixelHit(cardData, mx, my, rect.x, rect.y, rect.s or 1, 3, 0.05) then
								ss.diffPressedIdx = i

								return nil
							end
						elseif rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h then
							ss.diffPressedIdx = i

							return nil
						end
					end
				end
			end

			ss.pressedIndex = nil

			if require("src.ui.ranking").menuCrownPress(mx, my) then
				return nil
			end

			if require("src.ui.ranking").menuPlacePress(mx, my) then
				return nil
			end

			if ss.back and ss.back.rect and ss.back.rect.x <= mx and mx <= ss.back.rect.x + ss.back.rect.w and ss.back.rect.y <= my and my <= ss.back.rect.y + ss.back.rect.h then
				ss.back.pressed = true

				return nil
			end

			if not ss.diffActive and ss.pageArrow and ss.pageArrow.rect and (ss.pageSlideT or 0) <= 0 and ss.pageArrow.rect.x <= mx and mx <= ss.pageArrow.rect.x + ss.pageArrow.rect.w and ss.pageArrow.rect.y <= my and my <= ss.pageArrow.rect.y + ss.pageArrow.rect.h then
				ss.pagePressed = stagePage(ss)

				return nil
			end

			if ss.stageRects and (ss.pageSlideT or 0) <= 0 then
				for i, rect in ipairs(ss.stageRects) do
					local cardData = (i == 1 and stageCardData) or stageCardAltData

					if not cardData then
						if rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h then
							ss.pressedIndex = i

							return nil
						end
					else
						local hit = imagePixelHit(cardData, mx, my, rect.x, rect.y, rect.s or 1, 3, 0.05)

						if not hit and rect.stageArtData and rect.stageArtX and rect.stageArtY then
							hit = imagePixelHit(rect.stageArtData, mx, my, rect.stageArtX, rect.stageArtY, rect.s or 1, 3, 0.05)
						end

						if hit then
							ss.pressedIndex = i

							return nil
						end
					end
				end
			end

			return nil
		end

		if M.exitConfirm.active then
			local confirm = M.exitConfirm

			if confirm.rectYes and confirm.rectYes.x <= mx and mx <= confirm.rectYes.x + confirm.rectYes.w and confirm.rectYes.y <= my and my <= confirm.rectYes.y + confirm.rectYes.h then
				confirm.active = false
				confirm.leaving = false

				return confirm.action or "exit"
			elseif confirm.rectNo and confirm.rectNo.x <= mx and mx <= confirm.rectNo.x + confirm.rectNo.w and confirm.rectNo.y <= my and my <= confirm.rectNo.y + confirm.rectNo.h then
				confirm.leaving = true

				return nil
			end

			return nil
		end

		if M.inputCooldown and M.inputCooldown > 0 then
			return nil
		end

		if M.discordRect and M.discordRect.x <= mx and mx <= M.discordRect.x + M.discordRect.w and M.discordRect.y <= my and my <= M.discordRect.y + M.discordRect.h then
			M.discordState = M.discordState or {}
			M.discordState.pressed = true

			if clickSfx then
				if clickSfx:isPlaying() then
					clickSfx:stop()
				end

				clickSfx:play()
			end

			if love.system and love.system.openURL then
				pcall(love.system.openURL, DISCORD_URL)
			end

			M.inputCooldown = inputCooldownDur

			return nil
		end

		if M.collectionRect and M.collectionRect.x <= mx and mx <= M.collectionRect.x + M.collectionRect.w and M.collectionRect.y <= my and my <= M.collectionRect.y + M.collectionRect.h then
			M.collectionState = M.collectionState or {}
			M.collectionState.pressed = true

			return nil
		end

		if M.achievementRect and M.achievementRect.x <= mx and mx <= M.achievementRect.x + M.achievementRect.w and M.achievementRect.y <= my and my <= M.achievementRect.y + M.achievementRect.h then
			M.achievementState = M.achievementState or {}
			M.achievementState.pressed = true

			return nil
		end

		if M.upgradeRect and M.upgradeRect.x <= mx and mx <= M.upgradeRect.x + M.upgradeRect.w and M.upgradeRect.y <= my and my <= M.upgradeRect.y + M.upgradeRect.h then
			M.upgradeState = M.upgradeState or {}
			M.upgradeState.pressed = true

			return nil
		end

		local nearest = nearestIndex(M.buttons, mx, my)

		if nearest and M.buttons[nearest].rect then
			M.buttons[nearest].pressed = true

			return nil
		end
	end

	return nil
end

function M.mousereleased(mx, my, button)
	if package.loaded["src.ui.ranking"] and package.loaded["src.ui.ranking"].isOpen() then
		package.loaded["src.ui.ranking"].mousereleased(mx, my, button)

		return nil
	end

	if package.loaded["src.ui.achievements"] and package.loaded["src.ui.achievements"].isOpen() then
		package.loaded["src.ui.achievements"].mousereleased(mx, my, button)

		return nil
	end

	if M.collection.isOpen() then
		M.collection.mousereleased(mx, my, button)

		return nil
	end

	if M.isModeSelectOpen() then
		if M._ms().mousereleased(mx, my, button) == "back" then
			M.closeModeSelect()
		end

		return nil
	end

	if button == 1 then
		if M.stageSelect and M.stageSelect.active then
			local ss = M.stageSelect
			local screenH = ui and ui.virtual and ui.virtual.H or 720

			if M.exitConfirm.active then
				return nil
			end

			if ss.diffActive and ss.saveSlotPressed then
				ss.saveSlotPressed = false

				local saveRect = ss.saveSlotRect
				local save = M.getRunSave(ss.selectedStage)

				if save and saveRect and saveRect.x <= mx and mx <= saveRect.x + saveRect.w and saveRect.y <= my and my <= saveRect.y + saveRect.h then
					ss.saveSlotClickFeedback = 0.12

					if clickSfx then
						if clickSfx:isPlaying() then
							clickSfx:stop()
						end

						clickSfx:play()
					end

					local stage = ss.selectedStage or save.stage or 1

					if ss.newStages then
						ss.newStages[stage] = nil
					end

					return {
						type = "continue",
						stage = stage,
						difficulty = save.difficulty or 1,
						endless = M.isEndlessWindow() or nil
					}
				end
			end

			if ss.machineActive and require("src.ui.flow").machine_select.mousereleased(mx, my, button) then
				return nil
			end

			if ss.diffActive and ss.diffPressedIdx then
				local pressedIdx = ss.diffPressedIdx

				ss.diffPressedIdx = nil

				local released = false
				local rect = ss.diffRects and ss.diffRects[pressedIdx]

				if rect and not rect.hidden then
					local _, cardData = M._diffCard(pressedIdx)

					released = (not cardData or imagePixelHit(cardData, mx, my, rect.x, rect.y, rect.s or 1, 3, 0.05)) and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h
				end

				if released then
					if not M.isEndlessWindow() and not isDifficultyUnlocked(ss.selectedStage, pressedIdx) then
						ss.diffShakeFeedbacks = ss.diffShakeFeedbacks or {}
						ss.diffShakeFeedbacks[pressedIdx] = 0.28

						if hoverSfx then
							if hoverSfx:isPlaying() then
								hoverSfx:stop()
							end

							if not Controller or not Controller.muteHover or not Controller.muteHover() then
								hoverSfx:play()
							end
						end
					else
						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						local stage = ss.selectedStage or 1
						local difficulty = pressedIdx
						local endless = M.isEndlessWindow()

						if endless then
							difficulty = require("src.game.endless").DIFFICULTY
						end

						if M.getRunSave(stage) then
							M._askNewRunOverSave(stage, difficulty, endless)

							return nil
						end

						return M._beginNewRun(ss, stage, difficulty, endless)
					end
				end
			end

			if require("src.ui.ranking").menuCrownRelease(mx, my, ss.selectedStage) then
				return nil
			end

			if require("src.ui.ranking").menuPlaceRelease(mx, my) then
				return nil
			end

			if ss.back and ss.back.pressed then
				ss.back.pressed = false

				local backRect = ss.back.rect

				if backRect and backRect.x <= mx and mx <= backRect.x + backRect.w and backRect.y <= my and my <= backRect.y + backRect.h then
					if clickSfx then
						if clickSfx:isPlaying() then
							clickSfx:stop()
						end

						clickSfx:play()
					end

					if ss.machineActive then
						M._closeMachineSelect()
					elseif ss.diffActive then
						if stageTitleImgs[math.floor(tonumber(ss.selectedStage or 0) or 0)] then
							startDifficultyTitleOut(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or nil)
						end

						ss.diffActive = false
						ss.diffTargetY = screenH
						ss.diffClosing = true
					else
						closeStageSelect(ui)
					end

					return nil
				end
			end

			if ss.pagePressed then
				local pressedPage = ss.pagePressed

				ss.pagePressed = nil

				local arrowRect = ss.pageArrow and ss.pageArrow.rect

				if not ss.diffActive and arrowRect and arrowRect.x <= mx and mx <= arrowRect.x + arrowRect.w and arrowRect.y <= my and my <= arrowRect.y + arrowRect.h then
					if clickSfx then
						if clickSfx:isPlaying() then
							clickSfx:stop()
						end

						clickSfx:play()
					end

					setStagePage(ss, pressedPage == 1 and 2 or 1)

					return nil
				end
			end

			if ss.pressedIndex and ss.stageRects and ss.stageRects[ss.pressedIndex] and (ss.pageSlideT or 0) <= 0 then
				local pressedIdx = ss.pressedIndex
				local rect = ss.stageRects[pressedIdx]
				local stageKey = rect.stageKey or stageIndexFor(ss, pressedIdx)

				ss.pressedIndex = nil

				local hit = false
				local cardData = (pressedIdx == 1 and stageCardData) or stageCardAltData

				if cardData then
					hit = imagePixelHit(cardData, mx, my, rect.x, rect.y, rect.s or 1, 3, 0.05)

					if not hit and rect.stageArtData and rect.stageArtX and rect.stageArtY then
						hit = imagePixelHit(rect.stageArtData, mx, my, rect.stageArtX, rect.stageArtY, rect.s or 1, 3, 0.05)
					end
				else
					hit = rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h
				end

				if hit then
					if not isStageUnlocked(stageKey) then
						ss.shakeFeedbacks = ss.shakeFeedbacks or {}
						ss.shakeFeedbacks[pressedIdx] = 0.28

						if hoverSfx then
							if hoverSfx:isPlaying() then
								hoverSfx:stop()
							end

							if not Controller or not Controller.muteHover or not Controller.muteHover() then
								hoverSfx:play()
							end
						end
					else
						ss.clickFeedbacks = ss.clickFeedbacks or {}
						ss.clickFeedbacks[pressedIdx] = 0.15

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						ss.selectedStage = stageKey
						ss.targetY = -screenH
						ss.diffActive = true
						ss.diffTargetY = 0
						ss.diffClosing = false
						ss.diffTimers = {
							0,
							0,
							0
						}
						ss.diffAppearProg = {
							0,
							0,
							0
						}
						ss.saveSlotAppearTimer = 0
						ss.saveSlotAppearProg = 0

						startDifficultyTitleIn(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or nil)
					end
				end
			end

			if not ss.diffActive and ss.stageRects and ss.hoveredIndex and ss.stageRects[ss.hoveredIndex] and (ss.pageSlideT or 0) <= 0 then
				local hoverIdx = ss.hoveredIndex
				local rect = ss.stageRects[hoverIdx]
				local stageKey = rect.stageKey or stageIndexFor(ss, hoverIdx)
				local hit = false
				local cardData = (hoverIdx == 1 and stageCardData) or stageCardAltData

				if cardData then
					hit = imagePixelHit(cardData, mx, my, rect.x, rect.y, rect.s or 1, 3, 0.05)
				end

				if not hit and rect.stageArtData and rect.stageArtX and rect.stageArtY then
					hit = imagePixelHit(rect.stageArtData, mx, my, rect.stageArtX, rect.stageArtY, rect.s or 1, 3, 0.05)
				end

				if hit then
					if not isStageUnlocked(stageKey) then
						ss.shakeFeedbacks = ss.shakeFeedbacks or {}
						ss.shakeFeedbacks[hoverIdx] = 0.28

						if hoverSfx then
							if hoverSfx:isPlaying() then
								hoverSfx:stop()
							end

							if not Controller or not Controller.muteHover or not Controller.muteHover() then
								hoverSfx:play()
							end
						end
					else
						ss.clickFeedbacks = ss.clickFeedbacks or {}
						ss.clickFeedbacks[hoverIdx] = 0.15

						if clickSfx then
							if clickSfx:isPlaying() then
								clickSfx:stop()
							end

							clickSfx:play()
						end

						ss.selectedStage = stageKey
						ss.targetY = -screenH
						ss.diffActive = true
						ss.diffTargetY = 0
						ss.diffClosing = false
						ss.diffTimers = {
							0,
							0,
							0
						}
						ss.diffAppearProg = {
							0,
							0,
							0
						}
						ss.saveSlotAppearTimer = 0
						ss.saveSlotAppearProg = 0

						startDifficultyTitleIn(ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultyTitle or nil)
					end
				end
			end

			ss.pressedIndex = nil

			return nil
		end

		if not M.exitConfirm.active and M.inputCooldown and M.inputCooldown > 0 then
			if M.upgradeState then
				M.upgradeState.pressed = false
			end

			if M.collectionState then
				M.collectionState.pressed = false
			end

			if M.achievementState then
				M.achievementState.pressed = false
			end

			if M.discordState then
				M.discordState.pressed = false
			end

			for _, menuButton in ipairs(M.buttons) do
				menuButton.pressed = false
			end

			return nil
		end

		if M.collectionState and M.collectionState.pressed then
			M.collectionState.pressed = false

			if M.collectionRect and M.collectionRect.x <= mx and mx <= M.collectionRect.x + M.collectionRect.w and M.collectionRect.y <= my and my <= M.collectionRect.y + M.collectionRect.h then
				if clickSfx then
					if clickSfx:isPlaying() then
						clickSfx:stop()
					end

					clickSfx:play()
				end

				if M.collectionLocked then
					M.collectionShake = {
						dur = 0.28,
						amp = 2.5,
						freq = 58,
						t = 0
					}
				else
					pendingAction = "collection"
					pendingTimer = pendingDelay
					M.inputCooldown = inputCooldownDur
				end

				return nil
			end
		end

		if M.achievementState and M.achievementState.pressed then
			M.achievementState.pressed = false

			if M.achievementRect and M.achievementRect.x <= mx and mx <= M.achievementRect.x + M.achievementRect.w and M.achievementRect.y <= my and my <= M.achievementRect.y + M.achievementRect.h then
				if clickSfx then
					if clickSfx:isPlaying() then
						clickSfx:stop()
					end

					clickSfx:play()
				end

				if not M.achievementLocked then
					pendingAction = "achievement"
					pendingTimer = pendingDelay
					M.inputCooldown = inputCooldownDur
				else
					M.achievementShake = {
						dur = 0.28,
						amp = 2.5,
						freq = 58,
						t = 0
					}
				end

				return nil
			end
		end

		if M.upgradeState and M.upgradeState.pressed then
			M.upgradeState.pressed = false

			if M.upgradeRect and M.upgradeRect.x <= mx and mx <= M.upgradeRect.x + M.upgradeRect.w and M.upgradeRect.y <= my and my <= M.upgradeRect.y + M.upgradeRect.h then
				if clickSfx then
					if clickSfx:isPlaying() then
						clickSfx:stop()
					end

					clickSfx:play()
				end

				pendingAction = "upgrade"
				pendingTimer = pendingDelay
				M.inputCooldown = inputCooldownDur

				return nil
			end
		end

		for i, menuButton in ipairs(M.buttons) do
			if menuButton.pressed then
				menuButton.pressed = false

				if menuButton.rect and nearestIndex(M.buttons, mx, my) == i then
					if clickSfx then
						if clickSfx:isPlaying() then
							clickSfx:stop()
						end

						clickSfx:play()
					end

					if menuButton.id ~= "exit" then
						pendingAction = menuButton.id
					else
						pendingAction = "open_exit_modal"
					end

					pendingTimer = pendingDelay
					M.inputCooldown = inputCooldownDur

					return nil
				end
			end
		end
	end

	return nil
end

return M
