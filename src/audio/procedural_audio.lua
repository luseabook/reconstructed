-- src/audio/procedural_audio.lua (reconstructed from LuaJIT bytecode, stripped, GC64)
-- Procedurally synthesized audio for SlotBound: generates the win/coin tones,
-- a low "sovereign pressure" tone and the awakening-star pop entirely in code,
-- and provides pooled playback helpers for battle sounds (explosions, hits,
-- archer/gun/cannon attacks, skill sounds) with per-voice gain/pitch control.

local M = {}

M.battleSounds = {
	roar = true,
	cosmicPressure = true,
	eclipseSnipeShot = true,
	eclipseSnipeCharge = true,
	silverSnipeShot = true,
	silverSnipeCharge = true,
	bigGrenadeExplosion = true,
	grenadeExplosion = true,
	canonAttack = true,
	slashAttackArcher1 = true,
	slashAttackSword1 = true,
	hitMetalFlesh = true,
	gunAttack = true,
	stage6Crack = true
}

function M.battleVolume(settings)
	local menuSettings = settings and settings.menuSettings or {}
	local volume = menuSettings.battleSfxVolume

	if volume == nil then
		volume = menuSettings.sfxVolume
	end

	return math.max(0, math.min(1, tonumber(volume) or 1))
end

function M.setBattleGain(source, settings, gain)
	if not source or not source.setVolume then
		return
	end

	M._battleVoiceGains = M._battleVoiceGains or setmetatable({}, {
		__mode = "k"
	})
	M._battleVoiceGains[source] = gain

	source:setVolume(M.battleVolume(settings) * gain)
end

function M.applyVolumes(state, settings, kind)
	local sfxVolume = math.max(0, math.min(1, tonumber((settings and settings.menuSettings or {}).sfxVolume) or 1))
	local battleVolume = M.battleVolume(settings)

	for name, source in pairs(state and state.audio or {}) do
		local isBattle = M.battleSounds[name] == true

		if source.setVolume and (kind == nil or kind == "battle" and isBattle or kind == "sfx" and not isBattle) then
			source:setVolume((isBattle and battleVolume or sfxVolume) * (state.audioBaseGain and state.audioBaseGain[name] or 1))
		end
	end

	if kind ~= "sfx" then
		for source, gain in pairs(M._battleVoiceGains or {}) do
			source:setVolume(battleVolume * gain)
		end
	end
end

-- Short high metallic burst (3200/4800 Hz + noise, 0.12 s); its result is
-- stored in state.coinClink by loadProceduralAudio (verified by behavior
-- test against the original bytecode).
local function makeCoinTone()
	local rate = 44100
	local frames = math.floor(0.12 * rate)
	local data = love.sound.newSoundData(frames, rate, 16, 1)

	for i = 0, frames - 1 do
		local t = i / rate

		data:setSample(i, math.exp(-45 * t) * (0.6 * math.sin(2 * math.pi * 3200 * t) + 0.4 * math.sin(2 * math.pi * 4800 * t) + (math.random() * 2 - 1) * 0.08))
	end

	local ok, source = pcall(love.audio.newSource, data, "static")

	if ok and source then
		return source
	end

	return nil
end

-- Two-note chime (523 Hz, then 659/1318 Hz partials, 0.35 s); its result
-- is stored in state.custom_win by loadProceduralAudio.
local function makeWinTone()
	local rate = 44100
	local frames = math.floor(0.35 * rate)
	local data = love.sound.newSoundData(frames, rate, 16, 1)

	for i = 0, frames - 1 do
		local t = i / rate
		local sample = 0

		if t >= 0.08 then
			local lt = t - 0.08

			sample = math.exp(-14 * lt) * (0.85 * math.sin(2 * math.pi * 659 * lt) + 0.15 * math.sin(2 * math.pi * 1318 * lt))
		else
			sample = math.exp(-22 * t) * math.sin(2 * math.pi * 523 * t)
		end

		data:setSample(i, sample * 0.65)
	end

	local ok, source = pcall(love.audio.newSource, data, "static")

	if ok and source then
		return source
	end

	return nil
