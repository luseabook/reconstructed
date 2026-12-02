-- postprocess.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: src/game/postprocess.lua
-- Post-processing pass: applies a fullscreen shader (vignette, film grain,
-- contrast/saturation/brightness, subtle warm grade) when drawing a canvas.
-- If the shader fails to compile or a uniform send fails, it permanently
-- falls back to drawing the canvas plainly.

if jit then
	jit.off(true, true)
end

local SHADER_CODE = [[
    extern number time;
    
    // Settings
    const float VIGNETTE_INTENSITY = 0.15;
    const float VIGNETTE_ROUNDNESS = 0.5;
    const float GRAIN_INTENSITY = 0.02;
    const float CONTRAST = 1.0;
    const float SATURATION = 1.0;
    const float BRIGHTNESS = 1.0;
    
    // Interleaved gradient noise avoids a transcendental sin() for every
    // physical screen pixel. At 4K/240 Hz that old hash alone executed almost
    // two billion expensive shader operations per second.
    float random(vec2 pixel, float seed) {
        return fract(52.9829189 * fract(
            dot(pixel, vec2(0.06711056, 0.00583715)) + seed));
    }

    // Color grading: Very subtle adjustment to unify tones
    vec3 colorGrade(vec3 color) {
        // Extremely subtle warm tint for a polished feel, but barely noticeable
        vec3 tint = vec3(1.01, 1.005, 1.0);
        return color * tint;
    }

    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
        // 1. Sample the texture (Clean fetch)
        vec4 texColor = Texel(texture, texture_coords);
        vec3 rgb = texColor.rgb;

        // 2. Contrast & Brightness
        rgb = (rgb - 0.5) * CONTRAST + 0.5;
        rgb = rgb * BRIGHTNESS;

        // 3. Saturation
        float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
        rgb = mix(vec3(gray), rgb, SATURATION);

        // 4. Color Grading (Subtle)
        rgb = colorGrade(rgb);

        // 5. Vignette (Soft edges)
        vec2 uv = texture_coords * (1.0 - texture_coords.yx);
        float vig = uv.x * uv.y * 15.0;
        vig = pow(vig, VIGNETTE_ROUNDNESS);
        rgb *= mix(1.0, vig, VIGNETTE_INTENSITY);

        // 6. Film Grain (Dithering)
        float noise = random(screen_coords, fract(time * 0.013));
        rgb += (noise - 0.5) * GRAIN_INTENSITY;

        return vec4(rgb, texColor.a) * color;
    }
]]

local shader = nil
local elapsed = 0
local loadFailed = false

-- Draw the canvas with no shader, forcing nearest filtering for the draw
-- and restoring the canvas's own filter afterwards.
local function drawPlain(canvas)
	love.graphics.setShader()
	love.graphics.setColor(1, 1, 1, 1)

	local minFilter, magFilter = canvas:getFilter()

	canvas:setFilter("nearest", "nearest")
	love.graphics.draw(canvas, 0, 0)
	canvas:setFilter(minFilter, magFilter)
end

local M = {}

function M.load()
	loadFailed = false

	local ok, result = pcall(love.graphics.newShader, SHADER_CODE)

	shader = ok and result or nil

	if not shader then
		loadFailed = true
	end

	return shader ~= nil
end

function M.update(dt)
	elapsed = elapsed + dt

	if elapsed > 1000 then
		elapsed = elapsed % 1000
	end
end

function M.draw(canvas)
	if not shader and not loadFailed then
		M.load()
	end

	if not shader then
		drawPlain(canvas)

		return
	end

	if not pcall(shader.send, shader, "time", elapsed) then
		shader = nil
		loadFailed = true

		drawPlain(canvas)

		return
	end

	love.graphics.setShader(shader)
	love.graphics.setColor(1, 1, 1, 1)

	local minFilter, magFilter = canvas:getFilter()

	canvas:setFilter("nearest", "nearest")
	love.graphics.draw(canvas, 0, 0)
	canvas:setFilter(minFilter, magFilter)
	love.graphics.setShader()
end

return M
