-- src/data/assets.lua
-- Asset loading module: loads and caches every sprite, UI image, sprite
-- font and audio cue used by the game, exposing them on the returned
-- table M (M.units, M.backgrounds, M.ui, M.icons, M.projectiles,
-- M.audio, ...). M.load(onProgress) performs the full load and reports
-- progress through the optional callback.
-- Reconstructed from LuaJIT bytecode.

local M = {}

M.tooltipStatIconFiles = {
	mouserleftsmall = "mouserleftsmall",
	gold = "gold",
	essence = "essence",
	pwr = "pwr",
	dist = "dist",
	spd = "spd",
	aspd = "aspd",
	atk = "atk",
	hp = "hp",
	fire = "fire",
	mouserightsmall = "mouserightsmall",
	joker_tooltip = "joker_tooltip",
	middle = "slot/middle",
	originite = "originite"
}

local imageCache = {}
local imageDataCache = {}
local progressCallback = nil

local function callProgress()
	if progressCallback then
		pcall(progressCallback)
	end
end

-- Try each candidate path in order; returns the image and the path that
-- worked (or nil and the first path when every candidate is missing).
local function loadFirstImage(paths)
	callProgress()

	for _, path in ipairs(paths) do
		if imageCache[path] then
			callProgress()

			return imageCache[path], path
		end

		if love.filesystem.getInfo(path, "file") then
			local ok, img = pcall(love.graphics.newImage, path)

			if ok and img then
				img:setFilter("nearest", "nearest")

				imageCache[path] = img

				callProgress()

				return img, path
			end
		end
	end

	callProgress()

	return nil, paths[1]
end

local function loadImageDataCached(path)
	if not path then
		return nil
	end

	if imageDataCache[path] then
		return imageDataCache[path]
	end

	callProgress()

	local ok, data = pcall(love.image.newImageData, path)

	callProgress()

	if not ok or not data then
		return nil
	end

	imageDataCache[path] = data

	return data
end