end

function M.createSovereignPressureTone()
	if not love or not love.sound or not love.audio then
		return nil
	end

	local ok, source = pcall(function ()
		local rate = 22050
		local duration = 1.15
		local frames = math.floor(rate * duration)
		local data = love.sound.newSoundData(frames, rate, 16, 1)

		for i = 0, frames - 1 do
			local t = i / rate
			local fadeIn = math.min(1, t / 0.025)
			local smoothIn = fadeIn * fadeIn * (3 - 2 * fadeIn)
			local fadeOut = math.min(1, (duration - t) / 0.2)
			local smoothOut = fadeOut * fadeOut * (3 - 2 * fadeOut)
			local phase = 2 * math.pi * (52 * t + 3.36 * (1 - math.exp(-t / 0.12)))

			data:setSample(i, (0.55 * math.sin(phase) + 0.22 * math.sin(phase * 2) + 0.1 * math.sin(phase * 3) + 0.1 * math.sin(2 * math.pi * 208 * t) * math.exp(-t * 4)) * smoothIn * smoothOut * math.exp(-t * 2.3) * 0.65)
		end

		return love.audio.newSource(data, "static")
	end)

	return ok and source or nil
end

M.AWAKEN_STAR_POP = 0.68

function M.awakeningStarData()
	if not love or not love.sound or not love.sound.newSoundData then
		return nil
	end

	local rate = 44100
	local duration = 2.45
	local pop = M.AWAKEN_STAR_POP
	local totalFrames = math.floor(rate * duration)
	local buffer = {}

	for i = 1, totalFrames do
		buffer[i] = 0
	end

	local sin = math.sin
	local exp = math.exp
	local twoPi = math.pi * 2

	local function addTone(startTime, freq, amp, decay, attack)
		local startSample = math.floor(startTime * rate)
		local endSample = math.min(totalFrames - 1, startSample + math.floor(math.log(amp / 0.0001) / decay * rate))

		attack = attack or 0.003

		for i = math.max(0, startSample), endSample do
			local lt = (i - startSample) / rate
			local env = amp * exp(-decay * lt)

			if lt < attack then
				env = env * lt / attack
			end

			buffer[i + 1] = buffer[i + 1] + env * sin(twoPi * freq * lt)
		end
	end

	local function addHarmonics(startTime, freq, amp, decay)
		addTone(startTime, freq * 1.0009, amp * 0.7, decay)
		addTone(startTime, freq * 0.9991, amp * 0.3, decay)
		addTone(startTime, freq * 2, amp * 0.28, decay * 1.5)
		addTone(startTime, freq * 2.76, amp * 0.18, decay * 2.2)
		addTone(startTime, freq * 4.07, amp * 0.09, decay * 3.4)
		addTone(startTime, freq * 5.4, amp * 0.04, decay * 4.8)
	end

	-- Filtered-noise sweep under the pop. filterA/filterB are the two
	-- coupled state variables of the resonant noise filter in the listing.
	local seed = 90731
	local filterA = 0
	local filterB = 0
	local sweepStart = 0.02
	local sweepEnd = pop - 0.015

	for i = math.floor(sweepStart * rate), math.floor(sweepEnd * rate) do
		local t = i / rate
		local u = (t - sweepStart) / (sweepEnd - sweepStart)

		seed = seed * 16807 % 2147483647

		local increment = 2 * sin(math.pi * (650 * 8.615384615384615 ^ u) / rate)

		filterA = filterA + increment * filterB
		filterB = filterB + increment * (seed / 1073741823.5 - 1 - filterA - 0.9 * filterB)

		local envelope = u ^ 1.5 * (0.65 + 0.35 * math.cos(2 * (math.max(0, (t - 0.04) / (pop - 0.04)) ^ 1.25 * 1.6 * twoPi + t * 2))) * math.min(1, (1 - u) * 18)

		buffer[i + 1] = buffer[i + 1] + filterB * envelope * 0.32
	end

	-- Rising chirp.
	local chirpPhase = 0
	local chirpStart = math.floor(0.08 * rate)
	local chirpEnd = math.floor(sweepEnd * rate)

	for i = chirpStart, chirpEnd do
		local u = (i - chirpStart) / (chirpEnd - chirpStart)

		chirpPhase = chirpPhase + twoPi * (330 * 2.9932424242424243 ^ (u ^ 1.6) * (1 + 0.004 * sin(twoPi * 6 * i / rate))) / rate
		buffer[i + 1] = buffer[i + 1] + 0.05 * u ^ 2 * math.min(1, (1 - u) * 20) * (sin(chirpPhase) + 0.6 * sin(chirpPhase * 1.5))
	end

	-- Noise burst tail at the pop point.
	local tailStart = math.floor(pop * rate)
	local prevWhite = 0
	local tailPhase = 0

	for i = tailStart, math.min(totalFrames - 1, tailStart + math.floor(0.16 * rate)) do
		local lt = (i - tailStart) / rate

		seed = seed * 16807 % 2147483647

		local white = seed / 1073741823.5 - 1
		local burst = (white - prevWhite) * 0.5 * exp(-700 * lt)

		prevWhite = white
		tailPhase = tailPhase + twoPi * (70 + 150 * exp(-28 * lt)) / rate
		buffer[i + 1] = buffer[i + 1] + burst + 0.42 * exp(-24 * lt) * math.min(1, lt / 0.002) * sin(tailPhase)
	end

	addHarmonics(pop, 987.77, 0.55, 9)
	addHarmonics(pop + 0.06, 1318.51, 1, 2.6)

	for _, freq in ipairs({ 1661.22, 1975.53, 2637.02 }) do
		addTone(pop + 0.06, freq, 0.07, 1.7, 0.12)
	end

	local sparkleFreqs = { 2637.02, 3951.07, 3322.44 }

	for rep = 0, 1 do
		for idx, freq in ipairs(sparkleFreqs) do
			local start = pop + 0.14 + (idx - 1) * 0.21 + rep * 0.95 + 0.03
			local amp = (0.17 - idx * 0.02) * (rep == 0 and 1 or 0.38)

			addTone(start, freq, amp, 18, 0.002)
			addTone(start, freq * 2, amp * 0.22, 30, 0.002)
		end
	end

	local peak = 0

	for i = 1, totalFrames do
		peak = math.max(peak, math.abs(buffer[i]))
	end

	local scale = peak > 0 and 0.62 / peak or 0
	local fadeSamples = math.floor(0.08 * rate)
	local data = love.sound.newSoundData(totalFrames, rate, 16, 1)

	for i = 0, totalFrames - 1 do
		local value = buffer[i + 1] * scale

		if i > totalFrames - fadeSamples then
			value = value * (totalFrames - i) / fadeSamples
		end

		data:setSample(i, value)
	end

	return data
