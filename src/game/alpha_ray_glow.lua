-- alpha_ray_glow.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/game/alpha_ray_glow.lua
-- Module: builds a distance-field image from a source image's alpha channel
-- (each pixel stores how far it is from the nearest opaque pixel, for a
-- ray/glow shader effect), wraps it in an Image, and lazily creates/caches
-- the glow shader.

if jit then
	jit.off(true, true)
end

local shader = nil

local M = {}

function M.buildDistanceImageData(source, widthArg, heightArg, maxDistArg, thresholdArg)
	assert(source and source.getDimensions and source.getPixel, "alpha ray glow requires source ImageData")

	local srcW, srcH = source:getDimensions()
	local width = math.max(1, math.floor(tonumber(widthArg) or srcW))
	local height = math.max(1, math.floor(tonumber(heightArg) or srcH))
	local maxDist = math.max(1, math.min(254, math.floor(tonumber(maxDistArg) or 32)))
	local threshold = tonumber(thresholdArg) or 0.01
	local sentinel = maxDist + 1

	local mask = {}
	local dist = {}

	-- Sample the source (nearest, centred) into a boolean mask at the
	-- target resolution; opaque pixels start at distance 0, others at sentinel.
	for y = 0, height - 1 do
		local srcY = math.min(srcH - 1, math.floor((y + 0.5) * srcH / height))
		local rowOffset = y * width

		for x = 0, width - 1 do
			local srcX = math.min(srcW - 1, math.floor((x + 0.5) * srcW / width))
			local r, g, b, a = source:getPixel(srcX, srcY)
			local index = rowOffset + x + 1
			local opaque = threshold < (a or 0)

			mask[index] = opaque
			dist[index] = opaque and 0 or sentinel
		end
	end

	local function relax(index, d)
		if d > 0 and d < dist[index] then
			dist[index] = d
		end
	end

	-- Horizontal passes (forward then backward along each row)
	for y = 0, height - 1 do
		local rowOffset = y * width
		local lastOpaque = nil

		for x = 0, width - 1 do
			local index = rowOffset + x + 1

			if mask[index] then
				lastOpaque = x
			elseif lastOpaque then
				relax(index, x - lastOpaque)
			end
		end

		lastOpaque = nil

		for x = width - 1, 0, -1 do
			local index = rowOffset + x + 1

			if mask[index] then
				lastOpaque = x
			elseif lastOpaque then
				relax(index, lastOpaque - x)
			end
		end
	end

	-- Vertical passes (forward then backward along each column)
	for x = 0, width - 1 do
		local lastOpaque = nil

		for y = 0, height - 1 do
			local index = y * width + x + 1

			if mask[index] then
				lastOpaque = y
			elseif lastOpaque then
				relax(index, y - lastOpaque)
			end
		end

		lastOpaque = nil

		for y = height - 1, 0, -1 do
			local index = y * width + x + 1

			if mask[index] then
				lastOpaque = y
			elseif lastOpaque then
				relax(index, lastOpaque - y)
			end
		end
	end

	-- Diagonal passes: keyed by (x - y + height), both sweep directions
	local diag = {}

	for y = 0, height - 1 do
		for x = 0, width - 1 do
			local index = y * width + x + 1
			local key = x - y + height
			local prevY = diag[key]

			if mask[index] then
				diag[key] = y
			elseif prevY then
				relax(index, y - prevY)
			end
		end
	end

	diag = {}

	for y = height - 1, 0, -1 do
		for x = width - 1, 0, -1 do
			local index = y * width + x + 1
			local key = x - y + height
			local prevY = diag[key]

			if mask[index] then
				diag[key] = y
			elseif prevY then
				relax(index, prevY - y)
			end
		end
	end

	-- Diagonal passes: keyed by (x + y), both sweep directions
	diag = {}

	for y = 0, height - 1 do
		for x = width - 1, 0, -1 do
			local index = y * width + x + 1
			local key = x + y
			local prevY = diag[key]

			if mask[index] then
				diag[key] = y
			elseif prevY then
				relax(index, y - prevY)
			end
		end
	end

	diag = {}

	for y = height - 1, 0, -1 do
		for x = 0, width - 1 do
			local index = y * width + x + 1
			local key = x + y
			local prevY = diag[key]

			if mask[index] then
				diag[key] = y
			elseif prevY then
				relax(index, prevY - y)
			end
		end
	end

	local out = love.image.newImageData(width, height)

	for y = 0, height - 1 do
		local rowOffset = y * width

		for x = 0, width - 1 do
			local d = dist[rowOffset + x + 1]
			local value = d >= 1 and d <= maxDist and d / 255 or 0

			out:setPixel(x, y, value, 0, 0, 1)
		end
	end

	return out
end

function M.buildDistanceImage(source, widthArg, heightArg, maxDistArg, thresholdArg)
	local image = love.graphics.newImage(M.buildDistanceImageData(source, widthArg, heightArg, maxDistArg, thresholdArg))

	image:setFilter("nearest", "nearest")

	return image
end

function M.getShader()
	if shader then
		return shader
	end

	shader = love.graphics.newShader([[
    extern vec4 glowColor;
    extern float maxRadius;
    extern float falloff;
    extern float baseAlpha;
    extern float pulse;

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float found = floor(Texel(tex, tc).r * 255.0 + 0.5);
      if (found < 0.5 || found > maxRadius + 0.001) return vec4(0.0);
      float u = (found - 1.0) / max(maxRadius, 0.5);
      float fade = pow(1.0 - clamp(u, 0.0, 1.0), falloff);
      float alpha = glowColor.a * baseAlpha * fade * pulse;
      return vec4(glowColor.rgb, alpha) * color;
    }
  ]])

	return shader
end

function M.release()
	if shader then
		pcall(shader.release, shader)

		shader = nil
	end
end

return M