function M.getTooltipStatIcon(self, key)
	local cached

	if self and self.tooltipStatIcons then
		cached = self.tooltipStatIcons[key]
	end

	if not cached and M.tooltipStatIcons then
		cached = M.tooltipStatIcons[key]
	end

	if cached then
		return cached
	end

	local file = M.tooltipStatIconFiles[key]

	if not file then
		return nil
	end

	local paths = {
		"src/sprites/icons/tooltip/" .. file .. ".png",
		"sprites/icons/tooltip/" .. file .. ".png"
	}

	if key == "joker_tooltip" then
		paths[#paths + 1] = "src/sprites/icons/joker_tooltip.png"
		paths[#paths + 1] = "sprites/icons/joker_tooltip.png"
	end

	local img, used = loadFirstImage(paths)

	if img then
		M.tooltipStatIcons = M.tooltipStatIcons or {}
		M.tooltipStatIcons[key] = img
	end

	return img, used
end

-- Downscale an image onto a small canvas of the given height; returns
-- nil when the image is already small enough (or unusable).
local function makeSmallCanvas(img, target)
	if not img or not target then
		return nil
	end

	local w = img:getWidth()

	if img:getHeight() == 0 or w == 0 then
		return nil
	end

	local h = img:getHeight()

	if h <= target then
		return nil
	end

	local scale = target / h
	local canvas = love.graphics.newCanvas(math.max(1, math.floor(w * scale + 0.5)), target)

	canvas:setFilter("nearest", "nearest")
	love.graphics.push("all")
	love.graphics.setCanvas(canvas)
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.origin()
	love.graphics.setBlendMode("alpha", "premultiplied")
	love.graphics.setDefaultFilter("nearest", "nearest")
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(img, 0, 0, 0, scale, scale)
	love.graphics.pop()

	return canvas
end

-- All candidate locations/filenames for an icon base name.
local function candidatePaths(base)
	local exts = {
		".png",
		".PNG"
	}
	local names = {
		base
	}
	local result = {}

	for _, dir in ipairs({
		"src/sprites/icons",
		"src/sprites/icon",
		"src/sprites",
		"sprites/icons",
		"sprites/icon",
		"sprites",
		"src/assets/icons",
		"src/assets/icon",
		"src/assets",
		"assets/icons",
		"assets/icon",
		"assets",
		"src/icons",
		"icons",
		"icon"
	}) do
		for _, name in ipairs(names) do
			for _, ext in ipairs(exts) do
				table.insert(result, string.format("%s/%s%s", dir, name, ext))
			end
		end
	end

	return result
end

function M.load(onProgress)
	progressCallback = type(onProgress) == "function" and onProgress or nil

	callProgress()

	-- Scratch registers shared by the generated loading blocks below.
	local s4, s5, s6, s7, s8, s9, s10, s11, s12, s13, s14, s15, s16, s17, s18, s20, s24, s25, s26, s27, s28

	M.icons = {}
	M.iconsSmall = {}
	M.starIcon = loadFirstImage({
		"src/sprites/icons/battlefieldicons/star.png"
	})
	M.meta = {
		anyMissing = false,
		icons = {}
	}

	local tooltipNames = {
		H = "horse_tooltip",
		M = "mage_tooltip",
		S = "spear_tooltip",
		Joker = "joker_tooltip",
		A = "archer_tooltip",
		D = "duelist_tooltip",
		W = "warrior_tooltip"
	}

	for key, base in pairs({
		H = "horse",
		M = "mage",
		S = "spear",
		Joker = "joker",
		A = "archer",
		D = "duelist",
		W = "warrior"
	}) do
		local candidates = candidatePaths(base)
		local icon, used = loadFirstImage(candidates)

		M.icons[key] = icon or nil

		if key == "Joker" then
			M.icons.J = icon or nil
		end

		M.meta.icons[key] = {
			found = icon ~= nil,
			tried = candidates,
			used = used
		}

		if not icon then
			M.meta.anyMissing = true

			print(string.format("[assets] Missing icon for %s (tried like %s)", key, used))
		else
			print(string.format("[assets] Loaded icon for %s from %s", key, used))

			local tooltipName = tooltipNames[key]

			if not tooltipName then
				local small = makeSmallCanvas(icon, 8)

				if not small then
					print(string.format("[assets] iconsSmall %s uses original size %dx%d (<= target height)", key, icon:getWidth(), icon:getHeight()))
				else
					M.iconsSmall[key] = small

					print(string.format("[assets] iconsSmall %s size = %dx%d", key, small:getWidth(), small:getHeight()))
				end
			else
				local tooltipIcon, tooltipUsed = loadFirstImage(candidatePaths(tooltipName))

				if tooltipIcon then
					M.iconsSmall[key] = tooltipIcon

					print(string.format("[assets] iconsSmall %s loaded custom tooltip icon %dx%d from %s", key, tooltipIcon:getWidth(), tooltipIcon:getHeight(), tooltipUsed))
				else
					local small = makeSmallCanvas(icon, 8)

					if not small then
						print(string.format("[assets] iconsSmall %s uses original size %dx%d (<= target height)", key, icon:getWidth(), icon:getHeight()))
					else
						M.iconsSmall[key] = small

						print(string.format("[assets] iconsSmall %s size = %dx%d", key, small:getWidth(), small:getHeight()))
					end
				end
			end
		end
	end

	M.tooltipStatIcons = {}
	M.meta.tooltipStatIcons = {}

	for key in pairs(M.tooltipStatIconFiles) do
		local img, used = M:getTooltipStatIcon(key)

		M.tooltipStatIcons[key] = img
		M.meta.tooltipStatIcons[key] = {
			found = img ~= nil,
			used = used
		}

		if not img then
			M.meta.anyMissing = true

			print(string.format("[assets] Missing tooltip stat icon %s (tried like %s)", key, used))
		else
			print(string.format("[assets] tooltipStatIcons %s loaded from %s (%dx%d)", key, used, img:getWidth(), img:getHeight()))
		end
	end

	local function byteToUnit(x)
		return x / 255
	end

	local hpTarget = {
		byteToUnit(119),
		byteToUnit(85),
		byteToUnit(51)
	}
	local atkTarget = {
		byteToUnit(215),
		byteToUnit(98),
		byteToUnit(98)
	}
	local aspdTarget = {
		byteToUnit(98),
		byteToUnit(215),
		byteToUnit(215)
	}
	local white = {
		1,
		1,
		1
	}
	local tolerance = 0.013725490196078431

	local function colorNear(r, g, b, target)
		return math.abs(r - target[1]) <= tolerance and math.abs(g - target[2]) <= tolerance and math.abs(b - target[3]) <= tolerance
	end

	local function recolorIconData(data, kind)
		data:mapPixel(function (x, y, r, g, b, a)
			if kind == "hp" then
				if colorNear(r, g, b, hpTarget) then
					return white[1], white[2], white[3], a
				end
			elseif kind == "atk" then
				if colorNear(r, g, b, atkTarget) then
					return white[1], white[2], white[3], a
				end
			elseif kind == "aspd" then
				if colorNear(r, g, b, aspdTarget) then
					return white[1], white[2], white[3], a
				end
			elseif kind == "dist" then
				if colorNear(r, g, b, atkTarget) then
					return 0, 0, 0, 0
				end

				if colorNear(r, g, b, hpTarget) then
					return white[1], white[2], white[3], a
				end
			end

			return r, g, b, a
		end)
	end

	M.tooltipStatIconsClassCard = {}
	M.meta.tooltipStatIconsClassCard = {}

	local classNames = {
		hp = "hp_class",
		dist = "dist_class",
		aspd = "aspd_class",
		atk = "atk_class"
	}

	for key in pairs(M.tooltipStatIconFiles) do
		local fallbackIcon = M.tooltipStatIcons[key]
		local className = classNames[key]

		if className then
			local img, used = loadFirstImage({
				"src/sprites/icons/tooltip/" .. className .. ".png",
				"sprites/icons/tooltip/" .. className .. ".png"
			})

			if img then
				local final = img
				local ok, data = pcall(love.image.newImageData, used)

				if ok and data then
					recolorIconData(data, key)

					local ok2, recolored = pcall(love.graphics.newImage, data)

					if ok2 and recolored then
						recolored:setFilter("nearest", "nearest")

						final = recolored
					end
				end

				M.tooltipStatIconsClassCard[key] = final
				M.meta.tooltipStatIconsClassCard[key] = {
					ok = true,
					used = used
				}

				print(string.format("[assets] tooltipStatIconsClassCard %s loaded from %s (%dx%d)", key, used, final:getWidth(), final:getHeight()))
			else
				M.tooltipStatIconsClassCard[key] = fallbackIcon
				M.meta.tooltipStatIconsClassCard[key] = {
					fallback = true,
					ok = false,
					used = used
				}

				print(string.format("[assets] Missing class-card stat icon %s (tried like %s)", key, used))
			end
		elseif fallbackIcon then
			M.tooltipStatIconsClassCard[key] = fallbackIcon
			M.meta.tooltipStatIconsClassCard[key] = {
				shared = true,
				ok = true
			}
		end
	end

	M.units = {}
	M.unitsMeta = {}

	loadFirstImage({
		"src/sprites/icons/imprinticons/03Fear.png"
	})

	local loadUnitSprite
	loadUnitSprite = function(name, paths, frameW, frameH, animDefs)
		local image, used = loadFirstImage(paths)

		if not image then
			M.unitsMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing unit sprite %s (tried like %s)", name, used))

			return
		end

		local imageData = loadImageDataCached(used)
		local iw = image:getWidth()
		local ih = image:getHeight()
		local cols = math.max(1, math.floor(iw / frameW))
		local rows = math.max(1, math.floor(ih / frameH))
		local quads = {}
		local bounds = {}
		local animations = {}

		-- Tight alpha bounds of one frame, relative to the frame origin.
		local function trimFrame(x, y)
			if not imageData then
				return {
					x = 0,
					y = 0,
					w = frameW,
					h = frameH
				}
			end

			if x < 0 or y < 0 or iw < x + frameW or ih < y + frameH then
				return {
					x = 0,
					y = 0,
					w = frameW,
					h = frameH
				}
			end

			local minX = frameW
			local minY = frameH
			local maxX = -1
			local maxY = -1

			for dy = 0, frameH - 1 do
				for dx = 0, frameW - 1 do
					local px = x + dx
					local py = y + dy

					if px >= 0 and py >= 0 and iw > px and ih > py then
						local r, g, b, a = imageData:getPixel(px, py)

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

			if maxX < minX or maxY < minY then
				return {
					x = 0,
					y = 0,
					w = frameW,
					h = frameH
				}
			end

			return {
				x = minX,
				y = minY,
				w = maxX - minX + 1,
				h = maxY - minY + 1
			}
		end

		for animName, def in pairs(animDefs) do
			local copy = {}

			for k, v in pairs(def) do
				copy[k] = v
			end

			local rowIndex = (def.row or 1) - 1
			local yVal = tonumber(def.y)
			local x = tonumber(def.x) or 0
			local stepX = tonumber(def.stepX) or frameW
			local y = yVal or rowIndex * frameH

			if stepX <= 0 or x < 0 or iw < x + frameW then
				print(string.format("[assets] Warning: %s.%s x=%d stepX=%d out of range (image width=%d). Skipping.", name, animName, x, stepX, iw))
			elseif not yVal and (rowIndex < 0 or rows <= rowIndex) then
				print(string.format("[assets] Warning: %s.%s row=%d out of range (max rows=%d). Skipping.", name, animName, def.row or 1, rows))
			elseif y < 0 or ih < y + frameH then
				print(string.format("[assets] Warning: %s.%s y=%d out of range (image height=%d). Skipping.", name, animName, y, ih))
			else
				local requested = math.max(1, math.floor(tonumber(def.frames) or 1))
				local avail = math.max(1, math.floor((iw - x - frameW) / stepX) + 1)
				local frames = math.max(1, math.min(requested, avail))

				copy.frames = frames
				copy.speed = tonumber(def.speed) or 0.1

				if copy.speed <= 0 then
					copy.speed = 0.1
				end

				copy.loop = def.loop == true
				animations[animName] = copy

				if frames < requested then
					print(string.format("[assets] Warning: %s.%s frames=%d exceeds available columns=%d. Clamped to %d.", name, animName, requested, avail, frames))
				end

				quads[animName] = {}
				bounds[animName] = {}

				for i = 0, frames - 1 do
					local qx = x + i * stepX
					local qy = y

					table.insert(quads[animName], love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))

					bounds[animName][i + 1] = trimFrame(qx, qy)

					callProgress()
				end
			end
		end

		M.units[name] = {
			image = image,
			imageData = imageData,
			frameW = frameW,
			frameH = frameH,
			quads = quads,
			animations = animations,
			bounds = bounds
		}
		M.unitsMeta[name] = {
			found = true,
			hasBounds = true,
			used = used,
			iw = iw,
			ih = ih,
			frameW = frameW,
			frameH = frameH,
			hasImageData = imageData ~= nil
		}

		print(string.format("[assets] Loaded unit sprite %s from %s (%dx%d)", name, used, iw, ih))

		return M.units[name]
	end

		loadUnitSprite("Jester", {
			"src/sprites/units/Jester/01SpecialJester.png",
			"sprites/units/Jester/01SpecialJester.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.12,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		M.units.Joker = M.units.Jester
		M.units.J = M.units.Jester
		M.units["광대"] = M.units.Jester
		M.units["광대 (Jester)"] = M.units.Jester

		loadUnitSprite("Trickster", {
			"src/sprites/units/Jester/02SpecialJester_01.png",
			"sprites/units/Jester/02SpecialJester_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		M.units.Jester02 = M.units.Trickster
		M.units["트릭스터"] = M.units.Trickster
		M.units["트릭스터 (Trickster)"] = M.units.Trickster

		loadUnitSprite("Illusionist", {
			"src/sprites/units/Jester/03SpecialJester_01_01.png",
			"sprites/units/Jester/03SpecialJester_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		M.units.Jester03 = M.units.Illusionist
		M.units["환술사"] = M.units.Illusionist
		M.units["환술사 (Illusionist)"] = M.units.Illusionist

		loadUnitSprite("FerretTamer", {
			"src/sprites/units/Jester/02SpecialJester_02.png",
			"sprites/units/Jester/02SpecialJester_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.12,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		M.units["Ferret Tamer"] = M.units.FerretTamer
		M.units["페럿 조련사"] = M.units.FerretTamer
		M.units["페럿 조련사 (Ferret Tamer)"] = M.units.FerretTamer

		loadUnitSprite("Ringmaster", {
			"src/sprites/units/Jester/03SpecialJester_02_01.png",
			"sprites/units/Jester/03SpecialJester_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.12,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		M.units.Jester03_02 = M.units.Ringmaster
		M.units["서커스 단장"] = M.units.Ringmaster
		M.units["서커스 단장 (Ringmaster)"] = M.units.Ringmaster
		local anims1 = {
			idle = {
				speed = 0.18,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.16,
				frames = 6,
				loop = true,
				row = 2
			},
			walk2 = {
				speed = 0.16,
				frames = 6,
				loop = true,
				row = 3
			},
			give = {
				speed = 0.18,
				frames = 5,
				loop = false,
				row = 4
			}
		}

		loadUnitSprite("Ferret", {
			"src/sprites/units/Jester/02SpecialJester_02_Ferret.png",
			"sprites/units/Jester/02SpecialJester_02_Ferret.png"
		}, 32, 32, anims1)

		M.units["페럿"] = M.units.Ferret
		M.units["페럿 (Ferret)"] = M.units.Ferret

		loadUnitSprite("RingmasterFerret", {
			"src/sprites/units/Jester/03SpecialJester_02_01_Ferret.png",
			"sprites/units/Jester/03SpecialJester_02_01_Ferret.png"
		}, 32, 32, anims1)
		loadUnitSprite("MiniSwordMan", {
			"src/sprites/units/SwordMan/01Normal/01NormalSwordMan.png",
			"sprites/units/SwordMan/01Normal/01NormalSwordMan.png",
			"src/sprites/units/MiniSwordMan.png",
			"sprites/units/MiniSwordMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("기병", {
			"src/sprites/units/HorseMan/01Normal/01MiniHorseMan.png",
			"sprites/units/HorseMan/01Normal/01MiniHorseMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 8,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			walk2 = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.1,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("돌격병", {
			"src/sprites/units/HorseMan/01Normal/02MiniHorseMan_01.png",
			"sprites/units/HorseMan/01Normal/02MiniHorseMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 8,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			walk2 = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.1,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("도끼 기병", {
			"src/sprites/units/HorseMan/01Normal/02MiniHorseMan_02.png",
			"sprites/units/HorseMan/01Normal/02MiniHorseMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.1,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		local anims2 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("MiniHorseMan03", {
			"src/sprites/units/HorseMan/01Normal/03MiniHorseMan_01_01.png",
			"sprites/units/HorseMan/01Normal/03MiniHorseMan_01_01.png"
		}, 32, 32, anims2)
		loadUnitSprite("중기병", {
			"src/sprites/units/HorseMan/01Normal/03MiniHorseMan_01_01.png",
			"sprites/units/HorseMan/01Normal/03MiniHorseMan_01_01.png"
		}, 32, 32, anims2)

		local anims3 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("철기병", {
			"src/sprites/units/HorseMan/02Advance/01AdvanceHorseMan.png",
			"sprites/units/HorseMan/02Advance/01AdvanceHorseMan.png"
		}, 32, 32, anims3)
		loadUnitSprite("엘프 기병", {
			"src/sprites/units/HorseMan/02Advance/02AdvanceHorseMan_01.png",
			"sprites/units/HorseMan/02Advance/02AdvanceHorseMan_01.png"
		}, 32, 32, anims3)

		local anims4 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 3
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 4
			}
		}

		loadUnitSprite("야만 기병", {
			"src/sprites/units/HorseMan/02Advance/02AdvanceHorseMan_02.png",
			"sprites/units/HorseMan/02Advance/02AdvanceHorseMan_02.png"
		}, 32, 32, anims4)
		loadUnitSprite("광폭 기병", {
			"src/sprites/units/HorseMan/02Advance/03AdvanceHorseMan_02_01.png",
			"sprites/units/HorseMan/02Advance/03AdvanceHorseMan_02_01.png"
		}, 32, 32, anims4)
		loadUnitSprite("하이 엘프 기병", {
			"src/sprites/units/HorseMan/02Advance/03AdvanceHorseMan_01_01.png",
			"sprites/units/HorseMan/02Advance/03AdvanceHorseMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			fly = {
				speed = 0.14,
				frames = 4,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})

		local anims5 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("MiniHorseMan03_hp02", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png"
		}, 32, 32, anims5)
		loadUnitSprite("성기병", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png"
		}, 32, 32, anims5)
		loadUnitSprite("성기병 (Holy Cavalier)", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp02.png"
		}, 32, 32, anims5)
		loadUnitSprite("그리즐", {
			"src/sprites/units/MiniHorseMan/04MiniHorseMan_01_02_01.png",
			"sprites/units/MiniHorseMan/04MiniHorseMan_01_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})

		local anims6 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			attack4 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 9
			}
		}

		loadUnitSprite("데스 나이트", {
			"src/sprites/units/MiniHorseMan/04MiniHorseMan_02_02_01.png",
			"sprites/units/MiniHorseMan/04MiniHorseMan_02_02_01.png"
		}, 32, 32, anims6)
		loadUnitSprite("Death Knight", {
			"src/sprites/units/MiniHorseMan/04MiniHorseMan_02_02_01.png",
			"sprites/units/MiniHorseMan/04MiniHorseMan_02_02_01.png"
		}, 32, 32, anims6)

		local anims7 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("우르간", {
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_01_02_01_01.png",
			"sprites/units/MiniHorseMan/05MiniHorseMan_01_02_01_01.png"
		}, 32, 32, anims7)
		loadUnitSprite("Urgan", {
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_01_02_01_01.png",
			"sprites/units/MiniHorseMan/05MiniHorseMan_01_02_01_01.png"
		}, 32, 32, anims7)

		local anims8 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 3
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 4
			}
		}

		loadUnitSprite("데스 로드", {
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_02_02_01_01.png",
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_02_02_01_01.png"
		}, 32, 32, anims8)
		loadUnitSprite("Death Lord", {
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_02_02_01_01.png",
			"src/sprites/units/MiniHorseMan/05MiniHorseMan_02_02_01_01.png"
		}, 32, 32, anims8)
		loadUnitSprite("MiniSwordMan02", {
			"src/sprites/units/SwordMan/01Normal/02NormalSwordMan_01.png",
			"sprites/units/SwordMan/01Normal/02NormalSwordMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("MiniSwordMan03", {
			"src/sprites/units/SwordMan/01Normal/03NormalSwordMan_01_01.png",
			"sprites/units/SwordMan/01Normal/03NormalSwordMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해적", {
			"src/sprites/units/SwordMan/01Normal/02NormalSwordMan_02.png",
			"sprites/units/SwordMan/01Normal/02NormalSwordMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("기사", {
			"src/sprites/units/SwordMan/01Normal/03NormalSwordMan_01_01.png",
			"sprites/units/SwordMan/01Normal/03NormalSwordMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("플레어", {
			"src/sprites/units/SwordMan/03Rare/03RareSwordMan_02_01.png",
			"sprites/units/SwordMan/03Rare/03RareSwordMan_02_01.png"
		}, 40, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.1,
				frames = 10,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("마그누스", {
			"src/sprites/units/SwordMan/04Legend/03LegendSwordMan_02_01.png",
			"sprites/units/SwordMan/04Legend/03LegendSwordMan_02_01.png"
		}, 66, 32, {
			idle = {
				speed = 0.15,
				frames = 6,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.04,
				frames = 10,
				loop = false,
				row = 4
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})

		if M.units["마그누스"] then
			M.units["마그누스"].shadowBaseWidth = 18
			M.units["마그누스"].shadowPower = 2
		end

		loadUnitSprite("암기사", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_hp02.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_hp02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("성기사", {
			"src/sprites/units/SwordMan/03Rare/02RareSwordMan_01.png",
			"sprites/units/SwordMan/03Rare/02RareSwordMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("팔라딘", {
			"src/sprites/units/MiniSwordMan/04MiniSwordMan_01_02_01.png",
			"sprites/units/MiniSwordMan/04MiniSwordMan_01_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("레버넌트", {
			"src/sprites/units/MiniSwordMan/04MiniSwordMan_01_02_02.png",
			"sprites/units/MiniSwordMan/04MiniSwordMan_01_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("드루이드", {
			"src/sprites/units/PrinceMan/02Advance/01AdvancePrinceMan.png",
			"sprites/units/PrinceMan/02Advance/01AdvancePrinceMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엔트", {
			"src/sprites/units/PrinceMan/02Advance/02AdvancePrinceMan_01.png",
			"sprites/units/PrinceMan/02Advance/02AdvancePrinceMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("빅터", {
			"src/sprites/units/PrinceMan/02Advance/02AdvancePrinceMan_02.png",
			"sprites/units/PrinceMan/02Advance/02AdvancePrinceMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엔트로드", {
			"src/sprites/units/PrinceMan/02Advance/03AdvancePrinceMan_01_01.png",
			"sprites/units/PrinceMan/02Advance/03AdvancePrinceMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("프랑켄슈타인", {
			"src/sprites/units/PrinceMan/02Advance/03AdvancePrinceMan_02_01.png",
			"sprites/units/PrinceMan/02Advance/03AdvancePrinceMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("바그", {
			"src/sprites/units/SwordMan/02Advance/03AdvanceSwordMan_02_01.png",
			"sprites/units/SwordMan/02Advance/03AdvanceSwordMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("암검사", {
			"src/sprites/units/SwordMan/04Legend/02LegendSwordMan_02.png",
			"sprites/units/SwordMan/04Legend/02LegendSwordMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("마검사", {
			"src/sprites/units/SwordMan/04Legend/02LegendSwordMan_01.png",
			"sprites/units/SwordMan/04Legend/02LegendSwordMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("게이즈", {
			"src/sprites/units/SwordMan/04Legend/03LegendSwordMan_01_01.png",
			"sprites/units/SwordMan/04Legend/03LegendSwordMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프기사", {
			"src/sprites/units/SwordMan/02Advance/03AdvanceSwordMan_01_01.png",
			"sprites/units/SwordMan/02Advance/03AdvanceSwordMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.1,
				frames = 12,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.12,
				frames = 9,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("해골 투사", {
			"src/sprites/units/SwordMan/04Legend/01LegendSwordMan.png",
			"sprites/units/SwordMan/04Legend/01LegendSwordMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("공허기사", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_atk01.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_atk01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("화염기사", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_atk02.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_atk02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 8,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			shield2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			attack2 = {
				speed = 0.08,
				frames = 15,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 9
			}
		})
		loadUnitSprite("사신기사", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_atk03.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_atk03.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프병사", {
			"src/sprites/units/SwordMan/02Advance/02AdvanceSwordMan_01.png",
			"sprites/units/SwordMan/02Advance/02AdvanceSwordMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("사수 병사", {
			"src/sprites/units/SwordMan/02Advance/02AdvanceSwordMan_02.png",
			"sprites/units/SwordMan/02Advance/02AdvanceSwordMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해골 투사_aspd02", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_aspd02.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_aspd02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("야수기사", {
			"src/sprites/units/MiniSwordMan/03MiniSwordMan_aspd03.png",
			"sprites/units/MiniSwordMan/03MiniSwordMan_aspd03.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("투사", {
			"src/sprites/units/SwordMan/03Rare/01RareSwordMan.png",
			"sprites/units/SwordMan/03Rare/01RareSwordMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("템플러", {
			"src/sprites/units/SwordMan/03Rare/03RareSwordMan_01_01.png",
			"sprites/units/SwordMan/03Rare/03RareSwordMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("염투사", {
			"src/sprites/units/SwordMan/03Rare/02RareSwordMan_02.png",
			"sprites/units/SwordMan/03Rare/02RareSwordMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 8,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			shield2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			attack2 = {
				speed = 0.08,
				frames = 15,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 9
			}
		})
		loadUnitSprite("총포수", {
			"src/sprites/units/ArcherMan/03Rare/01RareArcherMan.png",
			"sprites/units/ArcherMan/03Rare/01RareArcherMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("화포수", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_01.png",
			"sprites/units/ArcherMan/03Rare/02RareArcherMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("척탄병", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_02.png",
			"sprites/units/ArcherMan/03Rare/02RareArcherMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("캐노니어", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_01_01.png",
			"sprites/units/ArcherMan/03Rare/03RareArcherMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("폭파대장", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_02_01.png",
			"sprites/units/ArcherMan/03Rare/03RareArcherMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("MiniArcherMan", {
			"src/sprites/units/ArcherMan/01Normal/01NormalArcherMan.png",
			"sprites/units/ArcherMan/01Normal/01NormalArcherMan.png",
			"src/sprites/units/MiniArcherMan.png",
			"sprites/units/MiniArcherMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.15,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("MiniArcherMan02", {
			"src/sprites/units/ArcherMan/01Normal/02NormalArcherMan_01.png",
			"sprites/units/ArcherMan/01Normal/02NormalArcherMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프궁수", {
			"src/sprites/units/MiniArcherMan/02MiniArcherMan_02.png",
			"sprites/units/MiniArcherMan/02MiniArcherMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("MiniArcherMan03", {
			"src/sprites/units/ArcherMan/01Normal/03NormalArcherMan_01_01.png",
			"sprites/units/ArcherMan/01Normal/03NormalArcherMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("순찰자", {
			"src/sprites/units/ArcherMan/01Normal/02NormalArcherMan_02.png",
			"sprites/units/ArcherMan/01Normal/02NormalArcherMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("정찰병", {
			"src/sprites/units/ArcherMan/02Advance/01AdvanceArcherMan.png",
			"sprites/units/ArcherMan/02Advance/01AdvanceArcherMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프 궁수", {
			"src/sprites/units/ArcherMan/02Advance/02AdvanceArcherMan_01.png",
			"sprites/units/ArcherMan/02Advance/02AdvanceArcherMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("레인저", {
			"src/sprites/units/ArcherMan/02Advance/02AdvanceArcherMan_02.png",
			"sprites/units/ArcherMan/02Advance/02AdvanceArcherMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			reload = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("하이 엘프", {
			"src/sprites/units/ArcherMan/02Advance/03AdvanceArcherMan_01_01.png",
			"sprites/units/ArcherMan/02Advance/03AdvanceArcherMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 13,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("데드아이", {
			"src/sprites/units/ArcherMan/02Advance/03AdvanceArcherMan_02_01.png",
			"sprites/units/ArcherMan/02Advance/03AdvanceArcherMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("로빈 후드", {
			"src/sprites/units/MiniArcherMan/04MiniArcherMan_01_02_01.png",
			"sprites/units/MiniArcherMan/04MiniArcherMan_01_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("그린 섀도우", {
			"src/sprites/units/MiniArcherMan/05MiniArcherMan_01_02_01_01.png",
			"sprites/units/MiniArcherMan/05MiniArcherMan_01_02_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("바이올", {
			"src/sprites/units/MiniArcherMan/04MiniArcherMan_02_02_02.png",
			"sprites/units/MiniArcherMan/04MiniArcherMan_02_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 14,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("바이올렛 둠", {
			"src/sprites/units/MiniArcherMan/05MiniArcherMan_02_02_02_01.png",
			"sprites/units/MiniArcherMan/05MiniArcherMan_02_02_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 14,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("엘프 사수", {
			"src/sprites/units/MiniArcherMan/03MiniArcherMan_02_01.png",
			"sprites/units/MiniArcherMan/03MiniArcherMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 13,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해골 사수", {
			"src/sprites/units/MiniArcherMan/03MiniArcherMan_02_02.png",
			"sprites/units/MiniArcherMan/03MiniArcherMan_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("암사수", {
			"src/sprites/units/MiniArcherMan/03MiniArcherMan_hp02.png",
			"sprites/units/MiniArcherMan/03MiniArcherMan_hp02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 14,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("명사수", {
			"src/sprites/units/ArcherMan/01Normal/03NormalArcherMan_02_01.png",
			"sprites/units/ArcherMan/01Normal/03NormalArcherMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("MiniSpearMan", {
			"src/sprites/units/SpearMan/01Normal/01NormalSpearMan.png",
			"sprites/units/SpearMan/01Normal/01NormalSpearMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("MiniSpearMan02", {
			"src/sprites/units/SpearMan/01Normal/02NormalSpearMan_01.png",
			"sprites/units/SpearMan/01Normal/02NormalSpearMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("보병", {
			"src/sprites/units/SpearMan/02Advance/01AdvanceSpearMan.png",
			"sprites/units/SpearMan/02Advance/01AdvanceSpearMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("엘프 보병", {
			"src/sprites/units/SpearMan/02Advance/02AdvanceSpearMan_01.png",
			"sprites/units/SpearMan/02Advance/02AdvanceSpearMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("바이킹", {
			"src/sprites/units/SpearMan/02Advance/02AdvanceSpearMan_02.png",
			"sprites/units/SpearMan/02Advance/02AdvanceSpearMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("하이 엘프 보병", {
			"src/sprites/units/SpearMan/02Advance/03AdvanceSpearMan_01_01.png",
			"sprites/units/SpearMan/02Advance/03AdvanceSpearMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.1,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("바바리안", {
			"src/sprites/units/SpearMan/02Advance/03AdvanceSpearMan_02_01.png",
			"sprites/units/SpearMan/02Advance/03AdvanceSpearMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("엘프창병", {
			"src/sprites/units/MiniSpearMan/02MiniSpearMan_02.png",
			"sprites/units/MiniSpearMan/02MiniSpearMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("약탈자", {
			"src/sprites/units/SpearMan/01Normal/02NormalSpearMan_02.png",
			"sprites/units/SpearMan/01Normal/02NormalSpearMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("무법자", {
			"src/sprites/units/SpearMan/01Normal/03NormalSpearMan_02_01.png",
			"sprites/units/SpearMan/01Normal/03NormalSpearMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})

		local anims9 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("MiniSpearMan03", {
			"src/sprites/units/SpearMan/01Normal/03NormalSpearMan_01_01.png",
			"sprites/units/SpearMan/01Normal/03NormalSpearMan_01_01.png"
		}, 32, 32, anims9)
		loadUnitSprite("근위병", {
			"src/sprites/units/SpearMan/01Normal/03NormalSpearMan_01_01.png",
			"sprites/units/SpearMan/01Normal/03NormalSpearMan_01_01.png"
		}, 32, 32, anims9)
		loadUnitSprite("침묵병", {
			"src/sprites/units/MiniSpearMan/03MiniSpearMan_hp02.png",
			"sprites/units/MiniSpearMan/03MiniSpearMan_hp02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘드가드", {
			"src/sprites/units/MiniSpearMan/03MiniSpearMan_hp03.png",
			"sprites/units/MiniSpearMan/03MiniSpearMan_hp03.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("허스칼", {
			"src/sprites/units/MiniSpearMan/03MiniSpearMan_01_02.png",
			"sprites/units/MiniSpearMan/03MiniSpearMan_01_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("엘프 근위병", {
			"src/sprites/units/MiniSpearMan/03MiniSpearMan_02_01.png",
			"sprites/units/MiniSpearMan/03MiniSpearMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해골 근위병", {
			"src/sprites/units/MiniSpearMan/03MiniSpearMan_02_02.png",
			"sprites/units/MiniSpearMan/03MiniSpearMan_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("크러셔", {
			"src/sprites/units/MiniSpearMan/04MiniSpearMan_02_01_02.png",
			"sprites/units/MiniSpearMan/04MiniSpearMan_02_01_02.png"
		}, 40, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 14,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("젠", {
			"src/sprites/units/MiniSpearMan/05MiniSpearMan_02_01_02_01.png",
			"sprites/units/MiniSpearMan/05MiniSpearMan_02_01_02_01.png"
		}, 48, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 17,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("소울 리퍼", {
			"src/sprites/units/MiniSpearMan/04MiniSpearMan_02_02_01.png",
			"sprites/units/MiniSpearMan/04MiniSpearMan_02_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.1,
				frames = 8,
				loop = false,
				row = 3
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 5
			}
		})
		loadUnitSprite("결투사", {
			"src/sprites/units/PrinceMan/01Normal/01MiniPrinceMan.png",
			"sprites/units/PrinceMan/01Normal/01MiniPrinceMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("황제", {
			"src/sprites/units/PrinceMan/01Normal/02MiniPrinceMan_01.png",
			"sprites/units/PrinceMan/01Normal/02MiniPrinceMan_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			drink = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 2
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("베테랑", {
			"src/sprites/units/PrinceMan/01Normal/02MiniPrinceMan_02.png",
			"sprites/units/PrinceMan/01Normal/02MiniPrinceMan_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해적왕", {
			"src/sprites/units/SwordMan/01Normal/03NormalSwordMan_02_01.png",
			"sprites/units/SwordMan/01Normal/03NormalSwordMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("철퇴병", {
			"src/sprites/units/SwordMan/02Advance/01AdvanceSwordMan.png",
			"sprites/units/SwordMan/02Advance/01AdvanceSwordMan.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})

		local anims10 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.18,
				frames = 4,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("검황", {
			"src/sprites/units/PrinceMan/01Normal/03MiniPrinceMan_01_01.png",
			"sprites/units/PrinceMan/01Normal/03MiniPrinceMan_01_01.png"
		}, 32, 32, anims10)
		loadUnitSprite("검황 (Warlord)", {
			"src/sprites/units/PrinceMan/01Normal/03MiniPrinceMan_01_01.png",
			"sprites/units/PrinceMan/01Normal/03MiniPrinceMan_01_01.png"
		}, 32, 32, anims10)
		loadUnitSprite("장군", {
			"src/sprites/units/PrinceMan/01Normal/03MiniPrinceMan_02_01.png",
			"sprites/units/PrinceMan/01Normal/03MiniPrinceMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("성황", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_01_01.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			shout = {
				speed = 0.1,
				frames = 7,
				loop = false,
				row = 2
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			attack3 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 7
			},
			attack4 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 8
			},
			attack5 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 9
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 10
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 11
			}
		})
		loadUnitSprite("검성제", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_01_02.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_01_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 13,
				loop = false,
				row = 6
			},
			attack4 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 9
			}
		})
		loadUnitSprite("망령", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_02_02.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("글로리", {
			"src/sprites/units/MiniPrinceMan/04MiniPrinceMan_01_01_02.png",
			"sprites/units/MiniPrinceMan/04MiniPrinceMan_01_01_02.png"
		}, 40, 40, {
			idle = {
				speed = 0.15,
				frames = 5,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 5,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 3
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 5
			}
		})
		loadUnitSprite("루시엘", {
			"src/sprites/units/MiniPrinceMan/05MiniPrinceMan_01_01_02_01.png",
			"sprites/units/MiniPrinceMan/05MiniPrinceMan_01_01_02_01.png"
		}, 40, 40, {
			idle = {
				speed = 0.15,
				frames = 6,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.1,
				frames = 6,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("글룸", {
			"src/sprites/units/MiniPrinceMan/04MiniPrinceMan_02_02_01.png",
			"sprites/units/MiniPrinceMan/04MiniPrinceMan_02_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 6,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 3
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 5
			}
		})
		loadUnitSprite("카오스", {
			"src/sprites/units/MiniPrinceMan/05MiniPrinceMan_02_02_01_01.png",
			"sprites/units/MiniPrinceMan/05MiniPrinceMan_02_02_01_01.png"
		}, 48, 48, {
			idle = {
				speed = 0.15,
				frames = 8,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 8,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})

		if M.units["카오스"] then
			M.units["카오스"].shadowScale = 1
			M.units["카오스"].shadowBaseWidth = 26
			M.units["카오스"].shadowPower = 2
		end

		local anims11 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("암흑장군", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_hp02.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_hp02.png"
		}, 32, 32, anims11)
		loadUnitSprite("암흑장군 (Darklord)", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_hp02.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_hp02.png"
		}, 32, 32, anims11)

		local anims12 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("우드워든", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_hp03.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_hp03.png"
		}, 32, 32, anims12)
		loadUnitSprite("우드워든 (Wood Warden)", {
			"src/sprites/units/MiniPrinceMan/03MiniPrinceMan_hp03.png",
			"sprites/units/MiniPrinceMan/03MiniPrinceMan_hp03.png"
		}, 32, 32, anims12)
		loadUnitSprite("MiniMage", {
			"src/sprites/units/Mage/01Normal/01NormalMage.png",
			"sprites/units/Mage/01Normal/01NormalMage.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("안틀러", {
			"src/sprites/units/MiniMage/05MiniMage_02_01_02_01.png",
			"sprites/units/MiniMage/05MiniMage_02_01_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("주술사", {
			"src/sprites/units/Mage/01Normal/02NormalMage_01.png",
			"sprites/units/Mage/01Normal/02NormalMage_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			attack4 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 9
			}
		})
		loadUnitSprite("마도사", {
			"src/sprites/units/Mage/02Advance/01AdvanceMage.png",
			"sprites/units/Mage/02Advance/01AdvanceMage.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프법사", {
			"src/sprites/units/Mage/02Advance/02AdvanceMage_01.png",
			"sprites/units/Mage/02Advance/02AdvanceMage_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("야생법사", {
			"src/sprites/units/Mage/02Advance/02AdvanceMage_02.png",
			"sprites/units/Mage/02Advance/02AdvanceMage_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("원시법사", {
			"src/sprites/units/Mage/02Advance/03AdvanceMage_02_01.png",
			"sprites/units/Mage/02Advance/03AdvanceMage_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("대주술사", {
			"src/sprites/units/Mage/01Normal/03NormalMage_01_01.png",
			"sprites/units/Mage/01Normal/03NormalMage_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("치유술사", {
			"src/sprites/units/Mage/01Normal/02NormalMage_02.png",
			"sprites/units/Mage/01Normal/02NormalMage_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.068,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("대사제", {
			"src/sprites/units/Mage/01Normal/03NormalMage_02_01.png",
			"sprites/units/Mage/01Normal/03NormalMage_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 7,
				loop = true,
				row = 2
			},
			wand = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 4
			},
			throw = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 6
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 9
			}
		})
		loadUnitSprite("엘프 현자", {
			"src/sprites/units/Mage/02Advance/03AdvanceMage_01_01.png",
			"sprites/units/Mage/02Advance/03AdvanceMage_01_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("루나 현자", {
			"src/sprites/units/MiniMage/04MiniMage_02_01_02.png",
			"sprites/units/MiniMage/04MiniMage_02_01_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("해골 마도사", {
			"src/sprites/units/MiniMage/03MiniMage_02_02.png",
			"sprites/units/MiniMage/03MiniMage_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("엘프 주술사", {
			"src/sprites/units/MiniMage/02MiniMage_02.png",
			"sprites/units/MiniMage/02MiniMage_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 8
			}
		})

		local anims13 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("현자 엘프", {
			"src/sprites/units/MiniMage/03MiniMage_hp01.png",
			"sprites/units/MiniMage/03MiniMage_hp01.png"
		}, 32, 32, anims13)
		loadUnitSprite("현자 엘프 (Elf Sage)", {
			"src/sprites/units/MiniMage/03MiniMage_hp01.png",
			"sprites/units/MiniMage/03MiniMage_hp01.png"
		}, 32, 32, anims13)

		local anims14 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("암흑술사", {
			"src/sprites/units/MiniMage/03MiniMage_hp02.png",
			"sprites/units/MiniMage/03MiniMage_hp02.png"
		}, 32, 32, anims14)
		loadUnitSprite("암흑술사 (Shadow Sorcerer)", {
			"src/sprites/units/MiniMage/03MiniMage_hp02.png",
			"sprites/units/MiniMage/03MiniMage_hp02.png"
		}, 32, 32, anims14)

		local anims15 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("본메이지", {
			"src/sprites/units/MiniMage/03MiniMage_hp03.png",
			"sprites/units/MiniMage/03MiniMage_hp03.png"
		}, 32, 32, anims15)
		loadUnitSprite("본메이지 (Bone Mage)", {
			"src/sprites/units/MiniMage/03MiniMage_hp03.png",
			"sprites/units/MiniMage/03MiniMage_hp03.png"
		}, 32, 32, anims15)

		local anims16 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 3,
				loop = false,
				row = 6
			}
		}
		local anims17 = {
			"src/sprites/enemy/Eyes/01EyeCrawler.png",
			"sprites/enemy/Eyes/01EyeCrawler.png",
			"src/sprites/enemy/Eyes/01Eye Crawler.png",
			"sprites/enemy/Eyes/01Eye Crawler.png"
		}

		loadUnitSprite("눈알벌레 (Eye Crawler)", anims17, 32, 32, anims16)
		loadUnitSprite("눈알벌레", anims17, 32, 32, anims16)
		loadUnitSprite("Eye Crawler", anims17, 32, 32, anims16)

		local anims18 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 2
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 3
			}
		}
		local anims19 = {
			"src/sprites/enemy/Eyes/02EyeBat.png",
			"sprites/enemy/Eyes/02EyeBat.png",
			"src/sprites/enemy/Eyes/02Eye Bat.png",
			"sprites/enemy/Eyes/02Eye Bat.png"
		}

		loadUnitSprite("눈알박쥐 (Eye Bat)", anims19, 32, 32, anims18)
		loadUnitSprite("눈알박쥐", anims19, 32, 32, anims18)
		loadUnitSprite("Eye Bat", anims19, 32, 32, anims18)

		local anims20 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 8,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		}
		local anims21 = {
			"src/sprites/enemy/Eyes/03Observer.png",
			"sprites/enemy/Eyes/03Observer.png",
			"src/sprites/enemy/Eyes/03 Observer.png",
			"sprites/enemy/Eyes/03 Observer.png"
		}

		loadUnitSprite("감시자 (Observer)", anims21, 32, 32, anims20)
		loadUnitSprite("감시자", anims21, 32, 32, anims20)
		loadUnitSprite("Observer", anims21, 32, 32, anims20)

		local anims22 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		}
		local anims23 = {
			"src/sprites/enemy/Eyes/04Gazer.png",
			"sprites/enemy/Eyes/04Gazer.png",
			"src/sprites/enemy/Eyes/04 Gazer.png",
			"sprites/enemy/Eyes/04 Gazer.png"
		}

		loadUnitSprite("응시자 (Gazer)", anims23, 32, 32, anims22)
		loadUnitSprite("응시자", anims23, 32, 32, anims22)
		loadUnitSprite("Gazer", anims23, 32, 32, anims22)

		local anims24 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 2
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 4
			}
		}
		local anims25 = {
			"src/sprites/enemy/Eyes/05StingerBat.png",
			"sprites/enemy/Eyes/05StingerBat.png",
			"src/sprites/enemy/Eyes/05 Stinger Bat.png",
			"sprites/enemy/Eyes/05 Stinger Bat.png"
		}

		loadUnitSprite("독침박쥐 (Stinger Bat)", anims25, 32, 32, anims24)
		loadUnitSprite("독침박쥐", anims25, 32, 32, anims24)
		loadUnitSprite("Stinger Bat", anims25, 32, 32, anims24)

		local anims26 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 3
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 5
			},
			change = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			}
		}
		local anims27 = {
			"src/sprites/enemy/Eyes/06Deceiver.png",
			"sprites/enemy/Eyes/06Deceiver.png",
			"src/sprites/enemy/Eyes/06 Deceiver.png",
			"sprites/enemy/Eyes/06 Deceiver.png"
		}

		loadUnitSprite("기만자 (Deceiver)", anims27, 32, 32, anims26)
		loadUnitSprite("기만자", anims27, 32, 32, anims26)
		loadUnitSprite("Deceiver", anims27, 32, 32, anims26)

		local anims28 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			},
			change = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 7
			}
		}
		local anims29 = {
			"src/sprites/enemy/Eyes/06Deceiver02.png",
			"sprites/enemy/Eyes/06Deceiver02.png",
			"src/sprites/enemy/Eyes/06 Deceiver02.png",
			"sprites/enemy/Eyes/06 Deceiver02.png"
		}

		loadUnitSprite("DeceiverForm2", anims29, 32, 32, anims28)
		loadUnitSprite("기만자 폼2", anims29, 32, 32, anims28)
		loadUnitSprite("기만자 (Deceiver) 폼2", anims29, 32, 32, anims28)
		loadUnitSprite("Deceiver Form2", anims29, 32, 32, anims28)

		local anims30 = {
			idle = {
				speed = 0.15,
				y = 0,
				loop = true,
				frames = 4
			},
			walk = {
				speed = 0.15,
				y = 0,
				loop = true,
				frames = 4
			},
			blink = {
				speed = 0.12,
				y = 32,
				loop = false,
				frames = 3
			},
			hit = {
				speed = 0.12,
				y = 32,
				loop = false,
				frames = 3
			},
			attack = {
				speed = 0.08,
				y = 64,
				loop = false,
				frames = 3
			},
			skill = {
				speed = 0.08,
				y = 96,
				loop = false,
				frames = 9
			},
			death = {
				speed = 0.15,
				y = 128,
				loop = false,
				frames = 4
			}
		}
		local anims31 = {
			"src/sprites/enemy/Eyes/07EyeMatron.png",
			"sprites/enemy/Eyes/07EyeMatron.png",
			"src/sprites/enemy/Eyes/07 EyeMatron.png",
			"sprites/enemy/Eyes/07 EyeMatron.png",
			"src/sprites/enemy/Eyes/07 Eye Matron.png",
			"sprites/enemy/Eyes/07 Eye Matron.png"
		}

		loadUnitSprite("박쥐어미 (Bat Matron)", anims31, 32, 32, anims30)
		loadUnitSprite("박쥐어미", anims31, 32, 32, anims30)
		loadUnitSprite("Bat Matron", anims31, 32, 32, anims30)

		local anims32 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.1,
				frames = 10,
				loop = false,
				row = 6
			}
		}
		local anims33 = {
			"src/sprites/enemy/Eyes/08CaveBrute.png",
			"sprites/enemy/Eyes/08CaveBrute.png",
			"src/sprites/enemy/Eyes/08 CaveBrute.png",
			"sprites/enemy/Eyes/08 CaveBrute.png",
			"src/sprites/enemy/Eyes/08 Cave Brute.png",
			"sprites/enemy/Eyes/08 Cave Brute.png"
		}

		loadUnitSprite("동굴괴수 (Cave Brute)", anims33, 32, 32, anims32)
		loadUnitSprite("동굴괴수", anims33, 32, 32, anims32)
		loadUnitSprite("Cave Brute", anims33, 32, 32, anims32)

		M._eyeWarlockAnimations = {
			idle = {
				speed = 0.15,
				y = 0,
				loop = true,
				frames = 7
			},
			walk = {
				speed = 0.15,
				y = 0,
				loop = true,
				frames = 7
			},
			attack = {
				speed = 0.08,
				y = 32,
				loop = false,
				frames = 5
			},
			attack2 = {
				speed = 0.14,
				y = 64,
				loop = false,
				frames = 7
			},
			death = {
				speed = 0.12,
				y = 96,
				loop = false,
				frames = 6
			}
		}
		M._eyeWarlockPaths = {
			"src/sprites/enemy/Eyes/09EyeWarlock.png",
			"sprites/enemy/Eyes/09EyeWarlock.png",
			"src/sprites/enemy/Eyes/09 EyeWarlock.png",
			"sprites/enemy/Eyes/09 EyeWarlock.png",
			"src/sprites/enemy/Eyes/09 Eye Warlock.png",
			"sprites/enemy/Eyes/09 Eye Warlock.png"
		}

		loadUnitSprite("눈알 마도사 (Eye Warlock)", M._eyeWarlockPaths, 32, 32, M._eyeWarlockAnimations)
		loadUnitSprite("눈알 마도사", M._eyeWarlockPaths, 32, 32, M._eyeWarlockAnimations)
		loadUnitSprite("Eye Warlock", M._eyeWarlockPaths, 32, 32, M._eyeWarlockAnimations)

		M._eyeWarlockPaths = nil
		M._eyeWarlockAnimations = nil
		M._caveDevourerAnimations = {
			idle = {
				speed = 0.15,
				y = 0,
				loop = true,
				frames = 4
			},
			walk = {
				speed = 0.1,
				y = 32,
				loop = true,
				frames = 5
			},
			attack = {
				speed = 0.08,
				y = 64,
				loop = false,
				frames = 4
			},
			attack2 = {
				speed = 0.15,
				y = 96,
				loop = false,
				frames = 6
			},
			death = {
				speed = 0.1,
				y = 128,
				loop = false,
				frames = 10
			}
		}
		M._caveDevourerPaths = {
			"src/sprites/enemy/Eyes/10CaveDevourer.png",
			"sprites/enemy/Eyes/10CaveDevourer.png",
			"src/sprites/enemy/Eyes/10 CaveDevourer.png",
			"sprites/enemy/Eyes/10 CaveDevourer.png",
			"src/sprites/enemy/Eyes/10 Cave Devourer.png",
			"sprites/enemy/Eyes/10 Cave Devourer.png"
		}

		loadUnitSprite("동굴 포식자 (Cave Devourer)", M._caveDevourerPaths, 32, 32, M._caveDevourerAnimations)
		loadUnitSprite("동굴 포식자", M._caveDevourerPaths, 32, 32, M._caveDevourerAnimations)
		loadUnitSprite("Cave Devourer", M._caveDevourerPaths, 32, 32, M._caveDevourerAnimations)

		M._caveDevourerPaths = nil
		M._caveDevourerAnimations = nil
		local anims34 = {
			idle = {
				speed = 0.12,
				frames = 6,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.15,
				frames = 6,
				loop = true,
				row = 1
			},
			bite = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.1,
				frames = 6,
				loop = false,
				row = 6
			},
			face = {
				speed = 0.15,
				frames = 1,
				loop = true,
				row = 7
			}
		}
		local anims35 = {
			"src/sprites/enemy/Eyes/boss/01Beholder.png",
			"sprites/enemy/Eyes/boss/01Beholder.png"
		}

		loadUnitSprite("백안왕 (Beholder)", anims35, 48, 48, anims34)
		loadUnitSprite("백안왕", anims35, 48, 48, anims34)
		loadUnitSprite("Beholder", anims35, 48, 48, anims34)
		require("src.data.asset2").registerUnitSprites(loadUnitSprite)
		loadUnitSprite("MiniGoblin", {
			"sprites/enemy/Orcs/MiniGoblin.png",
			"src/sprites/enemy/Orcs/MiniGoblin.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("MiniGoblinThief", {
			"sprites/enemy/Orcs/MiniGoblinThief.png",
			"src/sprites/enemy/Orcs/MiniGoblinThief.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 4,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.1,
				frames = 4,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("MiniOrc", {
			"sprites/enemy/Orcs/MiniOrc.png",
			"src/sprites/enemy/Orcs/MiniOrc.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 6
			}
		})

		local anims36 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			shield = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("Charge Orc", {
			"src/sprites/enemy/Orcs/MiniOrcWarrior.png",
			"sprites/enemy/Orcs/MiniOrcWarrior.png"
		}, 32, 32, anims36)
		loadUnitSprite("돌격 오크", {
			"src/sprites/enemy/Orcs/MiniOrcWarrior.png",
			"sprites/enemy/Orcs/MiniOrcWarrior.png"
		}, 32, 32, anims36)

		local anims37 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.1,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("Orc Axe Raider", {
			"sprites/enemy/Orcs/MiniOrcAxeThrower.png",
			"src/sprites/enemy/Orcs/MiniOrcAxeThrower.png"
		}, 32, 32, anims37)
		loadUnitSprite("오크 습격자", {
			"sprites/enemy/Orcs/MiniOrcAxeThrower.png",
			"src/sprites/enemy/Orcs/MiniOrcAxeThrower.png"
		}, 32, 32, anims37)

		local anims38 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("Orc Veteran", {
			"sprites/enemy/Orcs/MiniOrcVeteran.png",
			"src/sprites/enemy/Orcs/MiniOrcVeteran.png"
		}, 32, 32, anims38)
		loadUnitSprite("정예 오크", {
			"sprites/enemy/Orcs/MiniOrcVeteran.png",
			"src/sprites/enemy/Orcs/MiniOrcVeteran.png"
		}, 32, 32, anims38)
		loadUnitSprite("(정예 오크) Orc Veteran", {
			"sprites/enemy/Orcs/MiniOrcVeteran.png",
			"src/sprites/enemy/Orcs/MiniOrcVeteran.png"
		}, 32, 32, anims38)

		local anims39 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("Grimwolf Orc", {
			"src/sprites/enemy/Orcs/boss/MiniOrcShaman.png",
			"sprites/enemy/Orcs/boss/MiniOrcShaman.png"
		}, 32, 32, anims39)
		loadUnitSprite("그림울프 오크", {
			"src/sprites/enemy/Orcs/boss/MiniOrcShaman.png",
			"sprites/enemy/Orcs/boss/MiniOrcShaman.png"
		}, 32, 32, anims39)

		local anims40 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("Wolf", {
			"src/sprites/enemy/Orcs/boss/Wolf.png",
			"sprites/enemy/Orcs/boss/Wolf.png"
		}, 32, 32, anims40)
		loadUnitSprite("늑대", {
			"src/sprites/enemy/Orcs/boss/Wolf.png",
			"sprites/enemy/Orcs/boss/Wolf.png"
		}, 32, 32, anims40)

		local anims41 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("Warg Orc", {
			"src/sprites/enemy/Orcs/MiniWargRider.png",
			"sprites/enemy/Orcs/MiniWargRider.png",
			"src/sprites/enemy/Orcs/MiniWargRider.PNG",
			"sprites/enemy/Orcs/MiniWargRider.PNG"
		}, 32, 32, anims41)
		loadUnitSprite("워그 오크", {
			"src/sprites/enemy/Orcs/MiniWargRider.png",
			"sprites/enemy/Orcs/MiniWargRider.png",
			"src/sprites/enemy/Orcs/MiniWargRider.PNG",
			"sprites/enemy/Orcs/MiniWargRider.PNG"
		}, 32, 32, anims41)

		local anims42 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 6
			},
			attack4 = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 7
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 8
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 9
			}
		}

		loadUnitSprite("Orc Berserker", {
			"src/sprites/enemy/Orcs/MiniOrcBerserker.png",
			"sprites/enemy/Orcs/MiniOrcBerserker.png"
		}, 32, 32, anims42)
		loadUnitSprite("오크 광전사", {
			"src/sprites/enemy/Orcs/MiniOrcBerserker.png",
			"sprites/enemy/Orcs/MiniOrcBerserker.png"
		}, 32, 32, anims42)

		local anims43 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			shout = {
				speed = 0.1,
				frames = 4,
				loop = false,
				row = 2
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 6
			},
			attack3 = {
				speed = 0.07,
				frames = 9,
				loop = false,
				row = 7
			},
			attack4 = {
				speed = 0.06,
				frames = 12,
				loop = false,
				row = 8
			},
			bite = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 9
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 10
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 11
			}
		}

		loadUnitSprite("Howl Orc", {
			"src/sprites/enemy/Orcs/boss/MiniOrcWerewolf.png",
			"sprites/enemy/Orcs/boss/MiniOrcWerewolf.png",
			"src/sprites/enemy/Orcs/boss/MiniOrcWerewolf.PNG",
			"sprites/enemy/Orcs/boss/MiniOrcWerewolf.PNG"
		}, 40, 40, anims43)
		loadUnitSprite("하울 오크", {
			"src/sprites/enemy/Orcs/boss/MiniOrcWerewolf.png",
			"sprites/enemy/Orcs/boss/MiniOrcWerewolf.png",
			"src/sprites/enemy/Orcs/boss/MiniOrcWerewolf.PNG",
			"sprites/enemy/Orcs/boss/MiniOrcWerewolf.PNG"
		}, 40, 40, anims43)

		local anims44 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack4 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 6
			},
			shout = {
				speed = 0.1,
				frames = 3,
				loop = false,
				row = 7
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 8
			},
			attack5 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 9
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 10
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 11
			}
		}

		loadUnitSprite("Orc Arch Shaman", {
			"src/sprites/enemy/Orcs/boss/MiniOrcPriest.png",
			"sprites/enemy/Orcs/boss/MiniOrcPriest.png"
		}, 32, 32, anims44)
		loadUnitSprite("오크 대주술사", {
			"src/sprites/enemy/Orcs/boss/MiniOrcPriest.png",
			"sprites/enemy/Orcs/boss/MiniOrcPriest.png"
		}, 32, 32, anims44)
		loadUnitSprite("오크 대주술사 (Orc Arch Shaman)", {
			"src/sprites/enemy/Orcs/boss/MiniOrcPriest.png",
			"sprites/enemy/Orcs/boss/MiniOrcPriest.png"
		}, 32, 32, anims44)

		local anims45 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("Orc_War_Chief", {
			"src/sprites/enemy/Orcs/MiniOrcWarChief.png",
			"sprites/enemy/Orcs/MiniOrcWarChief.png",
			"src/sprites/enemy/Orcs/MiniOrcWarChief.PNG",
			"sprites/enemy/Orcs/MiniOrcWarChief.PNG"
		}, 32, 32, anims45)
		loadUnitSprite("오크 족장", {
			"src/sprites/enemy/Orcs/MiniOrcWarChief.png",
			"sprites/enemy/Orcs/MiniOrcWarChief.png",
			"src/sprites/enemy/Orcs/MiniOrcWarChief.PNG",
			"sprites/enemy/Orcs/MiniOrcWarChief.PNG"
		}, 32, 32, anims45)
		loadUnitSprite("Orc War Chief", {
			"src/sprites/enemy/Orcs/MiniOrcWarChief.png",
			"sprites/enemy/Orcs/MiniOrcWarChief.png",
			"src/sprites/enemy/Orcs/MiniOrcWarChief.PNG",
			"sprites/enemy/Orcs/MiniOrcWarChief.PNG"
		}, 32, 32, anims45)

		local anims46 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("Goblin Rider", {
			"src/sprites/enemy/Orcs/MiniWolfRider.png",
			"sprites/enemy/Orcs/MiniWolfRider.png",
			"src/sprites/enemy/Orcs/MiniWolfRider.PNG",
			"sprites/enemy/Orcs/MiniWolfRider.PNG"
		}, 32, 32, anims46)
		loadUnitSprite("고블린 라이더", {
			"src/sprites/enemy/Orcs/MiniWolfRider.png",
			"sprites/enemy/Orcs/MiniWolfRider.png",
			"src/sprites/enemy/Orcs/MiniWolfRider.PNG",
			"sprites/enemy/Orcs/MiniWolfRider.PNG"
		}, 32, 32, anims46)
		loadUnitSprite("MiniWolfRider", {
			"src/sprites/enemy/Orcs/MiniWolfRider.png",
			"sprites/enemy/Orcs/MiniWolfRider.png",
			"src/sprites/enemy/Orcs/MiniWolfRider.PNG",
			"sprites/enemy/Orcs/MiniWolfRider.PNG"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})

		local anims47 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("협곡 랩터 (Canyon Raptor)", {
			"src/sprites/enemy/Lizard/01CanyonRaptor.png",
			"sprites/enemy/Lizard/01CanyonRaptor.png"
		}, 40, 40, anims47)
		loadUnitSprite("Canyon Raptor", {
			"src/sprites/enemy/Lizard/01CanyonRaptor.png",
			"sprites/enemy/Lizard/01CanyonRaptor.png"
		}, 40, 40, anims47)

		local anims48 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("도끼 리자드 (Axe Lizard)", {
			"src/sprites/enemy/Lizard/02AxeLizard.png",
			"sprites/enemy/Lizard/02AxeLizard.png"
		}, 32, 32, anims48)
		loadUnitSprite("Axe Lizard", {
			"src/sprites/enemy/Lizard/02AxeLizard.png",
			"sprites/enemy/Lizard/02AxeLizard.png"
		}, 32, 32, anims48)

		local anims49 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("리자드 사냥꾼 (Lizard Hunter)", {
			"src/sprites/enemy/Lizard/03LizardHunter.png",
			"sprites/enemy/Lizard/03LizardHunter.png"
		}, 32, 32, anims49)
		loadUnitSprite("Lizard Hunter", {
			"src/sprites/enemy/Lizard/03LizardHunter.png",
			"sprites/enemy/Lizard/03LizardHunter.png"
		}, 32, 32, anims49)

		M.firebreatherAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("불숨 리자드 (Firebreather)", {
			"src/sprites/enemy/Lizard/04Firebreather.png",
			"sprites/enemy/Lizard/04Firebreather.png"
		}, 32, 32, M.firebreatherAnimations)
		loadUnitSprite("Firebreather", {
			"src/sprites/enemy/Lizard/04Firebreather.png",
			"sprites/enemy/Lizard/04Firebreather.png"
		}, 32, 32, M.firebreatherAnimations)

		M.lizardGuardAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("리자드 수호병 (Lizard Guard)", {
			"src/sprites/enemy/Lizard/05LizardGuard.png",
			"sprites/enemy/Lizard/05LizardGuard.png"
		}, 32, 32, M.lizardGuardAnimations)
		loadUnitSprite("Lizard Guard", {
			"src/sprites/enemy/Lizard/05LizardGuard.png",
			"sprites/enemy/Lizard/05LizardGuard.png"
		}, 32, 32, M.lizardGuardAnimations)

		M.lizardBruteAnimations = {
			idle = {
				speed = 0.15,
				frames = 5,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 6
			}
		}

		loadUnitSprite("거대 리자드 (Lizard Brute)", {
			"src/sprites/enemy/Lizard/06LizardBrute.png",
			"sprites/enemy/Lizard/06LizardBrute.png"
		}, 64, 32, M.lizardBruteAnimations)
		loadUnitSprite("Lizard Brute", {
			"src/sprites/enemy/Lizard/06LizardBrute.png",
			"sprites/enemy/Lizard/06LizardBrute.png"
		}, 64, 32, M.lizardBruteAnimations)

		M.lizardShamanAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.1,
				frames = 8,
				loop = false,
				row = 4
			},
			attack3 = {
				speed = 0.08,
				frames = 10,
				loop = false,
				row = 5
			},
			attack2 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("리자드 주술사 (Lizard Shaman)", {
			"src/sprites/enemy/Lizard/07LizardShaman.png",
			"sprites/enemy/Lizard/07LizardShaman.png"
		}, 32, 32, M.lizardShamanAnimations)
		loadUnitSprite("Lizard Shaman", {
			"src/sprites/enemy/Lizard/07LizardShaman.png",
			"sprites/enemy/Lizard/07LizardShaman.png"
		}, 32, 32, M.lizardShamanAnimations)

		M.greatswordRiderAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.17,
				frames = 5,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			},
			death2 = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("대검 기수 (Greatsword Rider)", {
			"src/sprites/enemy/Lizard/08GreatswordRider.png",
			"sprites/enemy/Lizard/08GreatswordRider.png"
		}, 40, 40, M.greatswordRiderAnimations)
		loadUnitSprite("Greatsword Rider", {
			"src/sprites/enemy/Lizard/08GreatswordRider.png",
			"sprites/enemy/Lizard/08GreatswordRider.png"
		}, 40, 40, M.greatswordRiderAnimations)

		M.crimsonRaptorAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("붉은 랩터 (Crimson Raptor)", {
			"src/sprites/enemy/Lizard/09CrimsonRaptor.png",
			"sprites/enemy/Lizard/09CrimsonRaptor.png"
		}, 40, 40, M.crimsonRaptorAnimations)
		loadUnitSprite("Crimson Raptor", {
			"src/sprites/enemy/Lizard/09CrimsonRaptor.png",
			"sprites/enemy/Lizard/09CrimsonRaptor.png"
		}, 40, 40, M.crimsonRaptorAnimations)

		M.lizardWarlordAnimations = {
			idle = {
				speed = 0.15,
				frames = 5,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("리자드 군벌 (Lizard Warlord)", {
			"src/sprites/enemy/Lizard/10LizardWarlord.png",
			"sprites/enemy/Lizard/10LizardWarlord.png"
		}, 64, 32, M.lizardWarlordAnimations)
		loadUnitSprite("Lizard Warlord", {
			"src/sprites/enemy/Lizard/10LizardWarlord.png",
			"sprites/enemy/Lizard/10LizardWarlord.png"
		}, 64, 32, M.lizardWarlordAnimations)

		M.dragonkinShamanAnimations = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 6,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.07,
				frames = 20,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 12,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 8
			}
		}

		loadUnitSprite("용혈 주술사 (Dragonkin Shaman)", {
			"src/sprites/enemy/Lizard/boss/01DragonkinShaman.png",
			"sprites/enemy/Lizard/boss/01DragonkinShaman.png"
		}, 32, 32, M.dragonkinShamanAnimations)
		loadUnitSprite("Dragonkin Shaman", {
			"src/sprites/enemy/Lizard/boss/01DragonkinShaman.png",
			"sprites/enemy/Lizard/boss/01DragonkinShaman.png"
		}, 32, 32, M.dragonkinShamanAnimations)
		loadUnitSprite("마른 하이에나 (Dust Hyena)", {
			"src/sprites/enemy/Gnolls/01DustHyena.png",
			"sprites/enemy/Gnolls/01DustHyena.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 4,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("궁수 놀 (Gnoll Archer)", {
			"src/sprites/enemy/Gnolls/02GnollArcher.png",
			"sprites/enemy/Gnolls/02GnollArcher.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("방패 놀 (Shield Gnoll)", {
			"src/sprites/enemy/Gnolls/03ShieldGnoll.png",
			"sprites/enemy/Gnolls/03ShieldGnoll.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			shield = {
				speed = 0.1,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("황무지 전사 (Wasteland Warrior)", {
			"src/sprites/enemy/Gnolls/04WastelandWarrior.png",
			"sprites/enemy/Gnolls/04WastelandWarrior.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("피냄새 암살자 (Blood Assassin)", {
			"src/sprites/enemy/Gnolls/05BloodscentAssassin.png",
			"sprites/enemy/Gnolls/05BloodscentAssassin.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("광폭 놀 (Gnoll Berserker)", {
			"src/sprites/enemy/Gnolls/06GnollBerserker.png",
			"sprites/enemy/Gnolls/06GnollBerserker.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 8,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("광소술사 (Cackle Shaman)", {
			"src/sprites/enemy/Gnolls/07CackleShaman.png",
			"sprites/enemy/Gnolls/07CackleShaman.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 13,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("황무지 전장 (Pack Chief)", {
			"src/sprites/enemy/Gnolls/08PackChief.png",
			"sprites/enemy/Gnolls/08PackChief.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.08,
				frames = 11,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 8
			}
		})
		loadUnitSprite("황야검치 (Dunefang)", {
			"src/sprites/enemy/Gnolls/boss/01Dunefang.png",
			"sprites/enemy/Gnolls/boss/01Dunefang.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.14,
				frames = 8,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 5
			},
			death2 = {
				speed = 0.15,
				frames = 8,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("혈꼬리 (Bloodtail)", {
			"src/sprites/enemy/Gnolls/boss/02Bloodtail.png",
			"sprites/enemy/Gnolls/boss/02Bloodtail.png"
		}, 40, 40, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.13,
				frames = 6,
				loop = false,
				row = 4
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 5
			}
		})
		loadUnitSprite("황야의 피리꾼 (Wasteland Piper)", {
			"src/sprites/enemy/Gnolls/boss/03WastelandPiper.png",
			"sprites/enemy/Gnolls/boss/03WastelandPiper.png"
		}, 64, 48, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})

		if M.units["황야의 피리꾼 (Wasteland Piper)"] then
			local unit1 = M.units["황야의 피리꾼 (Wasteland Piper)"]
			unit1.shadowWidthPx = 43
			unit1.shadowHeightPx = 7
			unit1.shadowOffsetXPx = 1.5
		end
	M.backgrounds = M.backgrounds or {}

	local function loadBackground(name, dir)
		local layers = {}
		local missing = {}

		for i = 0, 5 do
			local path = string.format("%s/%d.png", dir, i)
			local candidates = {
				path,
				path:gsub("^src/", ""),
				"src/" .. path
			}
			local img, used = loadFirstImage(candidates)

			if img then
				if name == "battlefield4" and i == 4 and love.image and love.image.newImageData then
					local ok, data = pcall(love.image.newImageData, used)

					if ok and data then
						data:mapPixel(function (x, y, r, g, b, a)
							local ri = math.floor(r * 255 + 0.5)
							local gi = math.floor(g * 255 + 0.5)
							local bi = math.floor(b * 255 + 0.5)

							if y >= 90 and (ri == 49 and gi == 56 and bi == 41 or ri == 77 and gi == 82 and bi == 61) then
								return 0.43137254901960786, 0.45098039215686275, 0.3058823529411765, a
							end

							return r, g, b, a
						end)

						local ok2, replaced = pcall(love.graphics.newImage, data)

						if ok2 and replaced then
							img = replaced
						end
					end
				end

				img:setFilter("nearest", "nearest")

				layers[i] = {
					image = img,
					used = used
				}
			else
				table.insert(missing, candidates[1])
			end
		end

		local halfPath = string.format("%s/2.5.png", dir)
		local halfImg, halfUsed = loadFirstImage({
			halfPath,
			halfPath:gsub("^src/", ""),
			"src/" .. halfPath
		})

		if halfImg then
			halfImg:setFilter("nearest", "nearest")

			layers[2.5] = {
				image = halfImg,
				used = halfUsed
			}
		end

		local result = {
			layers = layers
		}

		local weedPath = string.format("%s/tumbleweed.png", dir)
		local weedImg, weedUsed = loadFirstImage({
			weedPath,
			weedPath:gsub("^src/", ""),
			"src/" .. weedPath
		})

		if weedImg then
			weedImg:setFilter("nearest", "nearest")

			result.tumbleweed = {
				image = weedImg,
				used = weedUsed
			}
		end

		local splitFrames = {}

		for i = 0, 3 do
			local splitPath = string.format("%s/split%d.png", dir, i)
			local splitImg, splitUsed = loadFirstImage({
				splitPath,
				splitPath:gsub("^src/", ""),
				"src/" .. splitPath
			})

			if splitImg then
				splitImg:setFilter("nearest", "nearest")

				splitFrames[i] = {
					image = splitImg,
					data = loadImageDataCached(splitUsed),
					used = splitUsed
				}
			end
		end

		if next(splitFrames) ~= nil then
			result.splitFrames = splitFrames
		end

		M.backgrounds[name] = result
	end

	loadBackground("battlefield1", "src/sprites/background/battlefield1")
	loadBackground("battlefield2", "src/sprites/background/battlefield2")
	loadBackground("battlefield3", "src/sprites/background/battlefield3")
	loadBackground("battlefield4", "src/sprites/background/battlefield4")
	loadBackground("battlefield5", "src/sprites/background/battlefield5")
	loadBackground("battlefield6", "src/sprites/background/battlefield6")

		M.backgrounds.earthquake = {}

		for s6 = 1, 7 do
			s7 = string.format("src/sprites/background/battlefield1/earthquake%d.png", s6)
			s8, s9 = loadFirstImage({
				s7,
				s7:gsub("^src/", "")
			})

			if s8 then
				s8.setFilter(s8, "nearest", "nearest")

				M.backgrounds.earthquake[s6] = s8
			end
		end

		for s6, s7 in ipairs({
			"battlefield1",
			"battlefield2",
			"battlefield3",
			"battlefield4"
		}) do
			if M.backgrounds[s7] and M.backgrounds[s7].layers and M.backgrounds[s7].layers[2.5] then
				M.backgrounds[s7].moon = M.backgrounds[s7].layers[2.5]
			end
		end

		M.ui = M.ui or {}
		s4, s5 = loadFirstImage({
			"src/sprites/icons/imprinticons/shortsicons/close.png",
			"sprites/icons/imprinticons/shortsicons/close.png"
		})

		if s4 then
			M.ui.timelessDeathIcon = s4

			print(string.format("[assets] Loaded UI image timelessDeathIcon from %s", s5))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/imprinticons/shortsicons/heart.png",
			"sprites/icons/imprinticons/shortsicons/heart.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.succubusCharmIcon = s4

			print(string.format("[assets] Loaded UI image succubusCharmIcon from %s", s5))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/relics icon/item icons/00 upgrade.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemUpgradeIcon = s4

			print(string.format("[assets] Loaded UI image itemUpgradeIcon from %s", s5))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/battlefieldtitle.png",
			"sprites/background/mainbackground/battlefieldtitle.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battlefieldTitle = s4

			print(string.format("[assets] Loaded UI image battlefieldTitle from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] battlefieldTitle image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/scroll.png",
			"sprites/background/mainbackground/scroll.png"
		})

		if s4 then
			s4:setFilter("nearest", "nearest")

			s6 = 23
			s7 = 28
			s8 = s4:getWidth()
			s9 = s4:getHeight()
			s10 = math.max(1, math.floor(s8 / 23))
			s11 = {}

			for s15 = 0, s10 - 1 do
				s11[s15 + 1] = love.graphics.newQuad(s15 * s6, 0, s6, s7, s8, s9)
			end

			s12, s13 = pcall(love.image.newImageData, s5)

			if not s12 then
				s13 = nil
			end

			M.ui.scrollIntroAnim = {
				image = s4,
				imageData = s13,
				frameW = s6,
				frameH = s7,
				frameCount = s10,
				quads = s11
			}

			print(string.format("[assets] Loaded scroll intro anim from %s (%d frames, %dx%d each)", s5, s10, s6, s7))
		else
			print("[assets] scroll intro anim image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/corescrollshadow.png",
			"sprites/background/mainbackground/corescrollshadow.png"
		})

		if not s4 then
			print("[assets] coreScrollShadow image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.coreScrollShadow = s4

			print(string.format("[assets] Loaded UI image coreScrollShadow from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/corescroll.png",
			"sprites/background/mainbackground/corescroll.png"
		})

		if not s4 then
			print("[assets] coreScroll image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.coreScroll = s4
			s6, s7 = pcall(love.image.newImageData, s5)

			if s6 and s7 then
				M.ui.coreScrollData = s7
			end

			print(string.format("[assets] Loaded UI image coreScroll from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/corescrollmessage.png",
			"sprites/background/mainbackground/corescrollmessage.png"
		})

		if not s4 then
			print("[assets] coreScrollMessage image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.coreScrollMessage = s4

			print(string.format("[assets] Loaded UI image coreScrollMessage from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/informationrope.png",
			"sprites/background/mainbackground/informationrope.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.informationRope = s4

			print(string.format("[assets] Loaded UI image informationRope from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] informationRope image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/informationhitorder.png",
			"sprites/background/mainbackground/informationhitorder.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.informationHitOrder = s4

			print(string.format("[assets] Loaded UI image informationHitOrder from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] informationHitOrder image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/menu/originite.png",
			"sprites/icons/menu/originite.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.originiteIcon = s4

			print(string.format("[assets] Loaded UI image originiteIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] originiteIcon image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/fastforward.png",
			"sprites/background/button/fastforward.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.fastForwardButton = s4
			s6, s7 = pcall(love.image.newImageData, s5)

			if s6 and s7 then
				M.ui.fastForwardButtonData = s7
			end

			print(string.format("[assets] Loaded UI image fastForwardButton from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] fastForwardButton image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/fastforward2.png",
			"sprites/background/button/fastforward2.png"
		})

		if not s4 then
			print("[assets] fastForwardButtonActive image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.fastForwardButtonActive = s4

			print(string.format("[assets] Loaded UI image fastForwardButtonActive from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/fastforwardpressed.png",
			"sprites/background/button/fastforwardpressed.png"
		})

		if not s4 then
			print("[assets] fastForwardButtonPressed image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.fastForwardButtonPressed = s4

			print(string.format("[assets] Loaded UI image fastForwardButtonPressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/fastforward2pressed.png",
			"sprites/background/button/fastforward2pressed.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.fastForwardButtonActivePressed = s4

			print(string.format("[assets] Loaded UI image fastForwardButtonActivePressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] fastForwardButtonActivePressed image not found (optional)")
		end

		for s6, s7 in pairs({
			fastForwardButtonTriple = "fastforward3",
			fastForwardButtonTriplePressed = "fastforward3pressed"
		}) do
			s8 = loadFirstImage({
				"src/sprites/background/button/" .. s7 .. ".png",
				"sprites/background/button/" .. s7 .. ".png"
			})

			if s8 then
				s8.setFilter(s8, "nearest", "nearest")

				M.ui[s6] = s8
			else
				print("[assets] " .. s6 .. " image not found (optional)")
			end
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/information.png",
			"sprites/background/mainbackground/information.png"
		})

		if not s4 then
			print("[assets] information image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.information = s4

			print(string.format("[assets] Loaded UI image information from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/iteminformation.png",
			"sprites/background/mainbackground/iteminformation.png"
		})

		if not s7 then
			print("[assets] itemInformation image not found (optional)")
		else
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.itemInformation = s7

			print(string.format("[assets] Loaded UI image itemInformation from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/shoprope.png",
			"sprites/background/mainbackground/shoprope.png"
		})

		if not s7 then
			print("[assets] shopRope image not found (optional)")
		else
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.shopRope = s7

			print(string.format("[assets] Loaded UI image shopRope from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/shoptitle.png",
			"sprites/background/mainbackground/shoptitle.png"
		})

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.shopTitle = s7

			print(string.format("[assets] Loaded UI image shopTitle from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] shopTitle image not found (optional)")
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/classtitle.png",
			"sprites/background/mainbackground/classtitle.png"
		})

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.classTitle = s7
			s9, s10 = pcall(love.image.newImageData, s8)

			if s9 and s10 then
				s11, s12 = s10:getDimensions()
				s13 = s11
				s14 = s12
				s15 = -1
				s16 = -1

				for s20 = 0, s12 - 1 do
					for s24 = 0, s11 - 1 do
						s25, s26, s27, s28 = s10.getPixel(s10, s24, s20)

						if s28 and s28 > 0.05 then
							if s24 < s13 then
								s13 = s24
							end

							if s20 < s14 then
								s14 = s20
							end

							if s15 < s24 then
								s15 = s24
							end

							if s16 < s20 then
								s16 = s20
							end
						end
					end
				end

				if s13 <= s15 and s14 <= s16 then
					M.ui.classTitleBounds = {
						x = s13,
						y = s14,
						w = s15 - s13 + 1,
						h = s16 - s14 + 1,
						iw = s11,
						ih = s12,
						used = s8
					}
					s17, s18 = pcall(love.graphics.newQuad, s13, s14, s15 - s13 + 1, s16 - s14 + 1, s11, s12)

					if s17 and s18 then
						M.ui.classTitleQuad = s18
					end
				end

				if s10.release then
					pcall(s10.release, s10)
				end
			end

			print(string.format("[assets] Loaded UI image classTitle from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] classTitle image not found (optional)")
		end
	s7, s8 = loadFirstImage({
		"src/sprites/background/mainbackground/skillframe.png",
		"sprites/background/mainbackground/skillframe.png"
	})

	if s7 then
		s7.setFilter(s7, "nearest", "nearest")

		M.ui.classCardSkillFrame = s7
		s9, s10 = pcall(love.image.newImageData, s8)

		if s9 and s10 then
			local function colorClose(r, g, b, targetR, targetG, targetB)
				return math.abs(r - targetR / 255) <= 0.00196078431372549 and math.abs(g - targetG / 255) <= 0.00196078431372549 and math.abs(b - targetB / 255) <= 0.00196078431372549
			end

			s10.mapPixel(s10, function (x, y, r, g, b, a)
				if colorClose(r, g, b, 54, 23, 12) then
					return 0.12156862745098039, 0.1411764705882353, 0.0392156862745098, a
				end

				if colorClose(r, g, b, 80, 80, 80) then
					return 0.36470588235294116, 0.5568627450980392, 0.1803921568627451, a
				end

				return r, g, b, a
			end)

			s12, s13 = pcall(love.graphics.newImage, s10)

			if s12 and s13 then
				s13.setFilter(s13, "nearest", "nearest")

				M.ui.classCardSkillFrameAdvanced = s13
			end

			s14, s15 = pcall(love.image.newImageData, s8)

			if s14 and s15 then
				s15.mapPixel(s15, function (x, y, r, g, b, a)
					if colorClose(r, g, b, 54, 23, 12) then
						return 0.027450980392156862, 0.0392156862745098, 0.21176470588235294, a
					end

					if colorClose(r, g, b, 80, 80, 80) then
						return 0.2, 0.2823529411764706, 0.7215686274509804, a
					end

					return r, g, b, a
				end)

				s16, s17 = pcall(love.graphics.newImage, s15)

				if s16 and s17 then
					s17.setFilter(s17, "nearest", "nearest")

					M.ui.classCardSkillFrameRare = s17
				end

				if s15.release then
					s15.release(s15)
				end
			end

			s14, s15 = pcall(love.image.newImageData, s8)

			if s14 and s15 then
				s15.mapPixel(s15, function (x, y, r, g, b, a)
					if colorClose(r, g, b, 54, 23, 12) then
						return 0.20784313725490197, 0.07058823529411765, 0.09411764705882353, a
					end

					if colorClose(r, g, b, 80, 80, 80) then
						return 0.8, 0.19215686274509805, 0.3686274509803922, a
					end

					return r, g, b, a
				end)

				s16, s17 = pcall(love.graphics.newImage, s15)

				if s16 and s17 then
					s17.setFilter(s17, "nearest", "nearest")

					M.ui.classCardSkillFrameSpecial = s17
				end
			end

			s16, s17 = pcall(love.image.newImageData, s8)

			if s16 and s17 then
				require("src.ui.effects").skill_frame_palette.legendary(s17)

				s18, s20 = pcall(love.graphics.newImage, s17)

				if s18 and s20 then
					s20.setFilter(s20, "nearest", "nearest")

					M.ui.classCardSkillFrameLegendary = s20
				end

				if s17.release then
					s17.release(s17)
				end
			end

			s18, s20 = pcall(love.image.newImageData, s8)

			if s18 and s20 then
				require("src.ui.effects").skill_frame_palette.prism(s20)

				local okPrism, prismImg = pcall(love.graphics.newImage, s20)

				if okPrism and prismImg then
					prismImg.setFilter(prismImg, "nearest", "nearest")

					M.ui.classCardSkillFramePrism = prismImg
				end

				if s20.release then
					s20.release(s20)
				end
			end
		end

		print(string.format("[assets] Loaded UI image classCardSkillFrame from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
	else
		print("[assets] classCardSkillFrame image not found (optional)")
	end


		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/skillframeshadow.png",
			"sprites/background/mainbackground/skillframeshadow.png"
		})

		if not s7 then
			print("[assets] classCardSkillFrameShadow image not found (optional)")
		else
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.classCardSkillFrameShadow = s7

			print(string.format("[assets] Loaded UI image classCardSkillFrameShadow from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/expbar.png",
			"sprites/background/mainbackground/expbar.png"
		})

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.expBar = s7

			print(string.format("[assets] Loaded UI image expBar from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] expBar image not found (optional)")
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/victory.png",
			"sprites/background/mainbackground/victory.png"
		})

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.victory = s7

			print(string.format("[assets] Loaded UI image victory from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] victory image not found")
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/mainbackground/defeat.png",
			"sprites/background/mainbackground/defeat.png"
		})

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.defeat = s7

			print(string.format("[assets] Loaded UI image defeat from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] defeat image not found")
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/menu/messagewindow.png",
			"sprites/background/menu/messagewindow.png"
		})

		if not s7 then
			print("[assets] messageWindow image not found (optional)")
		else
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.messageWindow = s7
			s9, s10 = pcall(love.image.newImageData, s8)

			if s9 and s10 then
				M.ui.messageWindowData = s10
			end

			print(string.format("[assets] Loaded UI image messageWindow from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		end

		s7, s8 = loadFirstImage({
			"src/sprites/background/menu/optionwindowrope.png",
			"sprites/background/menu/optionwindowrope.png"
		})

		if not s7 then
			print("[assets] optionWindowRope image not found (optional)")
		else
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.optionWindowRope = s7

			print(string.format("[assets] Loaded UI image optionWindowRope from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		end

		s10, s11 = loadFirstImage({
			"src/sprites/background/menu/optionwindow.png",
			"sprites/background/menu/optionwindow.png"
		})

		if not s10 then
			print("[assets] optionWindow image not found (optional)")
		else
			s10.setFilter(s10, "nearest", "nearest")

			M.ui.optionWindow = s10

			print(string.format("[assets] Loaded UI image optionWindow from %s (%dx%d)", s11, s10.getWidth(s10), s10.getHeight(s10)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/pausebackground.png",
			"sprites/background/menu/pausebackground.png"
		})

		if not s13 then
			print("[assets] pauseBackground image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.pauseBackground = s13

			print(string.format("[assets] Loaded UI image pauseBackground from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/pausebackground.png",
			"sprites/background/menu/pausebackground.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.pauseBackground = s13

			print(string.format("[assets] Loaded UI image pauseBackground from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] pauseBackground image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/playtimebackground.png",
			"sprites/background/menu/playtimebackground.png"
		})

		if not s13 then
			print("[assets] playtimeBackground image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.playtimeBackground = s13

			print(string.format("[assets] Loaded UI image playtimeBackground from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/optionpaperbackground.png",
			"sprites/background/menu/optionpaperbackground.png"
		})

		if not s13 then
			print("[assets] optionPaperBackground image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.optionPaperBackground = s13

			print(string.format("[assets] Loaded UI image optionPaperBackground from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/credits.png",
			"sprites/background/menu/credits.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.creditsBackground = s13

			print(string.format("[assets] Loaded UI image creditsBackground from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] creditsBackground image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/gamendscreen.png",
			"sprites/background/menu/gamendscreen.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.gameOverScreen = s13

			print(string.format("[assets] Loaded UI image gameOverScreen from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] gameOverScreen image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/gamendscreendefeat.png",
			"sprites/background/menu/gamendscreendefeat.png"
		})

		if not s13 then
			print("[assets] gameOverDefeatScreen image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.gameOverDefeatScreen = s13

			print(string.format("[assets] Loaded UI image gameOverDefeatScreen from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/optionwindow_topbar.png",
			"sprites/background/menu/optionwindow_topbar.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.optionWindowTopbar = s13

			print(string.format("[assets] Loaded UI image optionWindowTopbar from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] optionWindowTopbar image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/mainmenu/logo.png",
			"sprites/mainmenu/logo.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.mainLogo = s13

			print(string.format("[assets] Loaded UI image mainLogo from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] mainLogo image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/optionbuttonrope.png",
			"sprites/background/menu/optionbuttonrope.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.optionButtonRope = s13

			print(string.format("[assets] Loaded UI image optionButtonRope from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] optionButtonRope image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/playbutton_dark.png",
			"sprites/background/menu/playbutton_dark.png"
		})

		if not s13 then
			print("[assets] playButtonDark image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.playButtonDark = s13
			s15, s16 = pcall(love.image.newImageData, s14)

			if s15 and s16 then
				M.ui.playButtonDarkData = s16
			end

			print(string.format("[assets] Loaded UI image playButtonDark from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/replaybutton_dark.png",
			"sprites/background/menu/replaybutton_dark.png"
		})

		if not s13 then
			print("[assets] replayButtonDark image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.replayButtonDark = s13
			s15, s16 = pcall(love.image.newImageData, s14)

			if s15 and s16 then
				M.ui.replayButtonDarkData = s16
			end

			print(string.format("[assets] Loaded UI image replayButtonDark from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/forfeitbutton_dark.png",
			"sprites/background/menu/forfeitbutton_dark.png"
		})

		if s13 then
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.forfeitButtonDark = s13
			s15, s16 = pcall(love.image.newImageData, s14)

			if s15 and s16 then
				M.ui.forfeitButtonDarkData = s16
			end

			print(string.format("[assets] Loaded UI image forfeitButtonDark from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		else
			print("[assets] forfeitButtonDark image not found (optional)")
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/optionbutton_dark.png",
			"sprites/background/menu/optionbutton_dark.png"
		})

		if not s13 then
			print("[assets] optionButtonDark image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.optionButtonDark = s13
			s15, s16 = pcall(love.image.newImageData, s14)

			if s15 and s16 then
				M.ui.optionButtonDarkData = s16
			end

			print(string.format("[assets] Loaded UI image optionButtonDark from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

		s13, s14 = loadFirstImage({
			"src/sprites/background/menu/tomainmenubutton_dark.png",
			"sprites/background/menu/tomainmenubutton_dark.png"
		})

		if not s13 then
			print("[assets] toMainMenuButtonDark image not found (optional)")
		else
			s13.setFilter(s13, "nearest", "nearest")

			M.ui.toMainMenuButtonDark = s13
			s15, s16 = pcall(love.image.newImageData, s14)

			if s15 and s16 then
				M.ui.toMainMenuButtonDarkData = s16
			end

			print(string.format("[assets] Loaded UI image toMainMenuButtonDark from %s (%dx%d)", s14, s13.getWidth(s13), s13.getHeight(s13)))
		end

	local function loadMenuButton(name, file)
		local img, used = loadFirstImage({
			"src/sprites/background/menu/" .. file,
			"sprites/background/menu/" .. file
		})

		if not img then
			print(string.format("[assets] %s image not found (optional)", name))
		else
			img:setFilter("nearest", "nearest")

			M.ui[name] = img

			print(string.format("[assets] Loaded UI image %s from %s (%dx%d)", name, used, img:getWidth(), img:getHeight()))

			local ok, data = pcall(love.image.newImageData, used)

			if ok and data then
				M.ui[name .. "Data"] = data
			end
		end
	end

	loadMenuButton("optionButton", "optionbutton.png")
	loadMenuButton("pauseBackButton", "pausebackbutton.png")
	loadMenuButton("pauseBackButtonDark", "pausebackbutton_dark.png")
	loadMenuButton("playButton", "playbutton.png")
	loadMenuButton("replayButton", "replaybutton.png")
	loadMenuButton("toMainMenuButton", "tomainmenubutton.png")
	loadMenuButton("forfeitButton", "forfeitbutton.png")
	loadMenuButton("gameOverNextButton", "gamendscreennext.png")
	loadMenuButton("gameOverAgainButton", "gamendscreenagain.png")
	loadMenuButton("gameOverUpgradeButton", "gamendscreenupgrade.png")

		s14, s15 = loadFirstImage({
			"src/sprites/background/button/nudgebutton.png",
			"sprites/background/button/nudgebutton.png"
		})

		if not s14 then
			print("[assets] nudgeButton image not found")
		else
			s14.setFilter(s14, "nearest", "nearest")

			M.ui.nudgeButton = s14
			M.ui.nudgeButtonQuads = {
				love.graphics.newQuad(0, 0, 39, 28, s14.getDimensions(s14)),
				love.graphics.newQuad(39, 0, 39, 28, s14.getDimensions(s14))
			}
			s16, s17 = pcall(love.image.newImageData, s15)

			if s16 and s17 then
				M.ui.nudgeButtonData = s17
			end

			print(string.format("[assets] Loaded UI image nudgeButton from %s (%dx%d)", s15, s14.getWidth(s14), s14.getHeight(s14)))
		end

		s13 = loadFirstImage({
			"src/sprites/background/button/nudgerockerbutton.png",
			"sprites/background/button/nudgerockerbutton.png"
		})

		if s13 then
			s13:setFilter("nearest", "nearest")

			M.ui.nudgeRockerButton = s13
			M.ui.nudgeRockerButtonQuads = {}

			for s17 = 1, 8 do
				M.ui.nudgeRockerButtonQuads[s17] = love.graphics.newQuad((s17 - 1) * 39, 0, 39, 32, s13.getDimensions(s13))
			end
		end

		s14, s15 = loadFirstImage({
			"src/sprites/background/button/stopbutton.png",
			"sprites/background/button/stopbutton.png"
		})

		if not s14 then
			print("[assets] stopButton image not found")
		else
			s14.setFilter(s14, "nearest", "nearest")

			M.ui.stopButton = s14
			M.ui.stopButtonQuads = {
				love.graphics.newQuad(0, 0, 39, 28, s14.getDimensions(s14)),
				love.graphics.newQuad(39, 0, 39, 28, s14.getDimensions(s14))
			}
			s16, s17 = pcall(love.image.newImageData, s15)

			if s16 and s17 then
				M.ui.stopButtonData = s17
			end

			print(string.format("[assets] Loaded UI image stopButton from %s (%dx%d)", s15, s14.getWidth(s14), s14.getHeight(s14)))
		end

		s7, s8 = nil

		for s12, s13 in ipairs({
			"src/sprites/background/mainbackground/wavecounter.png",
			"sprites/background/mainbackground/wavecounter.png"
		}) do
			if love.filesystem.getInfo(s13) then
				s7 = s13

				break
			end
		end

		if not s7 then
			print("[assets] waveCounter image not found (optional)")
		else
			s9 = love.graphics.newImage(s7)

			s9:setFilter("nearest", "nearest")

			M.ui.waveCounter = s9
			s10, s11 = pcall(love.image.newImageData, s7)

			if s10 and s11 then
				M.ui.waveCounterData = s11
			end

			print(string.format("[assets] Loaded UI image waveCounter from %s (%dx%d)", s7, s9:getWidth(), s9:getHeight()))
		end

		s7 = nil

		for s11, s12 in ipairs({
			"src/sprites/background/mainbackground/maxunit.png",
			"sprites/background/mainbackground/maxunit.png"
		}) do
			if love.filesystem.getInfo(s12) then
				s7 = s12

				break
			end
		end

		if not s7 then
			print("[assets] maxUnit image not found (optional)")
		else
			s8 = love.graphics.newImage(s7)

			s8:setFilter("nearest", "nearest")

			M.ui.maxUnit = s8
			s9, s10 = pcall(love.image.newImageData, s7)

			if s9 and s10 then
				M.ui.maxUnitData = s10
			end

			print(string.format("[assets] Loaded UI image maxUnit from %s (%dx%d)", s7, s8:getWidth(), s8:getHeight()))
		end

		s7 = nil

		for s11, s12 in ipairs({
			"src/sprites/background/mainbackground/maxuniticon.png",
			"sprites/background/mainbackground/maxuniticon.png"
		}) do
			if love.filesystem.getInfo(s12) then
				s7 = s12

				break
			end
		end

		if s7 then
			s8 = love.graphics.newImage(s7)

			s8:setFilter("nearest", "nearest")

			M.ui.maxUnitIcon = s8
			s9, s10 = pcall(love.image.newImageData, s7)

			if s9 and s10 then
				M.ui.maxUnitIconData = s10
			end

			print(string.format("[assets] Loaded UI image maxUnitIcon from %s (%dx%d)", s7, s8:getWidth(), s8:getHeight()))
		else
			print("[assets] maxUnitIcon image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/battlefieldicons/battle.png",
			"sprites/icons/battlefieldicons/battle.png",
			"src/sprites/icons/battlefieldicons/battle_small.png",
			"sprites/icons/battlefieldicons/battle_small.png"
		})

		if not s4 then
			print("[assets] waveBattleIcon image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.waveBattleIcon = s4

			print(string.format("[assets] Loaded UI image waveBattleIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/battlefieldicons/battle_small.png",
			"sprites/icons/battlefieldicons/battle_small.png"
		})

		if not s4 then
			print("[assets] waveBattleIconSmall image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.waveBattleIconSmall = s4

			print(string.format("[assets] Loaded UI image waveBattleIconSmall from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/battlefieldicons/boss.png",
			"sprites/icons/battlefieldicons/boss.png",
			"src/sprites/icons/battlefieldicons/boss_small.png",
			"sprites/icons/battlefieldicons/boss_small.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.waveBossIcon = s4

			print(string.format("[assets] Loaded UI image waveBossIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] waveBossIcon image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/battlefieldicons/boss_small.png",
			"sprites/icons/battlefieldicons/boss_small.png"
		})

		if not s4 then
			print("[assets] waveBossIconSmall image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.waveBossIconSmall = s4

			print(string.format("[assets] Loaded UI image waveBossIconSmall from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/judgementalert.png",
			"sprites/background/mainbackground/judgementalert.png"
		})

		if not s4 then
			print("[assets] judgementAlert image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.judgementAlert = s4

			print(string.format("[assets] Loaded UI image judgementAlert from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/battlefieldicons/alerticon.png",
			"sprites/icons/battlefieldicons/alerticon.png"
		})

		if not s4 then
			print("[assets] alertIcon image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.alertIcon = s4

			print(string.format("[assets] Loaded UI image alertIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/heart.png",
			"sprites/background/mainbackground/heart.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battlefieldHeart = s4

			print(string.format("[assets] Loaded UI image battlefieldHeart from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] battlefieldHeart image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/heartrope.png",
			"sprites/background/mainbackground/heartrope.png"
		})

		if not s4 then
			print("[assets] battlefieldHeartRope image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battlefieldHeartRope = s4

			print(string.format("[assets] Loaded UI image battlefieldHeartRope from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage(candidatePaths("battlereadyicon/battleclock01"))

		if not s4 then
			print("[assets] battleReadyOpen icon not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battleReadyOpen = s4
			s6, s7 = pcall(love.image.newImageData, s5)

			if s6 and s7 then
				M.ui.battleReadyOpenData = s7
			end

			print(string.format("[assets] Loaded UI image battleReadyOpen from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s7, s8 = loadFirstImage(candidatePaths("battlereadyicon/battleclock02"))

		if s7 then
			s7.setFilter(s7, "nearest", "nearest")

			M.ui.battleReadyClosed = s7
			s9, s10 = pcall(love.image.newImageData, s8)

			if s9 and s10 then
				M.ui.battleReadyClosedData = s10
			end

			print(string.format("[assets] Loaded UI image battleReadyClosed from %s (%dx%d)", s8, s7.getWidth(s7), s7.getHeight(s7)))
		else
			print("[assets] battleReadyClosed icon not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/slotbackground.png",
			"sprites/background/mainbackground/slotbackground.png"
		})

		if not s4 then
			print("[assets] slotBackground image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.slotBackground = s4

			print(string.format("[assets] Loaded UI image slotBackground from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/sloticons/bookshadow.png",
			"sprites/icons/sloticons/bookshadow.png"
		})

		if not s4 then
			print("[assets] slotBookShadow image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.slotBookShadow = s4

			print(string.format("[assets] Loaded UI image slotBookShadow from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/sloticons/book.png",
			"sprites/icons/sloticons/book.png"
		})

		if not s4 then
			print("[assets] slotBook image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.slotBook = s4
			s6, s7 = pcall(love.image.newImageData, s5)

			if s6 and s7 then
				M.ui.slotBookData = s7
			end

			print(string.format("[assets] Loaded UI image slotBook from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/sloticons/slotlock.png",
			"sprites/icons/sloticons/slotlock.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.slotLock = s4

			print(string.format("[assets] Loaded UI image slotLock from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] slotLock image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/scrollscreenani.png",
			"sprites/background/button/scrollscreenani.png",
			"src/sprites/background/button/scrollscreen.png",
			"sprites/background/button/scrollscreen.png"
		})

		if not s4 then
			print("[assets] scrollscreen image not found (optional)")
		else
			s4:setFilter("nearest", "nearest")

			s6 = s4:getWidth()
			s7 = s4:getHeight()
			s8 = tostring(s5 or ""):lower():find("scrollscreenani", 1, true) ~= nil
			s9 = s8 and 6 or 4
			s10 = s8 and 94 or math.max(1, math.floor(s6 / math.max(1, s9)))
			s11 = s8 and math.min(134, s7) or s7
			s12 = {}

			for s16 = 0, s9 - 1 do
				table.insert(s12, love.graphics.newQuad(s16 * s10, 0, s10, s11, s6, s7))
			end

			s13, s14 = pcall(love.image.newImageData, s5)

			if not s13 then
				s14 = nil
			end

			M.ui.scrollScreen = {
				image = s4,
				imageData = s14,
				quads = s12,
				frameW = s10,
				frameH = s11,
				frames = s9,
				iw = s6,
				ih = s7,
				orient = oriented
			}

			print(string.format("[assets] Loaded UI scrollscreen from %s (%dx%d, frames=%d)", s5, s6, s7, s9, oriented))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/corescrollbutton.png",
			"sprites/background/button/corescrollbutton.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.coreScrollButton = s4
			s6, s7 = pcall(love.image.newImageData, s5)

			if s6 and s7 then
				M.ui.coreScrollButtonData = s7
			end

			print(string.format("[assets] Loaded UI image coreScrollButton from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] coreScrollButton image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/itemslot.png",
			"sprites/background/button/itemslot.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemSlot = s4

			print(string.format("[assets] Loaded UI image itemSlot from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] itemSlot image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/itemslot_uncommon.png",
			"sprites/background/button/itemslot_uncommon.png"
		})

		if not s4 then
			print("[assets] itemSlotUncommon image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemSlotUncommon = s4

			print(string.format("[assets] Loaded UI image itemSlotUncommon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/itemslot_rare.png",
			"sprites/background/button/itemslot_rare.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemSlotRare = s4

			print(string.format("[assets] Loaded UI image itemSlotRare from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] itemSlotRare image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/itemslot_legend.png",
			"sprites/background/button/itemslot_legend.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemSlotLegend = s4

			print(string.format("[assets] Loaded UI image itemSlotLegend from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] itemSlotLegend image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/relics icon/item icons/00 delete.png"
		})

		if not s4 then
			print("[assets] itemDeleteIcon image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemDeleteIcon = s4

			print(string.format("[assets] Loaded UI image itemDeleteIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/icons/relics icon/item icons/00 reroll.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.itemRerollIcon = s4

			print(string.format("[assets] Loaded UI image itemRerollIcon from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] itemRerollIcon image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/battlefieldsection_dark.png",
			"sprites/background/button/battlefieldsection_dark.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battlefieldSectionDark = s4

			print(string.format("[assets] Loaded UI image battlefieldSectionDark from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] battlefieldSectionDark image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/battlefieldsection.png",
			"sprites/background/button/battlefieldsection.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.battlefieldSection = s4

			print(string.format("[assets] Loaded UI image battlefieldSection from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] battlefieldSection image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/shopsection_dark.png",
			"sprites/background/button/shopsection_dark.png"
		})

		if not s4 then
			print("[assets] shopSectionDark image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.shopSectionDark = s4

			print(string.format("[assets] Loaded UI image shopSectionDark from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/shopsection.png",
			"sprites/background/button/shopsection.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.shopSection = s4

			print(string.format("[assets] Loaded UI image shopSection from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] shopSection image not found (optional)")
		end

		s6 = {
			"shopSectionDarkRestock1",
			"shopsection_dark_restock1"
		}

		for s6, s7 in ipairs({
			{
				"shopSectionRestock2",
				"shopsection_restock2"
			},
			{
				"shopSectionRestock1",
				"shopsection_restock1"
			},
			{
				"shopSectionDarkRestock2",
				"shopsection_dark_restock2"
			},
			s6
		}) do
			s8 = loadFirstImage({
				"src/sprites/background/button/" .. s7[2] .. ".png",
				"sprites/background/button/" .. s7[2] .. ".png"
			})

			if not s8 then
				print("[assets] " .. s7[1] .. " image not found (optional)")
			else
				s8.setFilter(s8, "nearest", "nearest")

				M.ui[s7[1]] = s8
			end
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/stonesection_dark.png",
			"sprites/background/button/stonesection_dark.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.stoneSectionDark = s4

			print(string.format("[assets] Loaded UI image stoneSectionDark from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] stoneSectionDark image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/stonesection.png",
			"sprites/background/button/stonesection.png"
		})

		if not s4 then
			print("[assets] stoneSection image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.stoneSection = s4

			print(string.format("[assets] Loaded UI image stoneSection from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/codexsection_dark.png",
			"sprites/background/button/codexsection_dark.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.codexSectionDark = s4

			print(string.format("[assets] Loaded UI image codexSectionDark from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] codexSectionDark image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/dpsbutton.png",
			"sprites/background/button/dpsbutton.png"
		})

		if not s4 then
			print("[assets] dpsButton image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsButton = s4

			print(string.format("[assets] Loaded UI image dpsButton from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/dpsbutton_pressed.png",
			"sprites/background/button/dpsbutton_pressed.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsButtonPressed = s4

			print(string.format("[assets] Loaded UI image dpsButtonPressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] dpsButtonPressed image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/dpsbuttonclose.png",
			"sprites/background/button/dpsbuttonclose.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsButtonClose = s4

			print(string.format("[assets] Loaded UI image dpsButtonClose from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] dpsButtonClose image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/dpsbuttonclose_pressed.png",
			"sprites/background/button/dpsbuttonclose_pressed.png"
		})

		if not s4 then
			print("[assets] dpsButtonClosePressed image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsButtonClosePressed = s4

			print(string.format("[assets] Loaded UI image dpsButtonClosePressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/synergybutton.png",
			"sprites/background/button/synergybutton.png"
		})

		if not s4 then
			print("[assets] synergyButton image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.synergyButton = s4

			print(string.format("[assets] Loaded UI image synergyButton from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/synergybutton_pressed.png",
			"sprites/background/button/synergybutton_pressed.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.synergyButtonPressed = s4

			print(string.format("[assets] Loaded UI image synergyButtonPressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] synergyButtonPressed image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/synergybuttonclose.png",
			"sprites/background/button/synergybuttonclose.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.synergyButtonClose = s4

			print(string.format("[assets] Loaded UI image synergyButtonClose from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] synergyButtonClose image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/synergybuttonclose_pressed.png",
			"sprites/background/button/synergybuttonclose_pressed.png"
		})

		if not s4 then
			print("[assets] synergyButtonClosePressed image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.synergyButtonClosePressed = s4

			print(string.format("[assets] Loaded UI image synergyButtonClosePressed from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/dpsshadow.png",
			"sprites/background/button/dpsshadow.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsShadow = s4

			print(string.format("[assets] Loaded UI image dpsShadow from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] dpsShadow image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/dpswindow.png",
			"sprites/background/mainbackground/dpswindow.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsWindow = s4

			print(string.format("[assets] Loaded UI image dpsWindow from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] dpsWindow image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/synergywindow.png",
			"sprites/background/mainbackground/synergywindow.png"
		})

		if not s4 then
			print("[assets] synergyWindow image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.synergyWindow = s4

			print(string.format("[assets] Loaded UI image synergyWindow from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/dpsslot.png",
			"sprites/background/mainbackground/dpsslot.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.dpsSlot = s4

			print(string.format("[assets] Loaded UI image dpsSlot from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] dpsSlot image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/shopbackgroundinfobackground.png",
			"sprites/background/mainbackground/shopbackgroundinfobackground.png"
		})

		if not s4 then
			print("[assets] shopInfoBackground image not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.shopInfoBackground = s4

			print(string.format("[assets] Loaded UI image shopInfoBackground from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/stonequest.png",
			"sprites/background/mainbackground/stonequest.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.stoneQuest = s4

			print(string.format("[assets] Loaded UI image stoneQuest from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] stoneQuest image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/mainbackground/stonequestbackground.png",
			"sprites/background/mainbackground/stonequestbackground.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			M.ui.stoneQuestBackground = s4

			print(string.format("[assets] Loaded UI image stoneQuestBackground from %s (%dx%d)", s5, s4.getWidth(s4), s4.getHeight(s4)))
		else
			print("[assets] stoneQuestBackground image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/sprites/background/button/spinstick.png",
			"sprites/background/button/spinstick.png"
		})

		if s4 then
			s4:setFilter("nearest", "nearest")

			s6 = s4:getWidth()
			s7 = s4:getHeight()
			s8 = 7
			s9 = math.max(1, math.floor(s6 / math.max(1, s8)))
			s10 = s7
			s11 = {}

			for s15 = 0, s8 - 1 do
				table.insert(s11, love.graphics.newQuad(s15 * s9, 0, s9, s10, s6, s7))
			end

			s12, s13 = pcall(love.image.newImageData, s5)

			if not s12 then
				s13 = nil
			end

			M.ui.spinstick = {
				image = s4,
				imageData = s13,
				quads = s11,
				frameW = s9,
				frameH = s10,
				frames = s8,
				iw = s6,
				ih = s7,
				orient = oriented
			}

			print(string.format("[assets] Loaded UI spinstick from %s (%dx%d, frames=%d, orient=%s)", s5, s6, s7, s8, tostring(oriented)))
		else
			print("[assets] spinstick image not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/coinfont.png",
			"data/font/coinfont/coinfont.png"
		})

		if not s4 then
			print("[assets] coin digit sprite font not found (optional)")
		else
			s4:setFilter("nearest", "nearest")

			s6 = s4:getWidth()
			s7 = s4:getHeight()

			if s6 % 13 == 0 then
				s8 = "1234567890FRE"
			else
				s8 = "1234567890"
			end

			s10 = #s8
			s11 = math.floor(s6 / s10)

			if s11 <= 0 then
				s11 = s6
			end

			s12 = {}

			for s16 = 0, s10 - 1 do
				s12[s16 + 1] = love.graphics.newQuad(s16 * s11, 0, s11, s7, s6, s7)
			end

			M.ui.coinDigits = {
				image = s4,
				quads = s12,
				frameW = s11,
				frameH = s7,
				order = s8
			}

			print(string.format("[assets] Loaded coin sprite font (%s) from %s (%dx%d, frameW=%d)", s8, s5, s6, s7, s11))
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/coinfontgreen.png",
			"data/font/coinfont/coinfontgreen.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			s6 = s4.getWidth(s4)
			s7 = s4.getHeight(s4)
			s8 = 11
			s9 = math.floor(s6 / 11)

			if s9 <= 0 then
				s9 = s6
			end

			s10 = {}

			for s14 = 0, s8 - 1 do
				s10[s14 + 1] = love.graphics.newQuad(s14 * s9, 0, s9, s7, s6, s7)
			end

			M.ui.coinDigitsGreen = {
				order = "1234567890+",
				image = s4,
				quads = s10,
				frameW = s9,
				frameH = s7
			}

			print(string.format("[assets] Loaded coin green sprite font from %s (%dx%d, frameW=%d)", s5, s6, s7, s9))
		else
			print("[assets] coin green sprite font not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/coinfontred.png",
			"data/font/coinfont/coinfontred.png"
		})

		if not s4 then
			print("[assets] coin red sprite font not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			s6 = s4.getWidth(s4)
			s7 = s4.getHeight(s4)
			s8 = 11
			s9 = math.floor(s6 / 11)

			if s9 <= 0 then
				s9 = s6
			end

			s10 = {}

			for s14 = 0, s8 - 1 do
				s10[s14 + 1] = love.graphics.newQuad(s14 * s9, 0, s9, s7, s6, s7)
			end

			M.ui.coinDigitsRed = {
				order = "1234567890-",
				image = s4,
				quads = s10,
				frameW = s9,
				frameH = s7
			}

			print(string.format("[assets] Loaded coin red sprite font from %s (%dx%d, frameW=%d)", s5, s6, s7, s9))
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/numberpink.png",
			"data/font/coinfont/numberpink.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			s6 = s4.getWidth(s4)
			s7 = s4.getHeight(s4)
			s8 = 10
			s9 = math.floor(s6 / 10)

			if s9 <= 0 then
				s9 = s6
			end

			s10 = {}

			for s14 = 0, s8 - 1 do
				s10[s14 + 1] = love.graphics.newQuad(s14 * s9, 0, s9, s7, s6, s7)
			end

			M.ui.spinDigitsPink = {
				order = "123456789-",
				image = s4,
				quads = s10,
				frameW = s9,
				frameH = s7
			}

			print(string.format("[assets] Loaded pink number font from %s (%dx%d, frameW=%d)", s5, s6, s7, s9))
		else
			print("[assets] pink number font not found (optional)")
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/numberheartred.png",
			"data/font/coinfont/numberheartred.png"
		})

		if not s4 then
			print("[assets] heart red number font (numberheartred.png) not found (optional)")
		else
			s4.setFilter(s4, "nearest", "nearest")

			s6 = s4.getWidth(s4)
			s7 = s4.getHeight(s4)
			s8 = 11
			s9 = math.floor(s6 / 11)

			if s9 <= 0 then
				s9 = s6
			end

			s10 = {}

			for s14 = 0, s8 - 1 do
				s10[s14 + 1] = love.graphics.newQuad(s14 * s9, 0, s9, s7, s6, s7)
			end

			M.ui.hpDigitsHeartRed = {
				order = "1234567890-",
				image = s4,
				quads = s10,
				frameW = s9,
				frameH = s7
			}

			print(string.format("[assets] Loaded heart red number font from %s (%dx%d, frameW=%d)", s5, s6, s7, s9))
		end

		s4, s5 = loadFirstImage({
			"src/data/font/coinfont/numberdark.png",
			"data/font/coinfont/numberdark.png"
		})

		if s4 then
			s4.setFilter(s4, "nearest", "nearest")

			s6 = s4.getWidth(s4)
			s7 = s4.getHeight(s4)
			s8 = 10
			s9 = math.floor(s6 / 10)

			if s9 <= 0 then
				s9 = s6
			end

			s10 = {}

			for s14 = 0, s8 - 1 do
				s10[s14 + 1] = love.graphics.newQuad(s14 * s9, 0, s9, s7, s6, s7)
			end

			M.ui.hpDigitsDark = {
				order = "123456789-",
				image = s4,
				quads = s10,
				frameW = s9,
				frameH = s7
			}

			print(string.format("[assets] Loaded dark number font from %s (%dx%d, frameW=%d)", s5, s6, s7, s9))
		else
			print("[assets] dark number font (numberdark.png) not found (optional)")
		end

	s4, s5 = loadFirstImage({
		"src/data/font/m16font/m6x11.png",
		"data/font/m16font/m6x11.png",
		"src/data/font/m16font/m6x11.PNG",
		"data/font/m16font/m6x11.PNG"
	})

	if not s4 then
		print("[assets] m6x11 sprite font not found (optional)")
	else
		s4.setFilter(s4, "nearest", "nearest")

		s6 = s4.getWidth(s4)
		s7 = s4.getHeight(s4)
		s8 = "0123456789abcdefghijklmnopqrstuvwxyz!?&/:;."
		s9 = 6
		s10 = 11
		s11 = #s8 * 6

		if s7 < 11 or s6 < s11 then
			print(string.format("[assets] Warning: m6x11.png size %dx%d smaller than expected %dx%d (w=%d for %d chars). Will attempt partial load.", s6, s7, s11, s10, s11, #s8))
		end

		s12 = {}
		s13 = {}

		for s17 = 1, #s8 do
			s12[s17] = love.graphics.newQuad((s17 - 1) * s9, 0, s9, s10, s6, s7)
			s13[s8.sub(s8, s17, s17)] = s12[s17]
		end

		M.ui.m6x11 = {
			spacing = 0,
			image = s4,
			quads = s12,
			map = s13,
			order = s8,
			charW = s9,
			charH = s10,
			draw = function (self, text, x, y, opts)
				if not self.image or not text then
					return 0
				end

				local scale = opts and opts.scale or 1
				local spacing = opts and opts.spacing or self.spacing or 0
				local image = self.image
				local advance = (self.charW + spacing) * scale
				local cursorX = x

				for i = 1, #text do
					local quad = self.map[text:sub(i, i)]

					if quad then
						love.graphics.draw(image, quad, cursorX, y, 0, scale, scale)
					end

					cursorX = cursorX + advance
				end

				return cursorX - x
			end,
			measure = function (self, text, opts)
				if not text then
					return 0, self.charH
				end

				local scale = opts and opts.scale or 1
				local spacing = opts and opts.spacing or self.spacing or 0

				return (#text * (self.charW + spacing) - spacing) * scale, self.charH * scale
			end
		}

		print(string.format("[assets] Loaded m6x11 sprite font from %s (sheet=%dx%d, chars=%d, char=%dx%d)", s5, s6, s7, #s8, s9, s10))
	end

	local hpFontFound = nil

	for _, fontPath in ipairs({
		"src/data/font/heartfont/Galmuri9heart_K.fnt",
		"data/font/heartfont/Galmuri9heart_K.fnt"
	}) do
		if love.filesystem.getInfo(fontPath) then
			local okFont, font = pcall(love.graphics.newFont, fontPath)

			if okFont and font then
				font.setFilter(font, "nearest", "nearest")

				hpFontFound = font

				M.ui.hpFont = font

				print(string.format("[assets] Loaded HP BMFont from %s (height=%d)", fontPath, font.getHeight(font)))

				break
			end
		end
	end

	if not hpFontFound then
		print("[assets] HP BMFont (heartfont) not found (optional, will use sprite digits if available)")
	end

	M.projectiles = {}
	M.projectilesMeta = {}

	local function loadProjectile(name, paths, frames, speed, opts)
		opts = opts or {}
		frames = frames or 1
		speed = speed or 0.1

		local image, used = loadFirstImage(paths)

		if not image then
			M.projectilesMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing projectile sprite %s (tried like %s)", name, used))

			return
		end

		local iw = image:getWidth()
		local ih = image:getHeight()
		local frameW = opts.frameW or math.floor(iw / math.max(1, frames))
		local frameH = opts.frameH or ih
		local rowY = opts.rowY or 0
		local quads = {}
		local bounds = {}
		local imageData = loadImageDataCached(used)
		local threshold = opts.preciseAlphaCollision == true and 0 or 0.05

		local function trimBounds(x, y)
			if not imageData then
				return {
					x = 0,
					y = 0,
					w = frameW,
					h = frameH
				}
			end

			local minX = frameW
			local minY = frameH
			local maxX = -1
			local maxY = -1

			for dy = 0, frameH - 1 do
				for dx = 0, frameW - 1 do
					local r, g, b, a = imageData:getPixel(x + dx, y + dy)

					if a and a > threshold then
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

			if maxX < minX or maxY < minY then
				return {
					x = 0,
					y = 0,
					w = frameW,
					h = frameH
				}
			end

			return {
				x = minX,
				y = minY,
				w = maxX - minX + 1,
				h = maxY - minY + 1
			}
		end

		for i = 0, frames - 1 do
			local qx = i * frameW
			local qy = rowY

			table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))

			bounds[i + 1] = trimBounds(qx, qy)
		end

		M.projectiles[name] = {
			image = image,
			imageData = imageData,
			frameW = frameW,
			frameH = frameH,
			frames = frames,
			speed = speed,
			quads = quads,
			bounds = bounds,
			travelSpeed = opts.travelSpeed,
			dmgMul = opts.dmgMul or 1,
			animation = opts.animation,
			rowY = rowY,
			preciseAlphaCollision = opts.preciseAlphaCollision == true
		}
		M.projectilesMeta[name] = {
			found = true,
			used = used,
			iw = iw,
			ih = ih,
			frameW = frameW,
			frameH = frameH,
			rowY = rowY
		}

		print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=%d)", name, used, iw, ih, frames))
	end

		loadProjectile("JesterCardBasic", {
			"src/sprites/units/Jester/01SpecialJesterProjectile.png",
			"sprites/units/Jester/01SpecialJesterProjectile.png"
		}, 4, 0.08, {
			rowY = 0,
			animation = "basic",
			dmgMul = 1,
			travelSpeed = 240,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("JesterCardSkill", {
			"src/sprites/units/Jester/01SpecialJesterProjectile.png",
			"sprites/units/Jester/01SpecialJesterProjectile.png"
		}, 8, 0.08, {
			rowY = 16,
			animation = "skill",
			dmgMul = 1,
			travelSpeed = 240,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("TricksterCardBasic", {
			"src/sprites/units/Jester/02SpecialClown_01Projectile.png",
			"src/sprites/units/Jester/02SpecialJester_01Projectile.png",
			"sprites/units/Jester/02SpecialClown_01Projectile.png",
			"sprites/units/Jester/02SpecialJester_01Projectile.png"
		}, 4, 0.08, {
			rowY = 0,
			animation = "basic",
			dmgMul = 1,
			travelSpeed = 240,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("TricksterCardSkill", {
			"src/sprites/units/Jester/02SpecialClown_01Projectile.png",
			"src/sprites/units/Jester/02SpecialJester_01Projectile.png",
			"sprites/units/Jester/02SpecialClown_01Projectile.png",
			"sprites/units/Jester/02SpecialJester_01Projectile.png"
		}, 8, 0.08, {
			rowY = 16,
			animation = "skill",
			dmgMul = 1,
			travelSpeed = 240,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("IllusionistProjectile", {
			"src/sprites/units/Jester/03SpecialJester_01_01Projectile.png",
			"sprites/units/Jester/03SpecialJester_01_01Projectile.png"
		}, 5, 0.08, {
			rowY = 0,
			animation = "basic",
			dmgMul = 1,
			travelSpeed = 240,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("FerretTamerProjectile", {
			"src/sprites/units/Jester/03SpecialJester_02Projectile.png",
			"sprites/units/Jester/03SpecialJester_02Projectile.png"
		}, 5, 0.1, {
			rowY = 0,
			animation = "flight",
			dmgMul = 1,
			travelSpeed = 210,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("FerretTamerProjectileVanish", {
			"src/sprites/units/Jester/03SpecialJester_02Projectile.png",
			"sprites/units/Jester/03SpecialJester_02Projectile.png"
		}, 4, 0.1, {
			rowY = 16,
			animation = "vanish",
			dmgMul = 1,
			travelSpeed = 0,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("HumanArrow", {
			"src/sprites/projectile/humanarrow.png",
			"sprites/projectile/humanarrow.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("CupidArrow", {
			"src/sprites/units/ArcherMan/05Prism/02PrismArcherMan_01Projectile.png",
			"sprites/units/ArcherMan/05Prism/02PrismArcherMan_01Projectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			travelSpeed = 220,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("SharpshooterArrow", {
			"src/sprites/units/ArcherMan/05Prism/01PrismArcherManProjectile.png",
			"sprites/units/ArcherMan/05Prism/01PrismArcherManProjectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			travelSpeed = 220,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("SkeletonArcherArrow", {
			"src/sprites/units/ArcherMan/04Legend/01LegendArcherManProjectile.png",
			"sprites/units/ArcherMan/04Legend/01LegendArcherManProjectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			travelSpeed = 220,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("DarkArcherArrow", {
			"src/sprites/units/ArcherMan/04Legend/02LegendArcherMan_01Projectile.png",
			"sprites/units/ArcherMan/04Legend/02LegendArcherMan_01Projectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			travelSpeed = 220,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("IllusionArcherArrow", {
			"src/sprites/units/ArcherMan/04Legend/02LegendArcherMan_02Projectile.png",
			"sprites/units/ArcherMan/04Legend/02LegendArcherMan_02Projectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			travelSpeed = 220,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("GnollArcherArrow", {
			"src/sprites/enemy/Gnolls/GnollArcherArrow.png",
			"sprites/enemy/Gnolls/GnollArcherArrow.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("FirebreatherFire", {
			"src/sprites/enemy/Lizard/FirebreatherFire.png",
			"sprites/enemy/Lizard/FirebreatherFire.png"
		}, 7, 0.12)
		loadProjectile("CackleShamanProjectile", {
			"src/sprites/enemy/Gnolls/CackleShamanprojectile.png",
			"sprites/enemy/Gnolls/CackleShamanprojectile.png"
		}, 4, 0.12, {
			dmgMul = 1,
			travelSpeed = 210
		})
		loadProjectile("EmberImpProjectile", {
			"src/sprites/enemy/Demon/02Ember ImpPrjectile.png",
			"sprites/enemy/Demon/02Ember ImpPrjectile.png"
		}, 3, 0.08, {
			dmgMul = 1,
			travelSpeed = 210,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("RascalImpProjectile", {
			"src/sprites/enemy/Demon/03Rascal ImpProjectile.png",
			"sprites/enemy/Demon/03Rascal ImpProjectile.png"
		}, 1, 0.1, {
			dmgMul = 1,
			travelSpeed = 230,
			preciseAlphaCollision = true,
			frameH = 24,
			frameW = 24
		})
		loadProjectile("SkeletonDragonSkill", {
			"src/sprites/enemy/Demon/boss/02Skeleton DragonSkill.png",
			"sprites/enemy/Demon/boss/02Skeleton DragonSkill.png"
		}, 9, 0.12, {
			animation = "soul_backflow",
			dmgMul = 1,
			travelSpeed = 0,
			frameH = 32,
			frameW = 48
		})
		loadProjectile("DoomDragonSkill", {
			"src/sprites/enemy/Demon/boss/03Doom DragonSkill.png",
			"sprites/enemy/Demon/boss/03Doom DragonSkill.png"
		}, 9, 0.12, {
			animation = "doom_burn",
			dmgMul = 1,
			travelSpeed = 0,
			frameH = 32,
			frameW = 48
		})
		loadProjectile("SpaceAssassinShuriken", {
			"src/sprites/enemy/Star Wanderers/01Space AssassinProjectile.png",
			"sprites/enemy/Star Wanderers/01Space AssassinProjectile.png"
		}, 4, 0.12, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 120,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceAssassinShurikenGone", {
			"src/sprites/enemy/Star Wanderers/01Space AssassinProjectile.png",
			"sprites/enemy/Star Wanderers/01Space AssassinProjectile.png"
		}, 4, 0.12, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("StarJudgeProjectile", {
			"src/sprites/enemy/Star Wanderers/boss/02Star JudgeProjectile.png",
			"sprites/enemy/Star Wanderers/boss/02Star JudgeProjectile.png"
		}, 3, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 210,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("CosmicSovereignSkill", {
			"src/sprites/enemy/Star Wanderers/boss/03Cosmic SovereignSkill.png",
			"sprites/enemy/Star Wanderers/boss/03Cosmic SovereignSkill.png"
		}, 7, 0.42857142857142855, {
			rowY = 0,
			frameH = 48,
			frameW = 48,
			animation = "idle"
		})
		loadProjectile("CosmicSovereignProjectile", {
			"src/sprites/enemy/Star Wanderers/boss/03Cosmic SovereignProjectile.png",
			"sprites/enemy/Star Wanderers/boss/03Cosmic SovereignProjectile.png"
		}, 8, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 210,
			preciseAlphaCollision = true,
			frameH = 22,
			frameW = 22
		})
		loadProjectile("SpaceHunterProjectile", {
			"src/sprites/enemy/Star Wanderers/03Space HunterProjectile.png",
			"sprites/enemy/Star Wanderers/03Space HunterProjectile.png"
		}, 1, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 210,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceHunterProjectileGone", {
			"src/sprites/enemy/Star Wanderers/03Space HunterProjectile.png",
			"sprites/enemy/Star Wanderers/03Space HunterProjectile.png"
		}, 3, 0.1, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceWizardProjectile", {
			"src/sprites/enemy/Star Wanderers/06Space WizardProjectile.png",
			"sprites/enemy/Star Wanderers/06Space WizardProjectile.png"
		}, 4, 0.11, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 145,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceWizardProjectileGone", {
			"src/sprites/enemy/Star Wanderers/06Space WizardProjectile.png",
			"sprites/enemy/Star Wanderers/06Space WizardProjectile.png"
		}, 4, 0.11, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceHunterGravityArrow", {
			"src/sprites/enemy/Star Wanderers/03Space HunterSkill.png",
			"sprites/enemy/Star Wanderers/03Space HunterSkill.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 140,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("SpaceHunterGravityArrowGone", {
			"src/sprites/enemy/Star Wanderers/03Space HunterSkill.png",
			"sprites/enemy/Star Wanderers/03Space HunterSkill.png"
		}, 4, 0.1, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("StarlightPaladinProjectile", {
			"src/sprites/enemy/Star Wanderers/09Starlight PaladinProjectile.png",
			"sprites/enemy/Star Wanderers/09Starlight PaladinProjectile.png"
		}, 3, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 0,
			travelSpeed = 170,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("StarlightPaladinProjectileGone", {
			"src/sprites/enemy/Star Wanderers/09Starlight PaladinProjectile.png",
			"sprites/enemy/Star Wanderers/09Starlight PaladinProjectile.png"
		}, 4, 0.1, {
			rowY = 32,
			animation = "gone",
			dmgMul = 0,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("StarPriestessHammer", {
			"src/sprites/enemy/Star Wanderers/10Star PriestessProjectile.png",
			"sprites/enemy/Star Wanderers/10Star PriestessProjectile.png"
		}, 7, 0.07, {
			rowY = 0,
			animation = "hammer_rain",
			dmgMul = 0.75,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("CackleShamanCurseDoll", {
			"src/sprites/enemy/Gnolls/cursedoll.png",
			"sprites/enemy/Gnolls/cursedoll.png"
		}, 4, 0.13, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("WastelandBiteIcon", {
			"src/sprites/enemy/Gnolls/bite.png",
			"sprites/enemy/Gnolls/bite.png"
		}, 4, 0.06, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("PackChiefSkill", {
			"src/sprites/enemy/Gnolls/PackChiefskill.png",
			"sprites/enemy/Gnolls/PackChiefskill.png"
		}, 3, 0.08, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("DunefangProjectile", {
			"src/sprites/enemy/Gnolls/boss/Dunefangprojectile.png",
			"sprites/enemy/Gnolls/boss/Dunefangprojectile.png"
		}, 4, 0.24, {
			dmgMul = 1,
			travelSpeed = 95
		})
		loadProjectile("ElfArrow", {
			"src/sprites/projectile/elfarrow.png",
			"sprites/projectile/elfarrow.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("AbyssArrow", {
			"src/sprites/projectile/abyssarrow.png",
			"sprites/projectile/abyssarrow.png"
		}, 4, 0.08, {
			dmgMul = 1.15,
			travelSpeed = 240
		})
		loadProjectile("ElfPurpleArrow", {
			"src/sprites/projectile/elfpurplearrow.png",
			"sprites/projectile/elfpurplearrow.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 230
		})
		loadProjectile("AssaultBarrierAttack", {
			"src/sprites/projectile/AssaultBarrierattack.png",
			"sprites/projectile/AssaultBarrierattack.png"
		}, 4, 0.14, {
			dmgMul = 1,
			travelSpeed = 260
		})
		loadProjectile("SpawnEffect", {
			"src/sprites/projectile/spawneffect.png",
			"sprites/projectile/spawneffect.png"
		}, 8, 0.0875, {})
		loadProjectile("AbyssArrow2", {
			"src/sprites/projectile/abyssarrow2.png",
			"sprites/projectile/abyssarrow2.png"
		}, 6, 0.08, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("WoodWardenAttack", {
			"src/sprites/projectile/woodwardenattack.png",
			"sprites/projectile/woodwardenattack.png"
		}, 11, 0.08, {
			dmgMul = 1.4,
			travelSpeed = 0
		})
		loadProjectile("EyeWarlockProjectile", {
			"src/sprites/enemy/Eyes/eyewarlockprojectile.png",
			"sprites/enemy/Eyes/eyewarlockprojectile.png"
		}, 3, 0.1, {
			dmgMul = 1,
			travelSpeed = 180
		})
		loadProjectile("HumanMagic", {
			"src/sprites/projectile/humanmagic.png",
			"sprites/projectile/humanmagic.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("ElfMagic", {
			"src/sprites/projectile/elfmagic.png",
			"sprites/projectile/elfmagic.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 230
		})
		loadProjectile("BindingBoltAttack", {
			"src/sprites/projectile/BindingBoltAttack.png",
			"sprites/projectile/BindingBoltAttack.png"
		}, 4, 0.14, {
			dmgMul = 1,
			travelSpeed = 150
		})
	do
		local name = "루나 현자 발사체"
		local paths = {
			"src/sprites/projectile/lunaspell.png",
			"sprites/projectile/lunaspell.png"
		}
		local img, used = loadFirstImage(paths)

		if img then
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 32
			local frameH = 32
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end


					for i = 0, 3 do
						local qx = i * frameW
						local qy = 0

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

					for i = 0, 2 do
						local qx = i * frameW
						local qy = 32

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

			M.projectiles[name] = {
				frames = 7,
				speed = 0.1,
				travelSpeed = 240,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}

			M.projectilesMeta[name] = {
				found = true,
				used = used,
				iw = iw,
				ih = ih,
				frameW = frameW,
				frameH = frameH
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=7)", name, used, iw, ih))
		else
			M.projectilesMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing projectile sprite %s (tried like %s)", name, used))
		end
	end

	do
		local name = "안틀러 발사체"
		local paths = {
			"src/sprites/projectile/antlerspell.png",
			"sprites/projectile/antlerspell.png"
		}
		local img, used = loadFirstImage(paths)

		if img then
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 32
			local frameH = 32
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end


					for i = 0, 4 do
						local qx = i * frameW
						local qy = 0

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

					for i = 0, 2 do
						local qx = i * frameW
						local qy = 32

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

			M.projectiles[name] = {
				frames = 8,
				speed = 0.1,
				travelSpeed = 240,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}

			M.projectilesMeta[name] = {
				found = true,
				used = used,
				iw = iw,
				ih = ih,
				frameW = frameW,
				frameH = frameH
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=8)", name, used, iw, ih))
		else
			M.projectilesMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing projectile sprite %s (tried like %s)", name, used))
		end
	end


		loadProjectile("BoneGreenSpell", {
			"src/sprites/projectile/bonegreenspell.png",
			"sprites/projectile/bonegreenspell.png"
		}, 2, 0.1, {
			dmgMul = 1.1,
			travelSpeed = 230
		})
		loadProjectile("BoneMagic", {
			"src/sprites/projectile/bonespell.png",
			"sprites/projectile/bonespell.png"
		}, 4, 0.1, {
			dmgMul = 1.05,
			travelSpeed = 230
		})
		loadProjectile("PierceProjectile", {
			"src/sprites/projectile/pierceprojectile.png",
			"sprites/projectile/pierceprojectile.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 155
		})
		loadProjectile("ThrowingAxe", {
			"src/sprites/enemy/Orcs/MiniThrowingAxe.png",
			"sprites/enemy/Orcs/MiniThrowingAxe.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("LizardHunterSpear", {
			"src/sprites/enemy/Lizard/LizardHunterSpear.png",
			"sprites/enemy/Lizard/LizardHunterSpear.png"
		}, 1, 0.1, {
			dmgMul = 1,
			travelSpeed = 200
		})
		loadProjectile("VikingAxe", {
			"src/sprites/projectile/VikingAxe.png",
			"sprites/projectile/VikingAxe.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 160
		})
		loadProjectile("OrcAxe", {
			"src/sprites/enemy/Orcs/MiniThrowingAxe_S.png",
			"sprites/enemy/Orcs/MiniThrowingAxe_S.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("OrcArchShamanAttack", {
			"src/sprites/projectile/OrcArchShamanattack.png",
			"sprites/projectile/OrcArchShamanattack.png"
		}, 5, 0.08, {
			dmgMul = 1,
			travelSpeed = 210
		})
		loadProjectile("OrcArchShamanSkill", {
			"src/sprites/projectile/OrcArchShamanSkill.png",
			"sprites/projectile/OrcArchShamanSkill.png"
		}, 5, 0.14, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("CombustionBlastProjectile", {
			"src/sprites/units/SwordMan/03Rare/03RareSwordMan_02_01Projectile.png"
		}, 4, 0.1, {
			dmgMul = 1,
			frameH = 16,
			frameW = 32,
			travelSpeed = 220
		})
		loadProjectile("FireCone", {
			"src/sprites/projectile/FireCone.png"
		}, 10, 0.06, {
			travelSpeed = 0
		})
		loadProjectile("MeteorFall", {
			"src/sprites/projectile/meteorfall.png"
		}, 6, 0.08, {
			travelSpeed = 0
		})
		loadProjectile("MeteorGround", {
			"src/sprites/projectile/meteorground.png"
		}, 5, 0.1, {
			travelSpeed = 0
		})

	do
		local name = "ShadowSorcererAttack"
		local paths = {
			"src/sprites/projectile/shadowsorcererattack.png",
			"sprites/projectile/shadowsorcererattack.png"
		}
		local img, used = loadFirstImage(paths)

		if not img then
			print("[assets] Missing projectile sprite " .. name)
		else
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 32
			local frameH = 32
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end


					for i = 0, 2 do
						local qx = i * frameW
						local qy = 0

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

					for i = 0, 1 do
						local qx = i * frameW
						local qy = 32

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

			M.projectiles[name] = {
				frames = 5,
				speed = 0.1,
				travelSpeed = 240,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=5)", name, used, iw, ih))
		end
	end

	do
		local name = "ArcaneCore"
		-- NOTE: the original tries the "src/..." path twice (no "sprites/..." fallback);
	-- this duplication is in the bytecode itself and is preserved verbatim.
	local paths = {
			"src/sprites/projectile/ArcaneCore.png",
			"src/sprites/projectile/ArcaneCore.png"
		}
		local img, used = loadFirstImage(paths)

		if img then
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local quads = {}

			for row = 0, 2 do
				for col = 0, 4 do
					table.insert(quads, love.graphics.newQuad(col * 16, row * 16, 16, 16, iw, ih))
				end
			end

			if M.projectiles then
				M.projectiles[name] = {
					frames = 15,
					frameH = 16,
					frameW = 16,
					image = img,
					quads = quads
				}

				print("[assets] Loaded ArcaneCore projectile successfully from tryLoad")
			end
		end
	end

	do
		local name = "ArcaneOrb"
		-- NOTE: the original tries the "src/..." path twice (no "sprites/..." fallback);
	-- this duplication is in the bytecode itself and is preserved verbatim.
	local paths = {
			"src/sprites/projectile/ArcaneOrb.png",
			"src/sprites/projectile/ArcaneOrb.png"
		}
		local img, used = loadFirstImage(paths)

		if img then
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 16
			local frameH = 16
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end


					for i = 0, 4 do
						local qx = i * frameW
						local qy = 0

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

					for i = 0, 1 do
						local qx = i * frameW
						local qy = 16

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

			M.projectiles[name] = {
				frames = 7,
				speed = 0.08,
				travelSpeed = 240,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=7)", name, used, iw, ih))
		else
			M.projectilesMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing projectile sprite %s", name))
		end
	end

	do
		local name = "ShadowSorcererAttack2"
		local paths = {
			"src/sprites/projectile/shadowsorcererattack2.png",
			"sprites/projectile/shadowsorcererattack2.png"
		}
		local img, used = loadFirstImage(paths)

		if not img then
			print("[assets] Missing projectile sprite " .. name)
		else
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 32
			local frameH = 32
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end


					for i = 0, 2 do
						local qx = i * frameW
						local qy = 0

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

					for i = 0, 1 do
						local qx = i * frameW
						local qy = 32

						table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
						table.insert(bounds, trimBounds(qx, qy))
					end

			M.projectiles[name] = {
				frames = 5,
				speed = 0.1,
				travelSpeed = 240,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=5)", name, used, iw, ih))
		end
	end


		loadProjectile("WarlordAttackEffect", {
			"src/sprites/projectile/warlordattack.png",
			"sprites/projectile/warlordattack.png"
		}, 4, 0.08, {
			dmgMul = 0,
			travelSpeed = 0
		})

	do
		local name = "ElfKnightSword"
		local paths = {
			"src/sprites/projectile/elfknightsword.png",
			"sprites/projectile/elfknightsword.png"
		}
		local img, used = loadFirstImage(paths)

		if img then
			img:setFilter("nearest", "nearest")

			local iw = img:getWidth()
			local ih = img:getHeight()
			local frameW = 32
			local frameH = 32
			local quads = {}
			local bounds = {}
			local dataOk, imageData = pcall(love.image.newImageData, used)

			if not dataOk then
				imageData = nil
			end

			local function trimBounds(x, y)
				if not imageData then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				local minX = frameW
				local minY = frameH
				local maxX = -1
				local maxY = -1

				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(x + dx, y + dy)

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

				if maxX < minX or maxY < minY then
					return {
						x = 0,
						y = 0,
						w = frameW,
						h = frameH
					}
				end

				return {
					x = minX,
					y = minY,
					w = maxX - minX + 1,
					h = maxY - minY + 1
				}
			end

			for row = 0, 1 do
				for col = 0, 3 do
					local qx = col * frameW
					local qy = row * frameH

					table.insert(quads, love.graphics.newQuad(qx, qy, frameW, frameH, iw, ih))
					table.insert(bounds, trimBounds(qx, qy))
				end
			end

			M.projectiles[name] = {
				frames = 8,
				speed = 0.12,
				travelSpeed = 80,
				dmgMul = 1,
				image = img,
				imageData = imageData,
				frameW = frameW,
				frameH = frameH,
				quads = quads,
				bounds = bounds
			}
			M.projectilesMeta[name] = {
				found = true,
				used = used,
				iw = iw,
				ih = ih,
				frameW = frameW,
				frameH = frameH
			}

			print(string.format("[assets] Loaded projectile %s from %s (%dx%d, frames=8)", name, used, iw, ih))
		else
			M.projectilesMeta[name] = {
				found = false,
				tried = paths,
				used = used
			}

			print(string.format("[assets] Missing projectile sprite %s (tried like %s)", name, used))
		end
	end


		loadProjectile("DarklordSpell", {
			"src/sprites/projectile/darklordspell.png",
			"sprites/projectile/darklordspell.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("DarkOrbCrash", {
			"src/sprites/projectile/darklordspell.png",
			"sprites/projectile/darklordspell.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("StormBlade", {
			"src/sprites/projectile/stormblade.png",
			"sprites/projectile/stormblade.png"
		}, 4, 0.12, {
			dmgMul = 1.3,
			travelSpeed = 110
		})
		loadProjectile("BladeWave", {
			"src/sprites/projectile/bladewave.png",
			"sprites/projectile/bladewave.png"
		}, 4, 0.14, {
			dmgMul = 1,
			travelSpeed = 200
		})
		loadProjectile("BladeWaveFrankenstein", {
			"src/sprites/projectile/bladewavefrankenstein.png",
			"sprites/projectile/bladewavefrankenstein.png"
		}, 4, 0.14, {
			dmgMul = 1,
			travelSpeed = 200
		})
		loadProjectile("PiercingThrustProjectile", {
			"src/sprites/projectile/PiercingThrustProjectile.png",
			"sprites/projectile/PiercingThrustProjectile.png"
		}, 4, 0.08, {
			dmgMul = 1.2,
			travelSpeed = 150
		})
		loadProjectile("DownStrikeGround", {
			"src/sprites/projectile/DownStrikeprojectile.png",
			"sprites/projectile/DownStrikeprojectile.png"
		}, 3, 0.1, {
			dmgMul = 1,
			travelSpeed = 0
		})
		loadProjectile("GlacialShatter", {
			"src/sprites/units/PrinceMan/03Rare/03RarePrinceMan_02_01Projectile.png"
		}, 12, 0.14, {
			dmgMul = 0.8,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("FrostSpike", {
			"src/sprites/units/PrinceMan/03Rare/02RarePrinceMan_02Projectile.png"
		}, 12, 0.14, {
			dmgMul = 1.1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("EarthCrushProjectile", {
			"src/sprites/projectile/EarthCrushProjectile.png",
			"sprites/projectile/EarthCrushProjectile.png"
		}, 6, 0.08, {
			dmgMul = 1.6,
			travelSpeed = 0
		})
		loadProjectile("HumanArrow3", {
			"src/sprites/projectile/humanarrow3.png",
			"sprites/projectile/humanarrow3.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("ElfArrow", {
			"src/sprites/projectile/elfarrow.png",
			"sprites/projectile/elfarrow.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("ElfArrowShackle", {
			"src/sprites/projectile/elfarrowShackle.png",
			"sprites/projectile/elfarrowShackle.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("RangerBullet", {
			"src/sprites/projectile/bullet.png",
			"sprites/projectile/bullet.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 300
		})
		loadProjectile("ConcussionBomb", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_02_01Skill.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ConcussionBombExplosion", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_02_01Skill.png"
		}, 6, 0.1, {
			rowY = 16,
			animation = "explode",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("TimedKeg", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_02Skill.png"
		}, 8, 0.1, {
			rowY = 0,
			animation = "idle",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("TimedKegExplosion", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_02Skill.png"
		}, 6, 0.1, {
			rowY = 16,
			animation = "explode",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("GrenadierBomb", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_02Projectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("GrenadierExplosion", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_02Projectile.png"
		}, 6, 0.1, {
			rowY = 16,
			animation = "explode",
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ArtilleristProjectile", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_01Projectile.png"
		}, 1, 0.1, {
			dmgMul = 1,
			frameH = 16,
			frameW = 16,
			travelSpeed = 250
		})
		loadProjectile("PlainsHorse", {
			"src/sprites/units/HorseMan/03Rare/horse.png"
		}, 6, 0.09, {
			rowY = 0,
			animation = "walk",
			dmgMul = 1,
			travelSpeed = 120,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("TripleTide", {
			"src/sprites/units/Mage/03Rare/03RareMage_01_01Skill.png"
		}, 9, 0.12, {
			rowY = 0,
			dmgMul = 1,
			travelSpeed = 90,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("CleansingWave", {
			"src/sprites/units/Mage/03Rare/02RareMage_01Skill.png"
		}, 9, 0.12, {
			rowY = 0,
			dmgMul = 1,
			travelSpeed = 90,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("OracleProjectile", {
			"src/sprites/units/Mage/05Prism/03PrismMage_01_01Projectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("OracleProjectileGone", {
			"src/sprites/units/Mage/05Prism/03PrismMage_01_01Projectile.png"
		}, 3, 0.1, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("DivinerProjectile", {
			"src/sprites/units/Mage/05Prism/02PrismMage_01Projectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("DivinerProjectileGone", {
			"src/sprites/units/Mage/05Prism/02PrismMage_01Projectile.png"
		}, 4, 0.1, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ForbiddenMageProjectile", {
			"src/sprites/units/Mage/05Prism/01PrismMageProjectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ForbiddenMageProjectileGone", {
			"src/sprites/units/Mage/05Prism/01PrismMageProjectile.png"
		}, 3, 0.1, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("WarlockProjectile", {
			"src/sprites/units/Mage/04Legend/03LegendMage_02_01Projectile.png"
		}, 3, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("WarlockProjectileGone", {
			"src/sprites/units/Mage/04Legend/03LegendMage_02_01Projectile.png"
		}, 2, 0.1, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("ArchmageProjectile", {
			"src/sprites/units/Mage/04Legend/03LegendMage_01_01Projectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ArchmageProjectileGone", {
			"src/sprites/units/Mage/04Legend/03LegendMage_01_01Projectile.png"
		}, 3, 0.1, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("DarkMageProjectile", {
			"src/sprites/units/Mage/04Legend/02LegendMage_02Projectile.png"
		}, 2, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("AbyssMageProjectile", {
			"src/sprites/units/Mage/04Legend/02LegendMage_01Projectile.png"
		}, 3, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("AbyssMageProjectileGone", {
			"src/sprites/units/Mage/04Legend/02LegendMage_01Projectile.png"
		}, 2, 0.1, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("BoneMageProjectile", {
			"src/sprites/units/Mage/04Legend/01LegendMageProjectile.png"
		}, 4, 0.1, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 180,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("BoneMageProjectileGone", {
			"src/sprites/units/Mage/04Legend/01LegendMageProjectile.png"
		}, 2, 0.1, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("FlamecallerProjectile", {
			"src/sprites/units/Mage/03Rare/02RareMage_02Projectile.png"
		}, 4, 0.08, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 240,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("FlamecallerProjectileGone", {
			"src/sprites/units/Mage/03Rare/02RareMage_02Projectile.png"
		}, 4, 0.08, {
			rowY = 32,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		loadProjectile("UndineProjectile", {
			"src/sprites/units/Mage/03Rare/03RareMage_01_01Projectile.png"
		}, 2, 0.08, {
			rowY = 0,
			dmgMul = 1,
			travelSpeed = 240,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("CrystalMageProjectile", {
			"src/sprites/units/Mage/03Rare/02RareMage_01Projectile.png"
		}, 2, 0.08, {
			rowY = 0,
			dmgMul = 1,
			travelSpeed = 240,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("ArcanistProjectile", {
			"src/sprites/units/Mage/03Rare/01RareMageProjectile.png"
		}, 5, 0.08, {
			rowY = 0,
			dmgMul = 1,
			travelSpeed = 240,
			preciseAlphaCollision = true,
			frameH = 32,
			frameW = 32
		})
		require("src.ui.effects").lich_bolt.register(M.projectiles, M.projectilesMeta)
		require("src.ui.effects").lich_bolt.register(M.projectiles, M.projectilesMeta, nil, "LichLord")
		loadProjectile("CannoneerProjectile", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_01_01Projectile.png"
		}, 4, 0.08, {
			rowY = 0,
			animation = "idle",
			dmgMul = 1,
			travelSpeed = 250,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("CannoneerProjectileGone", {
			"src/sprites/units/ArcherMan/03Rare/03RareArcherMan_01_01Projectile.png"
		}, 5, 0.08, {
			rowY = 16,
			animation = "gone",
			dmgMul = 1,
			travelSpeed = 0,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})
		loadProjectile("SuppressiveRoundProjectile", {
			"src/sprites/units/ArcherMan/03Rare/02RareArcherMan_01Skill.png"
		}, 1, 0.1, {
			dmgMul = 1,
			frameH = 16,
			frameW = 16,
			travelSpeed = 250
		})
		loadProjectile("TwinBolt", {
			"src/sprites/projectile/humanarrowmultishot.png",
			"sprites/projectile/humanarrowmultishot.png"
		}, 2, 0.1, {
			dmgMul = 0.8,
			travelSpeed = 240
		})
		loadProjectile("TripleShot", {
			"src/sprites/projectile/humanarrowtripleshot3.png",
			"sprites/projectile/humanarrowtripleshot3.png"
		}, 2, 0.1, {
			dmgMul = 1,
			travelSpeed = 240
		})
		loadProjectile("PrecisionShot", {
			"src/sprites/projectile/humanarrowprecisionshot.png",
			"sprites/projectile/humanarrowprecisionshot.png"
		}, 2, 0.1, {
			dmgMul = 1.8,
			travelSpeed = 260
		})
		loadProjectile("Headshot", {
			"src/sprites/projectile/humanarrowheadshot.png",
			"sprites/projectile/humanarrowheadshot.png"
		}, 2, 0.1, {
			dmgMul = 2,
			travelSpeed = 280
		})
		loadProjectile("HealerProjectile", {
			"src/sprites/projectile/healerprojectile.png",
			"sprites/projectile/healerprojectile.png"
		}, 5, 0.1, {
			dmgMul = 1,
			travelSpeed = 120
		})
		loadProjectile("LizardShamanProjectile", {
			"src/sprites/enemy/Lizard/LizardShamanprojectile.png",
			"sprites/enemy/Lizard/LizardShamanprojectile.png"
		}, 6, 0.08, {
			dmgMul = 1,
			travelSpeed = 220
		})
		loadProjectile("DragonkinShamanProjectile", {
			"src/sprites/enemy/Lizard/boss/DragonkinShamanprojectile.png",
			"sprites/enemy/Lizard/boss/DragonkinShamanprojectile.png"
		}, 9, 0.08, {
			dmgMul = 1,
			travelSpeed = 225
		})
		loadProjectile("RazorscaleElderProjectile", {
			"src/sprites/enemy/Lizard/boss/03RazorscaleElderProjectile.png",
			"sprites/enemy/Lizard/boss/03RazorscaleElderProjectile.png"
		}, 4, 0.08, {
			dmgMul = 1,
			travelSpeed = 230,
			preciseAlphaCollision = true,
			frameH = 16,
			frameW = 16
		})

		local anims1 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("MiniHorseMan03_hp03", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png"
		}, 32, 32, anims1)
		loadUnitSprite("엘프기병", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png"
		}, 32, 32, anims1)
		loadUnitSprite("엘프기병 (Elf Cavalry)", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_hp03.png"
		}, 32, 32, anims1)
		loadUnitSprite("엘프 중기병", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_02_01.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			fly = {
				speed = 0.12,
				frames = 4,
				loop = true,
				row = 3
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 6,
				loop = false,
				row = 7
			}
		})
		loadUnitSprite("무법 기병", {
			"src/sprites/units/HorseMan/01Normal/03MiniHorseMan_02_01.png",
			"sprites/units/HorseMan/01Normal/03MiniHorseMan_02_01.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("해골 중기병", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_02_02.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_02_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 9,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 9,
				loop = false,
				row = 6
			}
		})
		loadUnitSprite("워베어", {
			"src/sprites/units/MiniHorseMan/03MiniHorseMan_01_02.png",
			"sprites/units/MiniHorseMan/03MiniHorseMan_01_02.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		})

		local anims2 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.08,
				frames = 7,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.15,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("MiniPanther", {
			"src/sprites/units/Summons/MiniPanther.png",
			"sprites/units/Summons/MiniPanther.png"
		}, 40, 32, anims2)
		loadUnitSprite("흑표범 (Black Panther)", {
			"src/sprites/units/Summons/MiniPanther.png",
			"sprites/units/Summons/MiniPanther.png"
		}, 40, 32, anims2)
		loadUnitSprite("DecoyDummy", {
			"src/sprites/units/Summons/Dummy.png",
			"sprites/units/Summons/Dummy.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			}
		})
		loadUnitSprite("GuardianGolem", {
			"src/sprites/units/Summons/OvergrownGolem.png",
			"sprites/units/Summons/OvergrownGolem.png"
		}, 32, 32, {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 8,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 4,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.12,
				frames = 5,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 7,
				loop = false,
				row = 7
			}
		})

		local anims3 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 4,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 4
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 5
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 6
			}
		}
		local anims4 = {
			"src/sprites/units/Summons/Boar.png",
			"sprites/units/Summons/Boar.png"
		}

		loadUnitSprite("Boar", anims4, 32, 32, anims3)
		loadUnitSprite("멧돼지 (Boar.png)", anims4, 32, 32, anims3)

		local anims5 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 6,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack2 = {
				speed = 0.08,
				frames = 6,
				loop = false,
				row = 4
			},
			attack = {
				speed = 0.08,
				frames = 5,
				loop = false,
				row = 5
			},
			attack3 = {
				speed = 0.06,
				frames = 10,
				loop = false,
				row = 6
			},
			hit = {
				speed = 0.12,
				frames = 2,
				loop = false,
				row = 7
			},
			death = {
				speed = 0.15,
				frames = 4,
				loop = false,
				row = 8
			}
		}
		local anims6 = {
			"src/sprites/units/Summons/Bear.png",
			"sprites/units/Summons/Bear.png"
		}

		loadUnitSprite("Bear", anims6, 32, 32, anims5)
		loadUnitSprite("곰 (Bear)", anims6, 32, 32, anims5)

		local anims7 = {
			idle = {
				speed = 0.15,
				frames = 4,
				loop = true,
				row = 1
			},
			walk = {
				speed = 0.1,
				frames = 8,
				loop = true,
				row = 2
			},
			jump = {
				speed = 0.12,
				frames = 3,
				loop = false,
				row = 3
			},
			attack = {
				speed = 0.06,
				frames = 10,
				loop = false,
				row = 4
			},
			attack2 = {
				speed = 0.06,
				frames = 17,
				loop = false,
				row = 5
			},
			hit = {
				speed = 0.15,
				frames = 2,
				loop = false,
				row = 6
			},
			death = {
				speed = 0.15,
				frames = 5,
				loop = false,
				row = 7
			}
		}

		loadUnitSprite("MiniColossus", {
			"src/sprites/units/Summons/MiniColossus.png",
			"sprites/units/Summons/MiniColossus.png"
		}, 40, 32, anims7)
		loadUnitSprite("거신 (Colossus)", {
			"src/sprites/units/Summons/MiniColossus.png",
			"sprites/units/Summons/MiniColossus.png"
		}, 40, 32, anims7)
		loadProjectile("ExplosionEffect", {
			"src/sprites/projectile/explosioneffect2.png",
			"sprites/projectile/explosioneffect2.png"
		}, 13, 0.045, {})

	M.audio = {}
	M.audioBaseGain = {}
	M.audioCueOffset = {
		gunAttack = 0.08
	}

		local volumeTable = {
			paperHover = 3.9,
			_default = 1.3,
			gunAttack = 1.3,
			absorbLand = 1,
			unitAbsorption = 0.7,
			waveBoss = 1,
			waveJudgement = 1,
			witchTorchBurn = 1,
			witchTorchRub = 1,
			magicLampSnap = 1,
			magicLampRise = 1,
			blastBurst = 1,
			blastPick = 1,
			blastPress = 1,
			unitClassUp = 0.55,
			stoneSlotMod = 1.5,
			stage6Crack = 1.2,
			battleDefeat = 0.3,
			battleVictory = 0.4,
			bigGrenadeExplosion = 0.5,
			grenadeExplosion = 0.55,
			eclipseSnipeShot = 1,
			eclipseSnipeCharge = 1,
			silverSnipeShot = 1,
			silverSnipeCharge = 1,
			canonAttack = 0.45,
			slashAttackArcher1 = 1.3,
			hitMetalFlesh = 0.7,
			slashAttackSword1 = 1.3,
			statUp = 1.3,
			holyRay = 0.4,
			unitLift = 2.6,
			unitHover = 1.6,
			unitEntering = 0.8,
			winprism = 1.3,
			winlegend = 1.3,
			winrare = 1.3,
			win = 1.2,
			stamp = 1,
			copycap = 1,
			reelStop = 1.3,
			rolling = 0.9,
			leverSound = 1.1,
			battleStart = 0.6,
			woodDropUp = 1.3,
			woodDrop = 1.3,
			buttonClick = 2.5,
			buttonHover = 2.5
		}
		local gainTable = {
			paperHover = 3,
			_default = 1,
			buttonHover = 3,
			gunAttack = 1.15,
			slashAttackArcher1 = 1,
			hitMetalFlesh = 1,
			slashAttackSword1 = 1,
			statUp = 1,
			holyRay = 1,
			unitLift = 3.6,
			unitHover = 1.5,
			unitEntering = 1.1,
			winprism = 1,
			winlegend = 1,
			winrare = 1,
			win = 0.85,
			stamp = 1,
			copycap = 1,
			reelStop = 1.45,
			rolling = 1.65,
			leverSound = 1.5,
			battleStart = 1,
			woodDropUp = 1,
			woodDrop = 1,
			buttonClick = 3,
			stoneSlotMod = 1.5
		}
	local function applyGainInPlace(data, gain)
		if not data or not gain or gain == 1 then
			return data
		end

		local sampleCount = data:getSampleCount()
		local channels = data:getChannelCount()

		for i = 0, sampleCount - 1 do
			if i % 16384 == 0 then
				callProgress()
			end

			for ch = 1, channels do
				data:setSample(i, ch, math.max(-1, math.min(1, data:getSample(i, ch) * gain)))
			end
		end

		return data
	end

	local function trimSoundData(data, seconds)
		if not data or not seconds then
			return data
		end

		local rate = data:getSampleRate()
		local channels = data:getChannelCount()
		local bitDepth = data:getBitDepth()
		local maxCount = math.max(1, math.floor(rate * seconds))

		if data:getSampleCount() <= maxCount then
			return data
		end

		local trimmed = love.sound.newSoundData(maxCount, rate, bitDepth, channels)

		for i = 0, maxCount - 1 do
			if i % 16384 == 0 then
				callProgress()
			end

			for ch = 1, channels do
				trimmed:setSample(i, ch, data:getSample(i, ch))
			end
		end

		return trimmed
	end

	local function loadSoundSource(path, gain)
		callProgress()

		if love.sound and love.sound.newSoundData then
			local ok, data = pcall(love.sound.newSoundData, path)

			callProgress()

			if ok and data then
				applyGainInPlace(data, gain)

				local ok2, source = pcall(love.audio.newSource, data, "static")

				callProgress()

				if ok2 and source then
					return source
				end
			end
		end

		local ok, source = pcall(love.audio.newSource, path, "static")

		callProgress()

		if ok and source then
			return source
		end

		return nil
	end

	local function loadSoundTrimmed(path, gain, trimSecs)
		callProgress()

		if love.sound and love.sound.newSoundData then
			local ok, data = pcall(love.sound.newSoundData, path)

			callProgress()

			if ok and data then
				data = trimSoundData(data, trimSecs)

				applyGainInPlace(data, gain)

				local ok2, source = pcall(love.audio.newSource, data, "static")

				callProgress()

				if ok2 and source then
					return source
				end
			end
		end

		local ok, source = pcall(love.audio.newSource, path, "static")

		callProgress()

		if ok and source then
			return source
		end

		return nil
	end

	local function applyBaseGain(name, source)
		if not source or not source.setVolume then
			return
		end

		local gain = volumeTable[name]

		if gain == nil then
			gain = volumeTable._default or 1
		end

		M.audioBaseGain[name] = gain

		source:setVolume(gain)
	end

	local function loadAudioCue(name, path, fallbackPath)
		local gain = gainTable[name]

		if gain == nil then
			gain = gainTable._default or 1
		end

		local source = loadSoundSource(path, gain)

		if not source and fallbackPath then
			source = loadSoundSource(fallbackPath, gain)

			if source then
				path = fallbackPath
			end
		end

		if not source then
			print("[assets] Failed to load audio " .. name)
		else
			M.audio[name] = source

			applyBaseGain(name, source)

			print("[assets] Loaded audio " .. name .. " from " .. path)
		end
	end

	local function loadAudioCueTrimmed(name, path, fallbackPath, trimSecs)
		local gain = gainTable[name]

		if gain == nil then
			gain = gainTable._default or 1
		end

		local source = loadSoundTrimmed(path, gain, trimSecs)

		if not source and fallbackPath then
			source = loadSoundTrimmed(fallbackPath, gain, trimSecs)

			if source then
				path = fallbackPath
			end
		end

		if not source then
			print("[assets] Failed to load audio " .. name)
		else
			M.audio[name] = source

			applyBaseGain(name, source)

			print("[assets] Loaded audio " .. name .. " from " .. path)
		end
	end

		loadAudioCue("paperHover", "src/audio/ui/paperhover.wav", "audio/ui/paperhover.wav")
		loadAudioCue("buttonHover", "src/audio/ui/buttonhover1.wav", "audio/ui/buttonhover1.wav")
		loadAudioCue("buttonClick", "src/audio/ui/buttonclick1.wav", "audio/ui/buttonclick1.wav")
		loadAudioCue("woodDrop", "src/audio/ui/wooddrop.wav", "audio/ui/wooddrop.wav")
		loadAudioCueTrimmed("woodDropUp", "src/audio/ui/wooddrop.wav", "audio/ui/wooddrop.wav", 0.3)
		loadAudioCue("risingHeavyHit", "src/audio/ui/risingheavyhit.wav", "audio/ui/risingheavyhit.wav")
		loadAudioCue("battleStart", "src/audio/ui/battlestart.mp3", "audio/ui/battlestart.mp3")
		loadAudioCue("leverSound", "src/audio/slotmachine/leversound.wav", "audio/slotmachine/leversound.wav")
		loadAudioCue("blastPress", "src/audio/slotmachine/blastpress.wav", "audio/slotmachine/blastpress.wav")
		loadAudioCue("blastPick", "src/audio/slotmachine/blastpick.wav", "audio/slotmachine/blastpick.wav")
		loadAudioCue("blastBurst", "src/audio/slotmachine/blastburst.wav", "audio/slotmachine/blastburst.wav")
		loadAudioCue("magicLampRise", "src/audio/slotmachine/magiclamprise.wav", "audio/slotmachine/magiclamprise.wav")
		loadAudioCue("magicLampSnap", "src/audio/slotmachine/magiclampsnap.wav", "audio/slotmachine/magiclampsnap.wav")
		loadAudioCue("waveJudgement", "src/audio/ui/wavejudgement.wav", "audio/ui/wavejudgement.wav")
		loadAudioCue("waveBoss", "src/audio/ui/waveboss.wav", "audio/ui/waveboss.wav")
		loadAudioCue("witchTorchRub", "src/audio/slotmachine/witchtorchrub.wav", "audio/slotmachine/witchtorchrub.wav")
		loadAudioCue("witchTorchBurn", "src/audio/slotmachine/witchtorchburn.wav", "audio/slotmachine/witchtorchburn.wav")
		loadAudioCue("rolling", "src/audio/slotmachine/rolling.wav", "audio/slotmachine/rolling.wav")
		loadAudioCue("rollingFast", "src/audio/slotmachine/rollingfast.wav", "audio/slotmachine/rollingfast.wav")
		loadAudioCue("reelStop", "src/audio/slotmachine/reelstop.wav", "audio/slotmachine/reelstop.wav")
		loadAudioCue("greedyTailStop", "src/audio/slotmachine/greedytailstop.wav", "audio/slotmachine/greedytailstop.wav")
		loadAudioCue("copycap", "src/audio/slotmachine/copycap.wav", "audio/slotmachine/copycap.wav")
		loadAudioCue("stamp", "src/audio/slotmachine/stamp.wav", "audio/slotmachine/stamp.wav")
		loadAudioCue("win", "src/audio/slotmachine/win.wav", "audio/slotmachine/win.wav")
		loadAudioCue("winrare", "src/audio/slotmachine/winrare.wav", "audio/slotmachine/winrare.wav")
		loadAudioCue("winlegend", "src/audio/slotmachine/winlegend.wav", "audio/slotmachine/winlegend.wav")
		loadAudioCue("winprism", "src/audio/slotmachine/winprism.wav", "audio/slotmachine/winprism.wav")
		loadAudioCue("unitEntering", "src/audio/battlefield/footstep/unitentering.wav", "audio/battlefield/footstep/unitentering.wav")
		loadAudioCue("unitHover", "src/audio/battlefield/units/unithover.wav", "audio/battlefield/units/unithover.wav")
		loadAudioCue("unitLift", "src/audio/battlefield/footstep/drop.ogg", "audio/battlefield/footstep/drop.ogg")
		loadAudioCue("holyRay", "src/audio/battlefield/units/holy.wav", "audio/battlefield/units/holy.wav")
		loadAudioCue("unitAbsorption", "src/audio/battlefield/units/unitabsorbption.wav", "audio/battlefield/units/unitabsorbption.wav")
		loadAudioCue("absorbLand", "src/audio/battlefield/units/absorbland.wav", "audio/battlefield/units/absorbland.wav")
		loadAudioCue("unitClassUp", "src/audio/battlefield/units/unitclassup.wav", "audio/battlefield/units/unitclassup.wav")
		loadAudioCue("statUp", "src/audio/battlefield/units/stateup.wav", "audio/battlefield/units/stateup.wav")
		loadAudioCue("slashAttackSword1", "src/audio/battlefield/attacks/slashattack/Slash_Attack_Sword_1.wav", "audio/battlefield/attacks/slashattack/Slash_Attack_Sword_1.wav")
		loadAudioCue("hitMetalFlesh", "src/audio/battlefield/attacks/hit/Hit_Metal_on_leather.wav", "audio/battlefield/attacks/hit/Hit_Metal_on_leather.wav")
		loadAudioCue("slashAttackArcher1", "src/audio/battlefield/attacks/slashattack/Slash_Attack_Archer_1.wav", "audio/battlefield/attacks/slashattack/Slash_Attack_Archer_1.wav")
		loadAudioCue("gunAttack", "src/audio/battlefield/attacks/slashattack/Gun_Attack.mp3", "audio/battlefield/attacks/slashattack/Gun_Attack.mp3")
		loadAudioCue("canonAttack", "src/audio/battlefield/attacks/slashattack/Canon_Attack.wav", "audio/battlefield/attacks/slashattack/Canon_Attack.wav")
		loadAudioCue("silverSnipeCharge", "src/audio/battlefield/attacks/skill/silver_snipe_charge.wav")
		loadAudioCue("silverSnipeShot", "src/audio/battlefield/attacks/skill/silver_snipe_shot.wav")
		loadAudioCue("eclipseSnipeCharge", "src/audio/battlefield/attacks/skill/eclipse_snipe_charge.wav")
		loadAudioCue("eclipseSnipeShot", "src/audio/battlefield/attacks/skill/eclipse_snipe_shot.wav")
		loadAudioCue("grenadeExplosion", "src/audio/battlefield/attacks/explosion/grenadeexplosion.wav", "audio/battlefield/attacks/explosion/grenadeexplosion.wav")
		loadAudioCue("bigGrenadeExplosion", "src/audio/battlefield/attacks/explosion/biggrenadeexplosion.wav", "audio/battlefield/attacks/explosion/biggrenadeexplosion.wav")
		loadAudioCue("battleVictory", "src/audio/battlefield/footstep/victory.wav", "audio/battlefield/footstep/victory.wav")
		loadAudioCue("battleDefeat", "src/audio/battlefield/footstep/defeat.wav", "audio/battlefield/footstep/defeat.wav")
		loadAudioCue("stage6Crack", "src/audio/battlefield/split/stage6crack.wav", "audio/battlefield/split/stage6crack.wav")
		loadAudioCue("stoneSlotMod", "src/audio/slotmachine/stoneslotmod.wav", "audio/slotmachine/stoneslotmod.wav")

	for key, path in pairs(require("src.game.stone").LOOP_SOUNDS) do
		local name = "stoneLoop_" .. key

		gainTable[name] = gainTable.stoneSlotMod
		volumeTable[name] = volumeTable.stoneSlotMod

		loadAudioCue(name, path, path:gsub("^src/", ""))
	end

	local proceduralOk, procedural = pcall(require, "src.audio.procedural_audio")

	if proceduralOk and procedural and procedural.loadProceduralAudio then
		procedural.loadProceduralAudio(M.audio)
	end

	require("src.data.asset2").applyFootReview(M.units)

	callProgress()

	progressCallback = nil

	return M
end

return M