end

function M.playVanguardDrum(settings)
	if not love or not love.audio then
		return
	end

	if M.battleVolume(settings) <= 0 then
		return
	end

	if not M._vanguardDrum then
		M._vanguardDrum = love.audio.newSource("src/audio/battlefield/items/Vanguard Drum.wav", "static")
		M._vanguardDrum:setLooping(false)
	end

	M._vanguardDrum:stop()
	M.setBattleGain(M._vanguardDrum, settings, 0.8)
	M._vanguardDrum:play()
end

function M.playWatchtowerCollapse(settings)
	if not love or not love.audio then
		return
	end

	if M.battleVolume(settings) <= 0 then
		return
	end

	if not M._watchtowerCollapse then
		M._watchtowerCollapse = love.audio.newSource("src/audio/battlefield/items/watchtower.wav", "static")
		M._watchtowerCollapse:setLooping(false)
	end

	M._watchtowerCollapse:stop()
	M.setBattleGain(M._watchtowerCollapse, settings, 0.85)
	M._watchtowerCollapse:play()
end

function M.playShortExplosion(settings)
	if not love or not love.audio then
		return
	end

	if M.battleVolume(settings) <= 0 then
		return
	end

	M._shortExplosionPool = M._shortExplosionPool or {}
	M._shortExplosionRandom = M._shortExplosionRandom or love.math.newRandomGenerator()

	local pool = M._shortExplosionPool
	local chosen = nil

	for _, voice in ipairs(pool) do
		if not voice:isPlaying() then
			chosen = voice

			break
		end
	end

	if not chosen then
		if #pool < 8 then
			chosen = pool[1] and pool[1]:clone() or love.audio.newSource("src/audio/battlefield/attacks/explosion/shortexplosion.wav", "static")
			chosen:setLooping(false)
			pool[#pool + 1] = chosen
		else
			chosen = table.remove(pool, 1)
			chosen:stop()
			pool[#pool + 1] = chosen
		end
	end

	chosen:setPitch(0.92 + M._shortExplosionRandom:random() * 0.16)
	M.setBattleGain(chosen, settings, 0.8 * (0.92 + M._shortExplosionRandom:random() * 0.16))
	chosen:play()
end

-- Shared pooled battle-sound player: keeps up to 16 clones per sound name,
-- steals the least-recently-started voice when the pool is full, and
-- randomizes pitch/gain per play (explosions get a tighter pitch rule).
local function playBattleSound(state, settings, name)
	local source = state and state.audio and state.audio[name]

	if not source then
		return false
	end

	if M.battleVolume(settings) <= 0 then
		return false
	end

	M._battleSoundPools = M._battleSoundPools or {}

	local entry = M._battleSoundPools[name]

	if not entry or entry.source ~= source then
		entry = {
			serial = 0,
			source = source,
			pool = { source },
			started = {}
		}
		M._battleSoundPools[name] = entry
	end

	M._battleSoundRandom = M._battleSoundRandom or love.math.newRandomGenerator()

	local pool = entry.pool
	local started = entry.started
	local chosen = nil
	local playingCount = 0

	for _, voice in ipairs(pool) do
		if voice:isPlaying() then
			playingCount = playingCount + 1
		elseif not chosen then
			chosen = voice
		end
	end

	if not chosen then
		if #pool >= 16 or not source.clone then
			local oldest = 1

			for i = 2, #pool do
				if (started[i] or 0) < (started[oldest] or 0) then
					oldest = i
				end
			end

			chosen = pool[oldest]
			chosen:stop()
			playingCount = playingCount - 1
		else
			chosen = source:clone()
			pool[#pool + 1] = chosen
		end
	end

	local rng = M._battleSoundRandom
	local pitch

	if name ~= "canonAttack" and name ~= "grenadeExplosion" and name ~= "bigGrenadeExplosion" then
		pitch = 1 + (rng:random() + rng:random() - 1) * 0.03
	else
		pitch = 0.98 + rng:random() * 0.04

		if entry.lastPitch and math.abs(pitch - entry.lastPitch) < 0.006 then
			pitch = entry.lastPitch + (entry.lastPitch >= 1 and -0.006 or 0.006)
		end

		entry.lastPitch = pitch
	end

	local gainRand = 1 + (rng:random() + rng:random() - 1) * 0.06
	local gainAtten = 1 / math.sqrt(1 + playingCount * 0.25)
	local baseGain = state.audioBaseGain and state.audioBaseGain[name] or 1

	chosen:setPitch(pitch)
	M.setBattleGain(chosen, settings, baseGain * gainRand * gainAtten)

	if state.audioCueOffset and state.audioCueOffset[name] and chosen.seek then
		chosen:seek(state.audioCueOffset[name], "seconds")
	end

	chosen:play()
	entry.serial = entry.serial + 1

	for i, voice in ipairs(pool) do
		if voice == chosen then
			started[i] = entry.serial

			break
		end
	end

	return true, chosen
end

function M.playGunAttack(state, settings)
	return playBattleSound(state, settings, "gunAttack")
end

function M.playCannonAttack(state, settings)
	return playBattleSound(state, settings, "canonAttack")
end

function M.playArcherAttack(state, settings)
	if not (state and state.audio and state.audio.slashAttackArcher1) then
		return false
	end

	local source = state.audio.slashAttackArcher1
	local baseGain = state.audioBaseGain and state.audioBaseGain.slashAttackArcher1 or 1
	-- Listing order: the magnitude random is drawn before the sign random.
	local magnitude = 0.02 + love.math.random() * 0.02
	local sign = love.math.random() < 0.5 and -1 or 1
	local pitch = 1 + sign * magnitude

	M.setBattleGain(source, settings, baseGain * math.pow(10, (love.math.random() * 2 - 1) / 20))

	if source.setPitch then
		source:setPitch(pitch)
	end

	if source.isPlaying and source:isPlaying() then
		source:stop()
	end

	if source.play then
		source:play()
	end

	return true
end

M.HIT_GAP = 0.12
M.HIT_VOICES = 3

function M.playHit(state, settings, name)
	name = name or "hitMetalFlesh"

	local source = state and state.audio and state.audio[name]

	if not source or not source.play then
		return false
	end

	local now = love.timer.getTime()

	M._hitAt = M._hitAt or {}

	if M._hitAt[name] and now - M._hitAt[name] < M.HIT_GAP then
		return false
	end

	M._hitPools = M._hitPools or {}

	local entry = M._hitPools[name]

	if not entry or entry.base ~= source then
		entry = {
			base = source,
			voices = { source },
			started = {}
		}
		M._hitPools[name] = entry
	end

	local voices = entry.voices
	local started = entry.started
	local chosenIndex = nil
	local playingCount = 0

	for i, voice in ipairs(voices) do
		if voice.isPlaying and voice:isPlaying() then
			playingCount = playingCount + 1
		elseif not chosenIndex then
			chosenIndex = i
		end
	end

	if not chosenIndex then
		if #voices >= M.HIT_VOICES or not source.clone then
			chosenIndex = 1

			for i = 2, #voices do
				if (started[i] or 0) < (started[chosenIndex] or 0) then
					chosenIndex = i
				end
			end

			if voices[chosenIndex].stop then
				voices[chosenIndex]:stop()
			end

			playingCount = playingCount - 1
		else
			chosenIndex = #voices + 1
			voices[chosenIndex] = source:clone()
		end
	end

	local voice = voices[chosenIndex]

	started[chosenIndex] = now
	M._hitAt[name] = now

	local spread = 0.04 + love.math.random() * 0.04
	local pitch = 0.94 + (love.math.random() < 0.5 and -spread or spread)
	local gainDb = 10 ^ ((love.math.random() * 6 - 3) / 20)
	local gainAtten = 1 / math.sqrt(1 + math.max(0, playingCount) * 0.5)
	local baseGain = state.audioBaseGain and state.audioBaseGain[name] or 1

	M.setBattleGain(voice, settings, baseGain * gainDb * 0.9 * gainAtten)

	if voice.setPitch then
		voice:setPitch(pitch)
	end

	voice:play()

	return true
end

function M.playSkillSound(state, settings, name)
	if not name then
		return false
	end

	return playBattleSound(state, settings, name)
end

function M.stopSkillSound(source)
	if source and source.isPlaying and source:isPlaying() then
		source:stop()
	end
end

function M.playGrenadeExplosion(state, settings)
	return playBattleSound(state, settings, "grenadeExplosion")
end

function M.playBigGrenadeExplosion(state, settings)
	return playBattleSound(state, settings, "bigGrenadeExplosion")
end

function M.loadProceduralAudio(state)
	if not love or not love.sound or not love.sound.newSoundData or not love.audio or not love.audio.newSource then
		return false
	end

	print("[procedural_audio] Generating custom synth sounds...")

	local winSource = makeWinTone()
	local coinSource = makeCoinTone()

	if winSource then
		state.custom_win = winSource
	end

	if coinSource then
		state.coinClink = coinSource
	end

	state.cosmicPressure = M.createSovereignPressureTone()

	local ok, awakenSource = pcall(function ()
		return love.audio.newSource(M.awakeningStarData(), "static")
	end)

	if ok and awakenSource then
		state.awakenStar = awakenSource
	end

	print("[procedural_audio] Synthesized sounds successfully loaded.")

	return true
end

return M
