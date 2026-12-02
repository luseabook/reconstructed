-- src/game/slot.lua
-- Slot machine core: builds result grids, drives reel spin/stop animation,
-- evaluates wins, and implements the assist/core interactions that act on a
-- finished grid (nudges, blasts, cascades, witch torch, trickster cube,
-- copycap morphs, lucky nail respins, hammer fate manual stops).
-- Reconstructed from the stripped LuaJIT bytecode of the mobile ports;
-- the disassembly listing is the ground truth for every constant and for
-- the exact order/count of love.math.random draws.
if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")
local quest = require("src.game.quest")

local SYMBOLS = {
	"W",
	"A",
	"S",
	"M",
	"H",
	"D"
}
local JOKER = "Joker"

local Slot = {}

function Slot.isGoldenLeverSymbol(symbol)
	return symbol == "W" or symbol == "A" or symbol == "S" or symbol == "M" or symbol == "H" or symbol == "D"
end

function Slot.isGoldenLeverCellEligible(grid, cell)
	if type(grid) ~= "table" or type(cell) ~= "table" then
		return false
	end

	return Slot.isGoldenLeverSymbol(grid[tonumber(cell.row)] and grid[tonumber(cell.row)][tonumber(cell.col)])
end

function Slot.isJackpotGrid(grid)
	if not grid then
		return false
	end

	local symbol = nil

	for row = 1, 3 do
		for col = 1, 3 do
			local cell = grid[row] and grid[row][col]

			if not cell or cell == "Blank" then
				return false
			end

			if cell ~= JOKER and cell ~= "J" then
				if symbol and cell ~= symbol then
					return false
				end

				symbol = cell
			end
		end
	end

	return true
end

function Slot.isJackpotResult(result, lines, grid)
	if not result or not result.checked then
		return false
	end

	if result._jackpot == true then
		return true
	end

	return Slot.isJackpotGrid(grid)
end

local function getForceWinProb()
	return constants and constants.slot and constants.slot.forceWinProb or 0
end

local function pickWeightedSymbol(exclude)
	local weights = constants and constants.slot and constants.slot.symbolWeights or {}
	local entries = {}
	local total = 0

	for _, symbol in ipairs(SYMBOLS) do
		local weight = tonumber(weights[symbol] or 0) or 0

		if weight > 0 and symbol ~= exclude then
			table.insert(entries, {
				key = symbol,
				w = weight
			})
			total = total + weight
		end
	end

	if total <= 1e-12 or #entries == 0 then
		local fallback = {}

		for _, symbol in ipairs(SYMBOLS) do
			if symbol ~= exclude then
				fallback[#fallback + 1] = symbol
			end
		end

		return fallback[love.math.random(#fallback)]
	end

	local roll = love.math.random() * total

	for i = 1, #entries do
		if roll < entries[i].w then
			return entries[i].key
		end

		roll = roll - entries[i].w
	end

	return entries[#entries].key
end

local function maybeJoker(prob)
	prob = math.max(0, math.min(0.05, tonumber(prob or 0) or 0))

	if prob > 0 and love.math.random() < prob then
		return JOKER
	end

	return pickWeightedSymbol()
end

local function lineSymbol(a, b, c)
	if not a or not b or not c then
		return nil
	end

	if a == "Blank" or b == "Blank" or c == "Blank" then
		return nil
	end

	local symbol = nil
	local jokers = 0

	for _, cell in ipairs({
		a,
		b,
		c
	}) do
		if cell == JOKER or cell == "J" then
			jokers = jokers + 1
		elseif not symbol then
			symbol = cell
		elseif cell ~= symbol then
			return nil
		end
	end

	if jokers == 3 then
		return JOKER
	end

	return symbol
end

-- Fills a list with n freshly drawn symbols. The bytecode captures a
-- zero-argument symbol producer; pickWeightedSymbol is the only candidate
-- whose draw behaviour matches (maybeJoker() with no probability is
-- equivalent, since a clamped probability of 0 always falls through to it).
local function makeList(n)
	local list = {}

	for i = 1, n do
		list[i] = pickWeightedSymbol()
	end

	return list
end

local function new(ui)
	-- The 8 winning lines of the 3x3 grid, as {row, col} cell triples.
	local LINES = {
		{
			{ 1, 1 },
			{ 1, 2 },
			{ 1, 3 }
		},
		{
			{ 2, 1 },
			{ 2, 2 },
			{ 2, 3 }
		},
		{
			{ 3, 1 },
			{ 3, 2 },
			{ 3, 3 }
		},
		{
			{ 1, 1 },
			{ 2, 2 },
			{ 3, 3 }
		},
		{
			{ 1, 3 },
			{ 2, 2 },
			{ 3, 1 }
		},
		{
			{ 1, 1 },
			{ 2, 1 },
			{ 3, 1 }
		},
		{
			{ 1, 2 },
			{ 2, 2 },
			{ 3, 2 }
		},
		{
			{ 1, 3 },
			{ 2, 3 },
			{ 3, 3 }
		}
	}

	-- Constructor-scope helpers captured as upvalues by the methods below
	-- (in the bytecode these are sibling prototypes of the same chunk).
	local spinReel
	local lineContainsCol
	local evaluateGridLocal
	local playStopSfx
	local easeOutQuad
	local easeOutCubic
	local easeOutQuart
	local easeInOutQuad

	lineContainsCol = function (lineIdx, col)
		local cells = LINES[lineIdx]

		if not cells then
			return false
		end

		for _, cell in ipairs(cells) do
			if cell[2] == col then
				return true
			end
		end

		return false
	end

	evaluateGridLocal = function (grid)
		local winningLines = {}
		local symbolsByLine = {}
		local firstSymbol = nil

		for lineIdx, line in ipairs(LINES) do
			local symbol = lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]])

			if symbol then
				table.insert(winningLines, lineIdx)
				symbolsByLine[lineIdx] = symbol
				firstSymbol = firstSymbol or symbol
			end
		end

		return winningLines, firstSymbol, symbolsByLine
	end

	local self = {
		forceWinOnce = false,
		ui = ui,
		spin = {
			started = false,
			active = false,
			t = 0
		},
		reels = {},
		stopTimes = {
			0.6,
			0.9,
			1.2
		},
		result = {
			awarded = false,
			checked = false,
			won = false,
			fxStarted = false,
			hd = 0.35,
			ht = 0,
			highlightActive = false
		}
	}

	self.buildResultGrid = function (self)
		local jokerChance = math.max(0, math.min(0.05, tonumber(self._coreSpinMods and self._coreSpinMods.jokerChance or 0) or 0))

		local function makeEmptyGrid()
			local grid = {}

			for row = 1, self.ui.slot.rows do
				grid[row] = {}
			end

			return grid
		end

		local function countWinningLines(grid)
			local lines = {
				{
					{ 1, 1 },
					{ 1, 2 },
					{ 1, 3 }
				},
				{
					{ 2, 1 },
					{ 2, 2 },
					{ 2, 3 }
				},
				{
					{ 3, 1 },
					{ 3, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 1 },
					{ 2, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 3 },
					{ 2, 2 },
					{ 3, 1 }
				},
				{
					{ 1, 1 },
					{ 2, 1 },
					{ 3, 1 }
				},
				{
					{ 1, 2 },
					{ 2, 2 },
					{ 3, 2 }
				},
				{
					{ 1, 3 },
					{ 2, 3 },
					{ 3, 3 }
				}
			}
			local count = 0

			for _, line in ipairs(lines) do
				if lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]]) then
					count = count + 1
				end
			end

			return count
		end

		local function forceWinGrid(target)
			local lines = {
				{
					{ 1, 1 },
					{ 1, 2 },
					{ 1, 3 }
				},
				{
					{ 2, 1 },
					{ 2, 2 },
					{ 2, 3 }
				},
				{
					{ 3, 1 },
					{ 3, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 1 },
					{ 2, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 3 },
					{ 2, 2 },
					{ 3, 1 }
				},
				{
					{ 1, 1 },
					{ 2, 1 },
					{ 3, 1 }
				},
				{
					{ 1, 2 },
					{ 2, 2 },
					{ 3, 2 }
				},
				{
					{ 1, 3 },
					{ 2, 3 },
					{ 3, 3 }
				}
			}

			target = math.max(0, math.min(5, math.floor(tonumber(target or 0) or 0)))

			if target == 0 then
				local grid = makeEmptyGrid()

				for row = 1, 3 do
					for col = 1, 3 do
						-- The exclusion argument captured here cannot be
						-- JOKER's upvalue slot; it is inert either way because
						-- pickWeightedSymbol only ever iterates SYMBOLS.
						grid[row][col] = pickWeightedSymbol(JOKER)
					end
				end

				for _ = 1, 10 do
					if countWinningLines(grid) == 0 then
						break
					end

					for _, line in ipairs(lines) do
						if lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]]) then
							local cell = line[love.math.random(1, 3)]
							local oldSymbol = grid[cell[1]][cell[2]]
							local newSymbol = grid[line[1][1]][line[1][2]]
							local tries = 0

							while newSymbol == oldSymbol and tries < 5 do
								newSymbol = pickWeightedSymbol(JOKER)
								tries = tries + 1
							end

							grid[cell[1]][cell[2]] = newSymbol

							break
						end
					end
				end

				return grid
			end

			if constants.sandboxNextWinSymbol == JOKER or constants.sandboxNextWinSymbol == "J" then
				local grid = makeEmptyGrid()
				local winRow = love.math.random(1, 3)
				local symbolIndex = 1

				for row = 1, 3 do
					for col = 1, 3 do
						if row == winRow then
							grid[row][col] = JOKER
						else
							grid[row][col] = SYMBOLS[symbolIndex]
							symbolIndex = symbolIndex + 1
						end
					end
				end

				return grid
			end

			local candidates = {
				1,
				2,
				3,
				4,
				5
			}

			local function shuffle(list)
				local copy = {}

				for i = 1, #list do
					copy[i] = list[i]
				end

				for i = #copy, 2, -1 do
					local j = love.math.random(1, i)
					local tmp = copy[j]

					copy[j] = copy[i]
					copy[i] = tmp
				end

				return copy
			end

			local chosen = nil

			for _ = 1, 40 do
				local order = shuffle(candidates)
				local picked = {}

				for i = 1, target do
					picked[order[i]] = true
				end

				local covered = {}

				for row = 1, 3 do
					covered[row] = {}
				end

				for lineIdx = 1, 5 do
					if picked[lineIdx] then
						for _, cell in ipairs(lines[lineIdx]) do
							covered[cell[1]][cell[2]] = true
						end
					end
				end

				local ok = true

				for lineIdx = 1, 5 do
					if not picked[lineIdx] then
						local allCovered = true

						for _, cell in ipairs(lines[lineIdx]) do
							if not covered[cell[1]][cell[2]] then
								allCovered = false

								break
							end
						end

						if allCovered then
							ok = false

							break
						end
					end
				end

				if ok then
					chosen = picked

					break
				end
			end

			if not chosen then
				chosen = {}

				for i = 1, target do
					chosen[i] = true
				end
			end

			local grid = makeEmptyGrid()
			local winSymbol = constants.sandboxNextWinSymbol or pickWeightedSymbol()

			local function pickDifferent(exclude)
				local symbol = pickWeightedSymbol(JOKER)
				local tries = 0

				while symbol == exclude and tries < 10 do
					symbol = pickWeightedSymbol(JOKER)
					tries = tries + 1
				end

				return symbol
			end

			for row = 1, 3 do
				for col = 1, 3 do
					grid[row][col] = pickDifferent(winSymbol)
				end
			end

			for lineIdx = 1, 5 do
				if chosen[lineIdx] then
					for _, cell in ipairs(lines[lineIdx]) do
						grid[cell[1]][cell[2]] = winSymbol
					end
				end
			end

			-- Replaces the first cell of the line that is not covered by a
			-- chosen line with a fresh non-winning symbol.
			-- Returns false when every cell is covered.
			local function replaceUncoveredCell(line)
				for k = 1, 3 do
					local row = line[k][1]
					local col = line[k][2]
					local coveredByChosen = false

					for otherIdx = 1, #lines do
						if chosen[otherIdx] then
							for _, cell in ipairs(lines[otherIdx]) do
								if cell[1] == row and cell[2] == col then
									coveredByChosen = true

									break
								end
							end
						end

						if coveredByChosen then
							break
						end
					end

					if not coveredByChosen then
						local oldSymbol = grid[row][col]
						local newSymbol = oldSymbol
						local tries = 0

						while newSymbol == oldSymbol or newSymbol == winSymbol do
							newSymbol = pickWeightedSymbol(JOKER)

							tries = tries + 1

							if tries > 10 then
								break
							end
						end

						grid[row][col] = newSymbol

						return true
					end
				end

				return false
			end

			local function replaceFirstCell(line)
				local row = line[1][1]
				local col = line[1][2]
				local oldSymbol = grid[row][col]
				local newSymbol = oldSymbol
				local tries = 0

				while newSymbol == oldSymbol or newSymbol == winSymbol do
					newSymbol = pickWeightedSymbol(JOKER)

					tries = tries + 1

					if tries > 10 then
						break
					end
				end

				grid[row][col] = newSymbol
			end

			for lineIdx = 1, #lines do
				if not chosen[lineIdx] then
					local line = lines[lineIdx]

					if lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]]) then
						if not replaceUncoveredCell(line) then
							replaceFirstCell(line)
						end
					end
				end
			end

			for _ = 1, 5 do
				local count = countWinningLines(grid)

				if count == target then
					break
				end

				if count > target then
					for lineIdx = 1, #lines do
						local line = lines[lineIdx]

						if lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]]) then
							if replaceUncoveredCell(line) then
								break
							end
						end
					end
				elseif count < target then
					for lineIdx = 1, 5 do
						local line = lines[lineIdx]

						if not lineSymbol(grid[line[1][1]][line[1][2]], grid[line[2][1]][line[2][2]], grid[line[3][1]][line[3][2]]) and chosen[lineIdx] then
							for k = 1, 3 do
								grid[line[k][1]][line[k][2]] = winSymbol
							end

							break
						end
					end
				end
			end

			return grid
		end

		if type(self.stoneWinLinesOnce) == "number" then
			local linesTarget = math.max(1, math.min(3, math.floor(self.stoneWinLinesOnce)))

			self.stoneWinLinesOnce = nil
			self.forceWinOnce = false

			local pack = self.result and self.result.stonePack or self.stonePackOnce
			local stoneUnit = nil

			if linesTarget == 1 and pack and not pack.pick and (tonumber(pack.special) or 0) > 0 then
				stoneUnit = require("src.game.stone").rollLine(pack, pickWeightedSymbol())
			end

			for _ = 1, 40 do
				local grid = makeEmptyGrid()
				local order = {
					1,
					2,
					3
				}

				for i = 3, 2, -1 do
					local j = love.math.random(1, i)
					local tmp = order[j]

					order[j] = order[i]
					order[i] = tmp
				end

				local used = {}

				for i = 1, linesTarget do
					local symbol = stoneUnit and stoneUnit.sym or pickWeightedSymbol()
					local tries = 0

					while used[symbol] and tries < 20 do
						symbol = pickWeightedSymbol()
						tries = tries + 1
					end

					used[symbol] = true

					for col = 1, 3 do
						grid[order[i]][col] = symbol
					end
				end

				for i = linesTarget + 1, 3 do
					for col = 1, 3 do
						grid[order[i]][col] = maybeJoker(0)
					end
				end

				if countWinningLines(grid) == linesTarget then
					if stoneUnit and self.result then
						self.result.stoneUnitsByLine = {
							[order[1]] = stoneUnit
						}
					end

					return grid
				end
			end

			if stoneUnit then
				local others = {}

				for _, symbol in ipairs(SYMBOLS) do
					if symbol ~= stoneUnit.sym then
						others[#others + 1] = symbol
					end
				end

				local grid = {
					{
						stoneUnit.sym,
						stoneUnit.sym,
						stoneUnit.sym
					},
					{
						others[1],
						others[2],
						others[3]
					},
					{
						others[4],
						others[1],
						others[5]
					}
				}

				if self.result then
					self.result.stoneUnitsByLine = {
						stoneUnit
					}
				end

				return grid
			end

			return forceWinGrid(linesTarget)
		end

		if self.sandboxNextJokerWin == true then
			self.sandboxNextWinLines = nil
			self.sandboxNextJokerWin = nil
			self.forceWinOnce = false

			local winRow = love.math.random(1, 3)
			local jokerCol = love.math.random(1, 3)
			local winSymbol = pickWeightedSymbol()
			local shuffled = {}

			for i, symbol in ipairs(SYMBOLS) do
				shuffled[i] = symbol
			end

			for i = #shuffled, 2, -1 do
				local j = love.math.random(1, i)
				local tmp = shuffled[j]

				shuffled[j] = shuffled[i]
				shuffled[i] = tmp
			end

			local grid = makeEmptyGrid()
			local symbolIndex = 1

			for row = 1, 3 do
				for col = 1, 3 do
					if row ~= winRow then
						grid[row][col] = shuffled[symbolIndex]
						symbolIndex = symbolIndex + 1
					else
						grid[row][col] = col == jokerCol and JOKER or winSymbol
					end
				end
			end

			if self.result then
				self.result._sandboxJokerWin = true
			end

			return grid
		end

		if type(self.sandboxNextWinLines) == "number" then
			local grid = forceWinGrid(self.sandboxNextWinLines)

			self.sandboxNextWinLines = nil
			self.forceWinOnce = false

			return grid
		end

		local grid = makeEmptyGrid()

		for row = 1, self.ui.slot.rows do
			for col = 1, self.ui.slot.cols do
				grid[row][col] = maybeJoker(jokerChance)
			end
		end

		if countWinningLines(grid) == 0 and (self.forceWinOnce == true or love.math.random() < getForceWinProb()) then
			local lines5 = {
				{
					{ 1, 1 },
					{ 1, 2 },
					{ 1, 3 }
				},
				{
					{ 2, 1 },
					{ 2, 2 },
					{ 2, 3 }
				},
				{
					{ 3, 1 },
					{ 3, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 1 },
					{ 2, 2 },
					{ 3, 3 }
				},
				{
					{ 1, 3 },
					{ 2, 2 },
					{ 3, 1 }
				}
			}
			local pityLine = lines5[love.math.random(#lines5)]
			local symbol = pickWeightedSymbol()

			for _, cell in ipairs(pityLine) do
				grid[cell[1]][cell[2]] = symbol
			end
		end

		self.forceWinOnce = false

		return grid
	end

	self.initGrid = function (self)
		self.grid = self.buildResultGrid(self)
		self.pendingGrid = nil
		self._resonoscopeNudgePreview = nil
		self._doubleLedgerCascade = nil
		self._doubleLedgerCascadePending = nil
		self._witchTorchPending = nil
		self._luckyNail = nil
		self._copycapPending = nil
	end

	self.resolveGoldenLeverCell = function (self, grid, reveal)
		local mods = self._coreSpinMods
		local goldenCell = mods and mods.goldenCell

		if not mods or not goldenCell or Slot.isGoldenLeverCellEligible(grid, goldenCell) then
			return
		end

		local candidates = {}

		if reveal then
			for row = 1, self.ui.slot.rows do
				for col = 1, self.ui.slot.cols do
					if Slot.isGoldenLeverSymbol(grid[row] and grid[row][col]) then
						candidates[#candidates + 1] = {
							revealed = false,
							row = row,
							col = col
						}
					end
				end
			end
		end

		mods.goldenCell = #candidates > 0 and candidates[love.math.random(#candidates)] or nil
	end

	self.isNudging = function (self)
		for _, reel in ipairs(self.reels or {}) do
			if reel.nudge and reel.nudge.active then
				return true
			end
		end

		return false
	end

	self.configureHammerFateReels = function (self, jokerCells, cellGrid)
		local goldenCell = self._coreSpinMods and self._coreSpinMods.goldenCell
		local REEL = require("src.game.cores").hammer_fate.REEL

		for i, reel in ipairs(self.reels) do
			reel.hammerFate = true
			reel.hardStop = nil
			reel.targetFinalSymbols = nil
			reel.settleTime = REEL.settleTime
			reel.accelTime = REEL.accelTime
			reel.vmax = REEL.vmax

			if reel.hit then
				reel.hit.amp = REEL.impactAmp
				reel.hit.dur = REEL.impactDur
			end

			reel.stopSfxVolumeMul = REEL.stopSfxVolumeMul
			reel.stopSfxPitch = REEL.stopSfxPitch
			reel.onImpact = function (col)
				self:onHammerFateReelImpact(col)
			end

			local back = math.max(3, math.floor(reel.vmax * reel.stopAt * 0.5))

			for row, symbol in pairs(cellGrid and cellGrid[i] or {}) do
				reel.strip[(reel.stripStart + row - 2 - back) % reel.stripLen + 1] = symbol
			end

			for _, cell in ipairs(jokerCells or {}) do
				if cell.col == i then
					reel.strip[(reel.stripStart + cell.row - 2 - back) % reel.stripLen + 1] = JOKER
				end
			end

			if goldenCell and tonumber(goldenCell.col) == i then
				local idx = (reel.stripStart + (tonumber(goldenCell.row) or 1) - 2 - back) % reel.stripLen + 1

				for _ = 1, reel.stripLen do
					if Slot.isGoldenLeverSymbol(reel.strip[idx]) then
						reel.hammerGoldIndex = idx

						break
					end

					idx = (idx - 2) % reel.stripLen + 1
				end

				if not reel.hammerGoldIndex then
					self._coreSpinMods.goldenCell = nil
					goldenCell = nil
				end
			end

			for k = 0, reel.sequenceLen do
				reel.sequence[k] = reel.strip[(reel.stripStart + k - 2) % reel.stripLen + 1]
			end
		end
	end

	self.onHammerFateReelImpact = function (self, col)
		local allSettled = true

		for i, reel in ipairs(self.reels or {}) do
			if i ~= col and reel.spinning and reel.state ~= "settle" then
				allSettled = false
			end
		end

		require("src.game.cores").hammer_fate.onReelImpact(col, allSettled)
	end

	self.advanceManualReels = function (self, dt)
		dt = math.max(0, math.min(tonumber(dt) or 0, 3600))

		if dt <= 0 or not self.spin or not self.spin.active or not self.reels then
			return false
		end

		local moved = false

		for _, reel in pairs(self.reels) do
			if type(reel) == "table" and reel.spinning and (reel.state == "accelerate" or reel.state == "cruise") and ((reel.hammerFate and not reel.hammerStopRequested) or (reel.manualStop and not reel.manualStopRequested)) then
				reel.pos = (reel.pos or 0) + (tonumber(reel.vmax) or tonumber(reel.speed) or 0) * dt
				moved = true
			end
		end

		return moved
	end

	self.isHammerFateTimedOut = function (self)
		local timer = (self.ui and self.ui.battlefield and self.ui.battlefield.waveTimer) or _G.waveTimer

		if not timer or timer.disabled then
			return false
		end

		return timer.state == "fading" or (timer.state == "countdown" and (tonumber(timer.dur) or 0) > 0 and timer.dur <= (tonumber(timer.t) or 0))
	end

	self.canHammerFateStop = function (self, col)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		col = tonumber(col)

		if not col or col ~= math.floor(col) or not self._hammerFate or not self._hammerFate.active or not self.spin.active then
			return false
		end

		local reel = self.reels[col]

		return reel and reel.hammerFate and reel.spinning and not reel.hammerStopRequested and not self:isHammerFateTimedOut() and (reel.state == "accelerate" or reel.state == "cruise") or false
	end

	self.requestHammerFateStop = function (self, col)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if not self.canHammerFateStop(self, col) then
			return false
		end

		local reel = self.reels[tonumber(col)]

		reel.manualStopRequestPos = reel.pos
		reel.hammerStopRequested = true
		reel.targetShift = math.floor(reel.pos or 0) + 1
		reel.stopIndex = (reel.stripStart - reel.targetShift - 1) % reel.stripLen + 1
		self.reelStripPos[col] = reel.stopIndex
		reel.speed = reel.vmax
		reel.t = 0
		reel.state = "manual_stop"

		return true
	end

	self.updateHammerFateGoldenCell = function (self, col)
		local goldenCell = self._coreSpinMods and self._coreSpinMods.goldenCell

		if not goldenCell or tonumber(goldenCell.col) ~= col or not self.reels[col] then
			return
		end

		local reel = self.reels[col]

		if not reel.hammerFate or not reel.hammerGoldIndex or not reel.targetShift then
			return
		end

		for row = 1, 3 do
			if (reel.stripStart + row - 2 - reel.targetShift) % reel.stripLen + 1 == reel.hammerGoldIndex then
				goldenCell.row = row

				return
			end
		end

		self._coreSpinMods.goldenCell = nil
	end

	self.finishHammerFateSpin = function (self)
		if not self._hammerFate or not self._hammerFate.active then
			return
		end

		self._hammerFate.active = false
		self.result._hammerFateSpin = true

		local goldenCell = self._coreSpinMods and self._coreSpinMods.goldenCell
		local reel = goldenCell and self.reels[tonumber(goldenCell.col)]

		if not goldenCell or not reel or not reel.hammerGoldIndex then
			return
		end

		local found = false

		for row = 1, 3 do
			if (reel.stripStart + row - 2 - reel.targetShift) % reel.stripLen + 1 == reel.hammerGoldIndex then
				goldenCell.row = row
				found = true

				break
			end
		end

		if not found then
			self._coreSpinMods.goldenCell = nil
		end
	end

	self.startSpin = function (self)
		if self.spin.active then
			return
		end

		if require("src.game.stone").isActive(self.ui) and not self.stoneSpinOnce and not self.stonePackOnce and not self.stoneWinLinesOnce then
			return false
		end

		if self._witchTorchPending then
			return false
		end

		if self.isNudging(self) then
			return false
		end

		if self._copycapPending then
			return false
		end

		if self._doubleLedgerCascade and self._doubleLedgerCascade.active then
			return false
		end

		if self._luckyNail and self._luckyNail.active then
			return false
		end

		self._resonoscopeNudgePreview = nil
		self._payoutTokens = nil
		self._hammerFate = nil

		local isStone = self.stoneSpinOnce == true or self.stonePackOnce ~= nil or self.stoneWinLinesOnce ~= nil

		self.stoneSpinOnce = nil

		if isStone then
			self._coreSpinMods = {}
		end

		self._chaliceGreedSpinKey = nil
		self._goldToothSpinKey = nil

		local mods = self._coreSpinMods

		if mods and mods.oracleHandMirror then
			require("src.game.cores").oracle_hand_mirror.beginSpin({
				waveId = mods.oracleHandMirror.waveId,
				isStoneSpin = (mods.oracleHandMirror.isStoneSpin or self.stonePackOnce or self.stoneWinLinesOnce) and true or false
			})
		end

		if mods and mods.jesterCandle then
			require("src.game.cores").jester_candle.beginSpin({
				waveId = mods.jesterCandle.waveId,
				isStoneSpin = (mods.jesterCandle.isStoneSpin or self.stonePackOnce or self.stoneWinLinesOnce) and true or false
			})
		end

		if mods and mods.echoShell then
			require("src.game.cores").echo_shell.beginSpin({
				waveId = mods.echoShell.waveId,
				repeatSpin = mods.echoShell.repeatSpin,
				isStoneSpin = (mods.echoShell.isStoneSpin or self.stonePackOnce or self.stoneWinLinesOnce) and true or false
			})
		end

		if mods and mods.goldTooth and not self.stonePackOnce and not self.stoneWinLinesOnce then
			self._goldToothSpinKey = require("src.game.cores").gold_tooth.beginSpin(mods.goldTooth)
		end

		if mods and mods.chaliceGreed then
			self._chaliceGreedSpinKey = require("src.game.cores").chalice_greed.beginSpin(mods.chaliceGreed)
		end

		if mods and mods.hammerFate and not self.stonePackOnce and not self.sandboxNextJokerWin and require("src.game.cores").hammer_fate.consume(mods.hammerFateWaveId) then
			self._hammerFate = {
				active = true,
				waveId = mods.hammerFateWaveId
			}
		end

		require("src.game.run_report").note("spin", isStone and "stone" or self._questAutomaticSpin and "auto" or "player")
		self.spin.active = true
		self.spin.started = true
		self.spin.t = 0

		local waveTimer = (self.ui and self.ui.battlefield and self.ui.battlefield.waveTimer) or _G.waveTimer

		if waveTimer and (waveTimer.state == "fading" or (waveTimer.state == "countdown" and waveTimer.dur - waveTimer.t <= 2)) then
			self._spinInitiatedNearBattleStart = true
		else
			self._spinInitiatedNearBattleStart = false
		end

		self.result = {
			awarded = false,
			checked = false,
			won = false,
			fxStarted = false,
			hd = 0.35,
			ht = 0,
			highlightActive = false,
			isStoneSpin = isStone or nil
		}

		if self.stonePackOnce then
			self.result.stonePack = self.stonePackOnce
			self.stonePackOnce = nil
		end

		local timing = self.stoneSpinTimingOnce

		self.stoneSpinTimingOnce = nil
		self.spin.fastRolling = timing and true or nil
		self.spin.winHold = timing and timing.winHold or nil
		self.spin.reelsStopped = nil

		local oldGrid = self.grid
		local newGrid = self:buildResultGrid()
		local jokerChance = math.max(0, math.min(0.05, tonumber(mods and mods.jokerChance or 0) or 0))
		local forceJokerCells = {}

		if type(mods and mods.forceJokerCells or nil) == "table" then
			for _, cell in ipairs(mods.forceJokerCells) do
				table.insert(forceJokerCells, {
					row = math.max(1, math.min(3, math.floor(tonumber(cell and cell.row or 0) or 0))),
					col = math.max(1, math.min(3, math.floor(tonumber(cell and cell.col or 0) or 0)))
				})
			end
		end

		if #forceJokerCells == 0 and (mods and mods.forceJokerCell or nil) then
			local cell = mods.forceJokerCell

			table.insert(forceJokerCells, {
				row = math.max(1, math.min(3, math.floor(tonumber(cell.row or 0) or 0))),
				col = math.max(1, math.min(3, math.floor(tonumber(cell.col or 0) or 0)))
			})
		end

		local forceCells = nil

		if type(mods and mods.forceCells or nil) == "table" then
			forceCells = {}

			for _, cell in ipairs(mods.forceCells) do
				local row = math.max(1, math.min(3, math.floor(tonumber(cell and cell.row or 0) or 0)))
				local col = math.max(1, math.min(3, math.floor(tonumber(cell and cell.col or 0) or 0)))

				if cell and cell.symbol then
					forceCells[col] = forceCells[col] or {}
					forceCells[col][row] = cell.symbol
				end
			end
		end

		local lockedReels = mods and mods.lockedReels or nil

		if self.result._sandboxJokerWin or self.result.stoneUnitsByLine then
			lockedReels = nil
			forceJokerCells = {}
			forceCells = nil
		end

		if self._hammerFate then
			lockedReels = nil
		end

		local bannedSymbol = mods and mods.bannedSymbol or nil
		local cols = self.ui.slot.cols
		local placed = {}
		local usedKeys = {}

		for _, cell in ipairs(forceJokerCells) do
			local key = tostring(cell.row) .. ":" .. tostring(cell.col)

			if (lockedReels and lockedReels[cell.col]) or usedKeys[key] then
				local candidates = {}

				for r = 1, 3 do
					for c = 1, cols do
						local candidateKey = tostring(r) .. ":" .. tostring(c)

						if (not lockedReels or not lockedReels[c]) and not usedKeys[candidateKey] then
							table.insert(candidates, {
								row = r,
								col = c
							})
						end
					end
				end

				cell = candidates[1] and candidates[love.math.random(1, #candidates)] or nil
				key = cell and tostring(cell.row) .. ":" .. tostring(cell.col) or nil
			end

			if cell and key then
				usedKeys[key] = true
				table.insert(placed, cell)
			end
		end

		forceJokerCells = placed

		if mods then
			mods.forceJokerCells = placed
			mods.forceJokerCell = placed[1]
		end

		self.pendingGrid = newGrid
		self.reels = {}
		self.reelStrips = self.reelStrips or {}
		self.reelStripPos = self.reelStripPos or {}
		self.reelStripLen = self.reelStripLen or 64

		local sporeSymbol = mods and mods.sporeSymbol
		local useFreshStrips = self._hammerFate or sporeSymbol or self._sporeStrips

		self._sporeStrips = sporeSymbol and true or nil

		for col = 1, cols do
			local strip = self.reelStrips[col]

			if useFreshStrips or not strip then
				strip = {}

				for i = 1, self.reelStripLen do
					strip[i] = maybeJoker(jokerChance)
				end

				self.reelStrips[col] = strip
				self.reelStripPos[col] = 1
			end

			if #strip <= 0 then
				for i = 1, self.reelStripLen do
					strip[i] = maybeJoker(jokerChance)
				end

				self.reelStrips[col] = strip
			end

			local stripLen = self.reelStripLen

			local function wrapIndex(index)
				return (index - 1) % stripLen + 1
			end

			local banStamp = nil

			if bannedSymbol and oldGrid then
				for r = 1, 3 do
					if oldGrid[r] and oldGrid[r][col] == bannedSymbol then
						banStamp = banStamp or {}
						banStamp[r] = true
					end
				end
			end

			local startPos = self.reelStripPos[col] or 1

			if oldGrid then
				for r = 1, 3 do
					if oldGrid[r] and oldGrid[r][col] then
						strip[wrapIndex(startPos + r - 1)] = oldGrid[r][col]
					end
				end
			end

			if lockedReels and lockedReels[col] and oldGrid then
				local finalSymbols = {
					oldGrid[1] and oldGrid[1][col] or newGrid[1][col],
					oldGrid[2] and oldGrid[2][col] or newGrid[2][col],
					oldGrid[3] and oldGrid[3][col] or newGrid[3][col]
				}

				for r = 1, 3 do
					newGrid[r][col] = finalSymbols[r]
					strip[wrapIndex(startPos + r - 1)] = finalSymbols[r]
				end

				self.reels[col] = {
					stopAt = 0,
					settleTime = 0,
					pos = 0,
					state = "stopped",
					t = 0,
					speed = 0,
					accelTime = 0,
					vmax = 0,
					decelTime = 0,
					decelAcc = 0,
					spinning = false,
					sequenceLen = 0,
					targetShift = 0,
					strip = strip,
					stripLen = stripLen,
					stripStart = startPos,
					stopIndex = startPos,
					finalSymbols = finalSymbols,
					targetFinalSymbols = finalSymbols,
					hit = {
						squashY = 1,
						amp = 0.2,
						dur = 0.5,
						t = 0,
						squashX = 1,
						offset = 0,
						active = false
					}
				}
			else
				if forceCells and forceCells[col] then
					for row, symbol in pairs(forceCells[col]) do
						newGrid[row][col] = symbol
					end
				end

				for _, cell in ipairs(forceJokerCells) do
					if cell.col == col then
						newGrid[cell.row][col] = JOKER
					end
				end

				local sequence = {}
				local sequenceLen = love.math.random(32, 64)

				for i = 1, sequenceLen do
					sequence[i] = strip[wrapIndex(startPos + i - 1)]
				end

				sequence[0] = strip[wrapIndex(startPos - 1)]
				self.reels[col] = {
					pos = 0,
					state = "accelerate",
					t = 0,
					speed = 0,
					decelTime = 0.25,
					decelAcc = 0,
					spinning = true,
					vmax = timing and timing.vmax or 18,
					accelTime = timing and timing.accelTime or 0.15,
					settleTime = timing and timing.settleTime or 0.2,
					hardStop = timing and timing.hardStop == true or nil,
					strip = strip,
					stripLen = stripLen,
					stripStart = startPos,
					sequence = sequence,
					sequenceLen = sequenceLen,
					stopAt = (timing and timing.stopTimes and timing.stopTimes[col]) or (self.stopTimes and self.stopTimes[col]) or 0.6 + 0.3 * (col - 1),
					targetFinalSymbols = {
						newGrid[1][col],
						newGrid[2][col],
						newGrid[3][col]
					},
					banStampMarkedSequence = banStamp,
					stopSfxPitch = timing and timing.stopSfxPitch or nil,
					stopSfxVolumeMul = timing and timing.stopSfxVolumeMul or nil,
					onImpact = timing and timing.onImpact or nil,
					hit = {
						squashY = 1,
						t = 0,
						squashX = 1,
						offset = 0,
						active = false,
						dur = timing and timing.impactDur or 0.5,
						amp = timing and timing.impactAmp or 0.2
					}
				}
			end
		end

		if bannedSymbol and not self.result._sandboxJokerWin then
			for r = 1, self.ui.slot.rows do
				for c = 1, cols do
					if newGrid[r] and newGrid[r][c] == bannedSymbol then
						newGrid[r][c] = pickWeightedSymbol()
					end
				end
			end
		end

		self._preRevealOutcomeMeta = nil

		if not self._hammerFate and not self.result._sandboxJokerWin and type(self.onPreRevealOutcome) == "function" then
			local ok, meta = pcall(self.onPreRevealOutcome, newGrid)

			if ok and type(meta) == "table" then
				self._preRevealOutcomeMeta = meta
			end
		end

		self:resolveGoldenLeverCell(newGrid, true)

		for col = 1, cols do
			local reel = self.reels[col]

			if reel then
				reel.targetFinalSymbols = {
					newGrid[1] and newGrid[1][col],
					newGrid[2] and newGrid[2][col],
					newGrid[3] and newGrid[3][col]
				}

				if not reel.spinning then
					reel.finalSymbols = {
						newGrid[1] and newGrid[1][col],
						newGrid[2] and newGrid[2][col],
						newGrid[3] and newGrid[3][col]
					}
				end
			end
		end

		if self._hammerFate then
			self.configureHammerFateReels(self, forceJokerCells, forceCells)
		end
	end

	spinReel = function (self, col, finalSymbols, opts)
		local mods = self._coreSpinMods
		local goldenCell = mods and mods.goldenCell

		if goldenCell and tonumber(goldenCell.col) == col and not Slot.isGoldenLeverSymbol(finalSymbols[tonumber(goldenCell.row)]) then
			mods.goldenCell = nil
		end

		local jokerChance = math.max(0, math.min(0.05, tonumber(self._coreSpinMods and self._coreSpinMods.jokerChance or 0) or 0))

		self.reelStrips = self.reelStrips or {}
		self.reelStripPos = self.reelStripPos or {}
		self.reelStripLen = self.reelStripLen or 64

		local strip = self.reelStrips[col]

		if not strip then
			strip = {}

			for i = 1, self.reelStripLen do
				strip[i] = maybeJoker(jokerChance)
			end

			self.reelStrips[col] = strip
			self.reelStripPos[col] = 1
		end

		if #strip <= 0 then
			for i = 1, self.reelStripLen do
				strip[i] = maybeJoker(jokerChance)
			end

			self.reelStrips[col] = strip
		end

		local stripLen = #strip

		local function wrapIndex(index)
			return (index - 1) % stripLen + 1
		end

		local startPos = self.reelStripPos[col] or 1

		if self.grid then
			for r = 1, 3 do
				if self.grid[r] and self.grid[r][col] then
					strip[wrapIndex(startPos + r - 1)] = self.grid[r][col]
				end
			end
		end

		local sequence = {}
		local sequenceLen = love.math.random(18, 32)

		for i = 1, sequenceLen do
			sequence[i] = strip[wrapIndex(startPos + i - 1)]
		end

		sequence[0] = strip[wrapIndex(startPos - 1)]
		self.reels[col] = {
			pos = 0,
			state = "accelerate",
			manualStopRequested = false,
			t = 0,
			speed = 0,
			decelAcc = 0,
			spinning = true,
			vmax = opts and opts.vmax or 18,
			accelTime = opts and opts.accelTime or 0.1,
			decelTime = opts and opts.decelTime or 0.22,
			settleTime = opts and opts.settleTime or 0.18,
			strip = strip,
			stripLen = stripLen,
			stripStart = startPos,
			sequence = sequence,
			sequenceLen = sequenceLen,
			stopAt = opts and opts.stopAt or 0.34,
			targetFinalSymbols = finalSymbols,
			hardStop = opts and opts.hardStop == true,
			manualStop = opts and opts.manualStop == true,
			spinSpark = (opts and opts.sparkWhileSpinning ~= nil) and {
				t = 0,
				phase = opts.sparkPhase or 1,
				count = opts.sparkCount or 10,
				intensity = opts.sparkIntensity or 1,
				color = opts.sparkColor or {
					1,
					0.62,
					0.08
				}
			} or nil,
			stopSfx = opts and opts.stopSfx or nil,
			stopSfxPitch = opts and opts.stopSfxPitch or 1.35,
			stopSfxVolumeMul = opts and opts.stopSfxVolumeMul or 1,
			onImpact = opts and opts.onImpact or nil,
			hit = {
				squashY = 1,
				t = 0,
				squashX = 1,
				offset = 0,
				active = false,
				dur = opts and opts.impactDur or 0.5,
				amp = opts and opts.impactAmp or 0.2
			}
		}
	end

	self.startSingleReelRespin = function (self, col, targetFinalSymbols, opts)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		col = tonumber(col)

		if not col or col < 1 or col > (self.ui and self.ui.slot and self.ui.slot.cols or 0) then
			return false
		end

		if not targetFinalSymbols then
			return false
		end

		self._singleReelRespin = {
			started = false,
			col = col,
			targetFinalSymbols = targetFinalSymbols,
			delay = math.max(0, tonumber(opts and opts.delay or 0) or 0),
			timing = opts and opts.timing or nil,
			allowPostEvaluateChain = opts and opts.allowPostEvaluateChain == true,
			coreKey = opts and opts.coreKey or nil,
			coreRespinPhase = opts and opts.coreRespinPhase or nil
		}
		self._skipPostEvaluateHookOnce = true
		self.spin.active = true
		self.spin.started = true
		self.spin.t = 0
		self.result.checked = false
		self.result.won = false
		self.result.winningLines = nil
		self.result.symbol = nil
		self.result.awarded = false
		self.result.highlightActive = false
		self.result.fxStarted = false
		self.result.winSeq = nil
		self.result.visibleWinningLines = nil
		self.result._twistedBellRerolled = opts and opts.twistedBellReroll == true

		return true
	end

	self.beginLuckyNailChoice = function (self, candidates)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if type(candidates) ~= "table" or #candidates <= 0 then
			return false
		end

		if self.spin and self.spin.active then
			return false
		end

		self._luckyNail = {
			stopQueued = false,
			phase = "choose",
			active = true,
			candidates = candidates
		}

		return true
	end

	self.selectLuckyNailCandidate = function (self, candidate)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		local luckyNail = self._luckyNail

		if not luckyNail or not luckyNail.active or luckyNail.phase ~= "choose" or not candidate then
			return false
		end

		local col = math.floor(tonumber(candidate.rerollCol or 0) or 0)

		if col < 1 or col > (self.ui and self.ui.slot and self.ui.slot.cols or 0) then
			return false
		end

		local jokerChance = tonumber(self._coreSpinMods and self._coreSpinMods.jokerChance or 0) or 0

		luckyNail.phase = "spinning"
		luckyNail.selected = candidate
		luckyNail.col = col

		if not self:startSingleReelRespin(col, {
			maybeJoker(jokerChance),
			maybeJoker(jokerChance),
			maybeJoker(jokerChance)
		}, {
			coreKey = "LuckyNail",
			timing = {
				impactDur = 0.3,
				settleTime = 0.03,
				impactAmp = 0.34,
				decelTime = 0.01,
				accelTime = 0.09,
				vmax = 8,
				manualStop = true,
				stopAt = math.huge
			}
		}) then
			luckyNail.phase = "choose"
			luckyNail.selected = nil
			luckyNail.col = nil

			return false
		end

		self.result._luckyNailRespin = true

		return true
	end

	self.requestLuckyNailStop = function (self)
		local luckyNail = self._luckyNail

		if not luckyNail or not luckyNail.active or luckyNail.phase ~= "spinning" then
			return false
		end

		luckyNail.phase = "stopping"
		luckyNail.stopQueued = true

		local reel = self.reels and self.reels[luckyNail.col]

		if reel and reel.manualStop then
			reel.manualStopRequested = true

			if reel.state == "accelerate" then
				reel.state = "cruise"
			end
		end

		return true
	end

	self.beginLuckyNailAuto = function (self, candidates)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if not self.beginLuckyNailChoice(self, candidates) then
			return false
		end

		if self.selectLuckyNailCandidate(self, candidates[love.math.random(#candidates)]) then
			return true
		end

		self._luckyNail = nil

		return false
	end

	self.startMultiReelRespin = function (self, entries, opts)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if type(entries) ~= "table" or #entries <= 0 then
			return false
		end

		local cols = self.ui and self.ui.slot and self.ui.slot.cols or 0
		local filtered = {}

		for _, entry in ipairs(entries) do
			local col = tonumber(entry and entry.col)
			local target = entry and entry.targetFinalSymbols

			if col and col >= 1 and col <= cols and target then
				table.insert(filtered, {
					col = col,
					targetFinalSymbols = target,
					timing = entry.timing or (opts and opts.timing or nil)
				})
			end
		end

		if #filtered <= 0 then
			return false
		end

		self._singleReelRespin = {
			started = false,
			reels = filtered,
			delay = math.max(0, tonumber(opts and opts.delay or 0) or 0),
			timing = opts and opts.timing or nil,
			newWinsOnly = opts and opts.newWinsOnly == true,
			allowPostEvaluateChain = opts and opts.allowPostEvaluateChain == true,
			coreKey = opts and opts.coreKey or nil,
			coreRespinPhase = opts and opts.coreRespinPhase or nil
		}
		self._skipPostEvaluateHookOnce = true
		self.spin.active = true
		self.spin.started = true
		self.spin.t = 0
		self.result.checked = false
		self.result.won = false
		self.result.winningLines = nil
		self.result.symbol = nil
		self.result.awarded = false
		self.result.highlightActive = false
		self.result.fxStarted = false
		self.result.winSeq = nil
		self.result.visibleWinningLines = nil
		self.result._twistedBellRerolled = opts and opts.twistedBellReroll == true
		self.result._completedCoreRespinKey = nil
		self.result._completedCoreRespinPhase = nil

		return true
	end

	self.prepareCopycapMorph = function (self, row, col, targetSymbol, opts)
		if self._copycapPending then
			return false
		end

		self._copycapPending = {
			open = true,
			row = row,
			col = col,
			targetSymbol = targetSymbol,
			opts = opts or {},
			result = self.result,
			paidWinningSymbols = {}
		}

		return true
	end

	self.canNudgeBeforeCopycap = function (self)
		return self._copycapPending ~= nil and self._copycapPending.open == true
	end

	self.getNudgeSpinIndex = function (self, base)
		return (base or 0) + ((self._copycapPending or self._cellIconMorph or self._cellIconMorphImpactDelay) and 1 or 0)
	end

	self.releaseCopycapMorph = function (self)
		local pending = self._copycapPending

		if not pending then
			return false
		end

		pending.open = false
		pending.ready = true
		self.spin.active = true

		return true
	end

	self.endCopycapWithoutCopy = function (self, opts)
		self:evaluateWin()

		local paid = opts and opts.paidWinningSymbols

		if paid then
			local newLines = {}

			for _, lineIdx in ipairs(self.result.winningLines or {}) do
				if paid[lineIdx] ~= self.result.symbolsByLine[lineIdx] then
					newLines[#newLines + 1] = lineIdx
				end
			end

			self.result.winningLines = newLines
			self.result.newWinningLines = newLines
			self.result.symbol = newLines[1] and self.result.symbolsByLine[newLines[1]] or nil
			self.result.won = #newLines > 0
		end

		self.result.won = self.result.won or (opts and opts.nudgeWon == true)
		self.result._corePostEvaluateComplete = true
		self.spin.active = true
		self._cellIconMorphImpactDelay = 0
	end

	self.startCellIconMorph = function (self, row, col, targetSymbol, opts)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		row = tonumber(row)
		col = tonumber(col)

		if not row or row < 1 or row > (self.ui and self.ui.slot and self.ui.slot.rows or 0) then
			return false
		end

		if not col or col < 1 or col > (self.ui and self.ui.slot and self.ui.slot.cols or 0) then
			return false
		end

		if not targetSymbol then
			return false
		end

		self.grid = self.grid or {}
		self.grid[row] = self.grid[row] or {}
		self.reels[col] = self.reels[col] or {}

		local reel = self.reels[col]

		reel.finalSymbols = reel.finalSymbols or {
			self.grid[1] and self.grid[1][col],
			self.grid[2] and self.grid[2][col],
			self.grid[3] and self.grid[3][col]
		}

		local morph = {
			phase = "cycle",
			nextCycleT = 0,
			t = 0,
			row = row,
			col = col,
			targetSymbol = targetSymbol,
			dur = math.max(0.1, tonumber(opts and opts.duration or 0.52) or 0.52),
			cycleInterval = math.max(0.025, tonumber(opts and opts.cycleInterval or 0.045) or 0.045),
			windupDur = math.max(0.1, tonumber(opts and opts.windupDur or 0.28) or 0.28),
			slamDur = math.max(0.1, tonumber(opts and opts.slamDur or 0.22) or 0.22),
			impactDur = math.max(0.1, tonumber(opts and opts.impactDur or 0.3) or 0.3),
			settleDelay = math.max(0, tonumber(opts and opts.settleDelay or 0.08) or 0.08),
			paidWinningSymbols = opts and opts.paidWinningSymbols,
			nudgeWon = opts and opts.nudgeWon
		}

		self._cellIconMorph = morph
		reel.cellMorph = {
			t = 0,
			phase = "cycle",
			active = true,
			row = row,
			dur = morph.dur,
			windupDur = morph.windupDur,
			slamDur = morph.slamDur,
			impactDur = morph.impactDur
		}
		self.result.newWinningLines = nil
		self.result.allWinningLinesAfterNudge = nil
		self.spin.active = true
		self.spin.started = true
		self.spin.t = 0
		self.result.checked = false
		self.result.won = false
		self.result.winningLines = nil
		self.result.symbol = nil
		self.result.awarded = false
		self.result.highlightActive = false
		self.result.fxStarted = false
		self.result.winSeq = nil
		self.result.visibleWinningLines = nil

		return true
	end

	self.getWinningLinesDefinition = function (self)
		return LINES
	end

	self.evaluateGrid = function (self, grid)
		return evaluateGridLocal(grid)
	end

	self.hasJackpotResult = function (self)
		return Slot.isJackpotResult(self.result, nil, self.grid)
	end

	self.claimJackpot = function (self)
		if not Slot.isJackpotGrid(self.grid) then
			return false
		end

		local tokens = self.ensurePayoutTokens(self)
		local parts = {}

		for r = 1, 3 do
			for c = 1, 3 do
				parts[#parts + 1] = tostring(tokens.ids[r][c])
			end
		end

		local key = table.concat(parts, ",")

		if tokens.jackpotKey == key then
			return false
		end

		tokens.jackpotKey = key

		return true
	end

	self.sequenceJackpot = function (self, result)
		if type(result) ~= "table" then
			return false
		end

		if result.jackpot == nil then
			result.jackpot = false

			for _, step in ipairs(result.steps or {}) do
				if step and step.lineId and step.lineId >= 1 and step.lineId <= 5 then
					result.jackpot = self:claimJackpot() == true

					break
				end
			end
		end

		return result.jackpot == true
	end

	self.getProtectedSpinCells = function (self)
		local protected = {}
		local mods = self._coreSpinMods or {}

		if type(mods.lockedReels) == "table" then
			for col, locked in pairs(mods.lockedReels) do
				if locked then
					for row = 1, 3 do
						protected[tostring(row) .. ":" .. tostring(col)] = true
					end
				end
			end
		end

		if type(mods.forceJokerCells) == "table" and #mods.forceJokerCells > 0 then
			for _, cell in ipairs(mods.forceJokerCells) do
				if cell and cell.row and cell.col then
					protected[tostring(cell.row) .. ":" .. tostring(cell.col)] = true
				end
			end
		elseif mods.forceJokerCell and mods.forceJokerCell.row and mods.forceJokerCell.col then
			protected[tostring(mods.forceJokerCell.row) .. ":" .. tostring(mods.forceJokerCell.col)] = true
		end

		for _, cell in ipairs(type(mods.forceCells) == "table" and mods.forceCells or {}) do
			if cell and cell.row and cell.col then
				protected[tostring(cell.row) .. ":" .. tostring(cell.col)] = true
			end
		end

		return protected
	end

	self.ensurePayoutTokens = function (self)
		local tokens = self._payoutTokens

		if not tokens then
			tokens = {
				nextId = 0,
				ids = {
					{},
					{},
					{}
				},
				symbols = {
					{},
					{},
					{}
				},
				paid = {}
			}
			self._payoutTokens = tokens
		end

		for r = 1, 3 do
			for c = 1, 3 do
				local symbol = self.grid and self.grid[r] and self.grid[r][c]

				if not tokens.ids[r][c] or tokens.symbols[r][c] ~= symbol then
					tokens.nextId = tokens.nextId + 1
					tokens.ids[r][c] = tokens.nextId
					tokens.symbols[r][c] = symbol
				end
			end
		end

		return tokens
	end

	self.payoutTokenKey = function (self, lineIdx)
		local tokens = self.ensurePayoutTokens(self)
		local cells = LINES[lineIdx]

		if not cells then
			return nil
		end

		local parts = {}

		for i, cell in ipairs(cells) do
			parts[i] = tokens.ids[cell[1]][cell[2]]
		end

		table.sort(parts)

		return table.concat(parts, ":")
	end

	self.recordPaidWinningLines = function (self, lines)
		local tokens = self:ensurePayoutTokens()

		for _, lineIdx in ipairs(lines or {}) do
			local key = self.payoutTokenKey(self, lineIdx)

			if key then
				tokens.paid[key] = true
			end
		end
	end

	self.unpaidWinningLines = function (self, lines)
		local tokens = self:ensurePayoutTokens()
		local out = {}

		for _, lineIdx in ipairs(lines or {}) do
			if not tokens.paid[self.payoutTokenKey(self, lineIdx)] then
				out[#out + 1] = lineIdx
			end
		end

		return out
	end

	self.carryPayoutTokens = function (self, opts)
		local tokens = self.ensurePayoutTokens(self)
		local newIds = {
			{},
			{},
			{}
		}
		local newSymbols = {
			{},
			{},
			{}
		}

		for r = 1, 3 do
			for c = 1, 3 do
				local srcRow = r
				local srcCol = c

				if opts.sources then
					local src = opts.sources[r] and opts.sources[r][c]

					srcRow = src and src[1]
					srcCol = src and src[2]
				elseif opts.dropMap and opts.dropMap[c] and opts.dropMap[c][r] then
					local entry = opts.dropMap[c][r]

					srcRow = not entry.isNew and entry.fromRow or nil
				elseif opts.moved and opts.moved[c] then
					srcRow = nil

					for k, v in pairs(opts.moved[c]) do
						if v == r then
							srcRow = k

							break
						end
					end
				end

				local id = srcRow and srcCol and tokens.ids[srcRow] and tokens.ids[srcRow][srcCol]

				if not id then
					tokens.nextId = tokens.nextId + 1
					id = tokens.nextId
				end

				newIds[r][c] = id
				newSymbols[r][c] = opts.finalGrid[r][c]
			end
		end

		tokens.symbols = newSymbols
		tokens.ids = newIds
	end

	self.swapPayoutTokens = function (self, row, col)
		local tokens = self._payoutTokens

		if not tokens then
			return
		end

		tokens.ids[row][col], tokens.ids[2][2] = tokens.ids[2][2], tokens.ids[row][col]
		tokens.symbols[row][col] = self.grid[row][col]
		tokens.symbols[2][2] = self.grid[2][2]
	end

	self.replacePayoutToken = function (self, row, col)
		local tokens = self:ensurePayoutTokens()

		tokens.nextId = tokens.nextId + 1
		tokens.ids[row][col] = tokens.nextId
		tokens.symbols[row][col] = self.grid[row][col]
	end

	self.queueWitchTorchReroll = function (self, result, waveId)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if self._witchTorchPending or not self.grid or not result or not result.checked or not result.won then
			return false
		end

		local winners = evaluateGridLocal(self.grid)

		if #winners == 0 then
			return false
		end

		if Slot.isJackpotResult(result, winners, self.grid) then
			return false, "jackpot"
		end

		local protectedCells = {}

		for _, lineIdx in ipairs(winners) do
			for _, cell in ipairs(LINES[lineIdx]) do
				protectedCells[cell[1] .. ":" .. cell[2]] = true
			end
		end

		local goldenCell = self._coreSpinMods and self._coreSpinMods.goldenCell

		for r = 1, 3 do
			for c = 1, 3 do
				local symbol = self.grid[r][c]

				if symbol == JOKER or symbol == "J" or (goldenCell and tonumber(goldenCell.row) == r and tonumber(goldenCell.col) == c) then
					protectedCells[r .. ":" .. c] = true
				end
			end
		end

		self._witchTorchPending = {
			protectedCells = protectedCells,
			waveId = tonumber(waveId or 0) or 0
		}

		return true
	end

	self.resolveWitchTorchReroll = function (self)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		local pending = self._witchTorchPending

		if not pending or not self.result or not self.result.awarded then
			return false
		end

		if self.spin.active or self:isNudging() or (self.result.winSeq and self.result.winSeq.active) or self._copycapPending or self._cellIconMorph or self._cellIconMorphImpactDelay or (self._doubleLedgerCascade and self._doubleLedgerCascade.active) or (self._luckyNail and self._luckyNail.active) or (self.ui and self.ui._preSpinSeq and self.ui._preSpinSeq.active) then
			return false
		end

		local plan = pending.plan

		if plan then
			if (pending.burnT or 0) < (pending.burnDur or 0) then
				return false
			end
		else
			plan = {
				finalGrid = {
					{},
					{},
					{}
				},
				sources = {
					{},
					{},
					{}
				}
			}

			local jokerChance = tonumber(self._coreSpinMods and self._coreSpinMods.jokerChance or 0) or 0
			local changed = {}

			for r = 1, 3 do
				for c = 1, 3 do
					if pending.protectedCells[r .. ":" .. c] then
						plan.finalGrid[r][c] = self.grid[r][c]
						plan.sources[r][c] = {
							r,
							c
						}
					else
						plan.finalGrid[r][c] = maybeJoker(jokerChance)
						changed[#changed + 1] = {
							r,
							c,
							self.grid[r][c],
							plan.finalGrid[r][c]
						}
					end
				end
			end

			pending.burnT = 0
			pending.burnDur = 0
			pending.plan = plan

			if type(self.onWitchTorchBurn) == "function" then
				local ok, dur = pcall(self.onWitchTorchBurn, changed, pending)

				pending.burnDur = ok and math.max(0, tonumber(dur) or 0) or 0
			end

			if pending.burnDur > 0 then
				return false
			end
		end

		self._witchTorchPending = nil
		self:carryPayoutTokens(plan)
		self._payoutTokens.torchUsed = true
		self.grid = plan.finalGrid

		for i, reel in ipairs(self.reels or {}) do
			reel.finalSymbols = {
				self.grid[1][i],
				self.grid[2][i],
				self.grid[3][i]
			}
		end

		local winners, firstSymbol, symbolsByLine = evaluateGridLocal(self.grid)
		local unpaid = self:unpaidWinningLines(winners)

		self.result = {
			awarded = false,
			checked = true,
			fxStarted = false,
			_witchTorchReroll = true,
			_corePostEvaluateComplete = true,
			hd = 0.35,
			ht = 0,
			highlightActive = false,
			won = #unpaid > 0,
			winningLines = unpaid,
			newWinningLines = unpaid,
			allWinningLinesAfterTorch = winners,
			symbolsByLine = symbolsByLine,
			symbol = (unpaid[1] and symbolsByLine[unpaid[1]]) or firstSymbol,
			_winPityWaveId = self.result._winPityWaveId,
			_jackpot = Slot.isJackpotResult(self.result, winners, self.grid)
		}
		self.previousWinningLines = winners

		if type(self.onWitchTorchComplete) == "function" then
			pcall(self.onWitchTorchComplete, self.result)
		end

		if #unpaid > 0 then
			self.recordPaidWinningLines(self, unpaid)

			if type(self.onWin) == "function" then
				pcall(self.onWin, self.result)
			end

			self.result.fxStarted = true
			self.result.highlightActive = true
		end

		self.result.awarded = true

		return true
	end

	self.canRotateTricksterCube = function (self)
		if not self.grid or not self.result or not self.result.checked or self._witchTorchPending then
			return false
		end

		if self.hasJackpotResult(self) then
			return false
		end

		if (self.spin and self.spin.active) or self:isNudging() then
			return false
		end

		if self.result.winSeq and self.result.winSeq.active then
			return false
		end

		if self._doubleLedgerCascade or self._doubleLedgerCascadePending or self._luckyNail or self._copycapPending or self._cellIconMorph or self._cellIconMorphImpactDelay then
			return false
		end

		if self.ui and self.ui._preSpinSeq and self.ui._preSpinSeq.active then
			return false
		end

		return true
	end

	self.rotateTricksterCube = function (self, dirRow, dirCol)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if not self.canRotateTricksterCube(self) then
			return nil
		end

		local plan = require("src.game.cores").trickster_cube.plan(self.grid, dirRow, dirCol)

		if not plan then
			return nil
		end

		if self.result.awarded then
			self:recordPaidWinningLines(self.result.newWinningLines or self.result.winningLines)
		end

		local keysBefore = {}
		local winners = evaluateGridLocal(self.grid)

		for _, lineIdx in ipairs(winners) do
			keysBefore[lineIdx] = self.payoutTokenKey(self, lineIdx)
		end

		self:carryPayoutTokens(plan)
		self.grid = plan.finalGrid
		self._payoutTokens.cubeUsed = true

		local goldenCell = self._coreSpinMods and self._coreSpinMods.goldenCell
		local grow = goldenCell and tonumber(goldenCell.row)
		local gcol = goldenCell and tonumber(goldenCell.col)

		if goldenCell and grow and gcol and plan.row <= grow and grow <= plan.row + 1 and plan.col <= gcol and gcol <= plan.col + 1 then
			goldenCell.col = plan.col + 1 - (grow - plan.row)
			goldenCell.row = plan.row + gcol - plan.col
		end

		for i, reel in ipairs(self.reels or {}) do
			reel.finalSymbols = {
				self.grid[1][i],
				self.grid[2][i],
				self.grid[3][i]
			}
		end

		local newWinners, firstSymbol, symbolsByLine = evaluateGridLocal(self.grid)
		local newLines = {}

		for _, lineIdx in ipairs(newWinners) do
			if keysBefore[lineIdx] ~= self.payoutTokenKey(self, lineIdx) then
				newLines[#newLines + 1] = lineIdx
			end
		end

		self.result = {
			awarded = false,
			checked = true,
			fxStarted = false,
			_tricksterCube = true,
			_corePostEvaluateComplete = true,
			hd = 0.35,
			ht = 0,
			highlightActive = false,
			won = #newLines > 0,
			winningLines = newLines,
			newWinningLines = newLines,
			allWinningLinesAfterCube = newWinners,
			symbolsByLine = symbolsByLine,
			symbol = (newLines[1] and symbolsByLine[newLines[1]]) or firstSymbol,
			_winPityWaveId = self.result._winPityWaveId,
			_jackpot = Slot.isJackpotResult(self.result, newWinners, self.grid)
		}
		self.previousWinningLines = newWinners

		if type(self.onTricksterCubeComplete) == "function" then
			pcall(self.onTricksterCubeComplete, self.result)
		end

		if #newLines > 0 then
			self.recordPaidWinningLines(self, newLines)

			if type(self.onWin) == "function" then
				pcall(self.onWin, self.result)
			end

			self.result.fxStarted = true
			self.result.highlightActive = true
		end

		self.result.awarded = true

		return self.result
	end

	self.evaluateWin = function (self)
		local winningLines, symbol, symbolsByLine = evaluateGridLocal(self.grid)

		self.result.symbol = symbol
		self.result.symbolsByLine = symbolsByLine
		self.result.checked = true
		self.result.won = #winningLines > 0
		self.result.winningLines = winningLines
		self.result._jackpot = Slot.isJackpotResult(self.result, winningLines, self.grid)
		self:ensurePayoutTokens()
		self.previousWinningLines = winningLines

		return self.result
	end

	self.startDoubleLedgerCascade = function (self, lineIds)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if self._witchTorchPending then
			return false, "witch_torch"
		end

		local lines = type(lineIds) == "table" and lineIds or {
			lineIds
		}
		local validLines = {}
		local seen = {}

		for _, rawId in ipairs(lines) do
			local lineId = math.floor(tonumber(rawId or 0) or 0)

			if LINES[lineId] and not seen[lineId] then
				seen[lineId] = true
				table.insert(validLines, lineId)
			end
		end

		if #validLines == 0 or not self.grid then
			return false, "bad_line"
		end

		if self._doubleLedgerCascade and self._doubleLedgerCascade.active then
			return false, "active"
		end

		self.result._jackpot = self.hasJackpotResult(self)

		local oldGrid = {}
		local finalGrid = {}

		for r = 1, 3 do
			oldGrid[r] = {}
			finalGrid[r] = {}

			for c = 1, 3 do
				oldGrid[r][c] = self.grid[r][c]
			end
		end

		local targetCells = {}
		local cellsByCol = {}

		for _, lineIdx in ipairs(validLines) do
			for _, cell in ipairs(LINES[lineIdx]) do
				targetCells[tostring(cell[1]) .. ":" .. tostring(cell[2])] = true
				cellsByCol[cell[2]] = cellsByCol[cell[2]] or {}
				cellsByCol[cell[2]][cell[1]] = true
			end
		end

		local dropMap = {}
		local jokerChance = tonumber(self._coreSpinMods and self._coreSpinMods.jokerChance or 0) or 0

		for col = 1, 3 do
			dropMap[col] = {}

			local targets = cellsByCol[col]

			if targets then
				local nextRow = 3

				for row = 3, 1, -1 do
					if not targets[row] then
						finalGrid[nextRow][col] = oldGrid[row][col]
						dropMap[col][nextRow] = {
							isNew = false,
							fromRow = row
						}
						nextRow = nextRow - 1
					end
				end

				for row = 1, nextRow do
					finalGrid[row][col] = maybeJoker(jokerChance)
					dropMap[col][row] = {
						isNew = true,
						fromRow = row - nextRow
					}
				end
			else
				for row = 1, 3 do
					finalGrid[row][col] = oldGrid[row][col]
				end
			end
		end

		local beforeWinningLines = evaluateGridLocal(oldGrid)

		self._doubleLedgerCascade = {
			dropDur = 0.54,
			dropContactRatio = 0.76,
			dropStagger = 0.075,
			dropTravelDur = 0.42,
			vanishDur = 0.3,
			phase = "vanish",
			active = true,
			impactDur = 0.12,
			t = 0,
			dropImpactPlayed = {},
			lineId = validLines[1],
			lineIds = validLines,
			targetCells = targetCells,
			oldGrid = oldGrid,
			finalGrid = finalGrid,
			dropMap = dropMap,
			beforeWinningLines = beforeWinningLines
		}

		return true
	end

	self.drawBlastIncoming = function (self, pending, waveId)
		if pending then
			return pickWeightedSymbol(pending)
		end

		local jokerChance = self._coreSpinMods and self._coreSpinMods.jokerChance

		if jokerChance == nil then
			jokerChance = require("src.game.cores").getJokerChance(waveId)
		end

		return maybeJoker(jokerChance)
	end

	self.prepareOracleHandMirror = function (self, waveId)
		if not self.grid or (self.spin and self.spin.active) or self:isNudging() or self._witchTorchPending or self._copycapPending or self._cellIconMorph or (self._doubleLedgerCascade and self._doubleLedgerCascade.active) or require("src.game.stone").blocksAssists(self) or self.hasJackpotResult(self) then
			return nil
		end

		return require("src.game.cores").oracle_hand_mirror.prepare(waveId, function ()
			return self:drawBlastIncoming(nil, waveId)
		end)
	end

	self.startBlast = function (self, symbol, opts)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		opts = opts or {}

		if self._witchTorchPending then
			return false, "witch_torch"
		end

		if self.ui and self.ui._preSpinSeq and self.ui._preSpinSeq.active then
			return false, "core_activation"
		end

		if self.spin and self.spin.active then
			return false, "spinning"
		end

		if self._doubleLedgerCascade and self._doubleLedgerCascade.active then
			return false, "double_ledger_cascade"
		end

		if self._luckyNail and self._luckyNail.active then
			return false, "lucky_nail"
		end

		if self.result and self.result._luckyNailResolved then
			return false, "lucky_nail_resolved"
		end

		if self._copycapPending or self._cellIconMorph then
			return false, "copycap"
		end

		if self.hasJackpotResult(self) and not opts.burstberry then
			return false, "jackpot"
		end

		if not self.grid then
			return false, "no_grid"
		end

		local machines = require("src.game.machines")

		if opts.burstberry then
			if not require("src.game.cores").burstberry.canUse(self.grid, symbol, opts.waveId) then
				return false, "burstberry"
			end

			opts = {
				burstberry = true,
				waveId = opts.waveId,
				origin = opts.origin,
				fuseDur = opts.fuseDur
			}
		end

		if opts.row then
			if not machines.blastableRow(self.grid, tonumber(opts.row)) then
				return false, "not_blastable"
			end
		elseif not machines.blastable(self.grid, symbol, opts) then
			return false, "not_blastable"
		end

		local waveId = opts.waveId or (self._coreSpinMods and self._coreSpinMods.oracleHandMirror and self._coreSpinMods.oracleHandMirror.waveId)
		local oraclePlan = (not opts.cleanPowder and not opts.burstberry and self:prepareOracleHandMirror(waveId)) or nil
		local planOpts = {}

		for k, v in pairs(opts) do
			planOpts[k] = v
		end

		planOpts.firstIncomingByCol = oraclePlan and oraclePlan.firstIncomingByCol or nil

		local plan = machines.planBlast(self.grid, symbol, function (_, _, incoming)
			return self:drawBlastIncoming(incoming, waveId)
		end, planOpts)

		if plan.primaryRemoved <= 0 then
			return false, "no_targets"
		end

		if not opts.burstberry and not opts.keg then
			local noteSymbol = symbol

			if opts.row then
				local originSymbol = opts.origin and plan.oldGrid[tonumber(opts.origin.row)] and plan.oldGrid[tonumber(opts.origin.row)][tonumber(opts.origin.col)]

				if not machines.BLAST_SYMBOLS[originSymbol] then
					noteSymbol = nil

					for c = 1, 3 do
						local cellSymbol = plan.oldGrid[tonumber(opts.row)] and plan.oldGrid[tonumber(opts.row)][c]

						if machines.BLAST_SYMBOLS[cellSymbol] then
							noteSymbol = cellSymbol

							break
						end
					end
				end
			end

			if noteSymbol then
				require("src.game.cores").spore_shroom.noteBlast(waveId, noteSymbol)
			end
		end

		if not opts.burstberry then
			require("src.game.cores").oracle_hand_mirror.consume(waveId)
		end

		if opts.burstberry then
			require("src.game.cores").burstberry.consume(waveId)
		end

		local landCols = {}
		local lastLandCol = nil

		for c = 1, 3 do
			for r = 1, 3 do
				if plan.targetCells[tostring(r) .. ":" .. tostring(c)] then
					landCols[c] = true
					lastLandCol = c
				end
			end
		end

		local popCells = {}

		for key in pairs(plan.targetCells) do
			local a, b = key:match("^(%d+):(%d+)$")

			if a then
				table.insert(popCells, {
					row = tonumber(a),
					col = tonumber(b),
					key = key
				})
			end
		end

		local originRow = opts and opts.origin and tonumber(opts.origin.row)
		local originCol = opts and opts.origin and tonumber(opts.origin.col)

		table.sort(popCells, function (a, b)
			local da = (originRow and originCol and (a.row - originRow) ^ 2 + (a.col - originCol) ^ 2) or 0
			local db = (originRow and originCol and (b.row - originRow) ^ 2 + (b.col - originCol) ^ 2) or 0

			if da ~= db then
				return da < db
			end

			if a.row ~= b.row then
				return a.row < b.row
			end

			return a.col < b.col
		end)

		local popGap = #popCells > 1 and math.max(0.085, math.min(0.15, 0.42 / (#popCells - 1))) or 0
		local delays = {}
		local extraKey = opts.extraCell and tostring(opts.extraCell.row) .. ":" .. tostring(opts.extraCell.col) or nil

		for i, cell in ipairs(popCells) do
			if cell.key == extraKey then
				table.insert(popCells, table.remove(popCells, i))

				break
			end
		end

		local maxDelay = 0

		for i, cell in ipairs(popCells) do
			if cell.key ~= extraKey then
				cell.delay = (opts.row and originCol and math.abs(cell.col - originCol) * popGap) or (i - 1) * popGap
			else
				cell.delay = maxDelay + popGap
			end

			maxDelay = math.max(maxDelay, cell.delay)
			delays[cell.key] = cell.delay
		end

		local popDur = 0.3

		self._doubleLedgerCascade = {
			dropDur = 0.54,
			dropContactRatio = 0.76,
			dropStagger = 0.075,
			dropTravelDur = 0.42,
			t = 0,
			phase = "fuse",
			impactDur = 0.12,
			kind = "blast",
			active = true,
			fuseDur = tonumber(opts and opts.fuseDur) or 0.4,
			popOrder = popCells,
			popDelay = delays,
			popGap = popGap,
			popDur = popDur,
			vanishDur = (#popCells > 0 and popCells[#popCells].delay or 0) + popDur,
			dropImpactPlayed = {},
			symbol = symbol,
			selectedSymbol = symbol,
			waveId = tonumber(waveId) or 0,
			burstberry = opts.burstberry == true,
			greatExplosion = opts.greatExplosion == true or opts.isGreatExplosion == true,
			primaryTargetCells = plan.primaryTargetCells,
			row = opts.row and tonumber(opts.row) or nil,
			originCol = originCol,
			extraCell = opts.extraCell,
			rise = opts.rise == true,
			targetCells = plan.targetCells,
			oldGrid = plan.oldGrid,
			finalGrid = plan.finalGrid,
			dropMap = plan.dropMap,
			moved = plan.moved,
			removed = plan.removed,
			primaryRemoved = plan.primaryRemoved,
			selectedCount = plan.primaryRemoved,
			protectedCell = plan.protectedCell,
			landCols = landCols,
			lastLandCol = lastLandCol,
			beforeWinningLines = evaluateGridLocal(plan.oldGrid)
		}

		quest.onBlastUsed()

		if opts.keg then
			require("src.game.run_report").note("blast", symbol, "keg")
		else
			require("src.game.run_report").note("blast", symbol)
		end

		if not opts.keg and not opts.burstberry then
			require("src.game.achievements").onAssist()
		end

		return true, "started"
	end

	self.carryGoldenCellThroughBlast = function (self, cascade)
		local mods = self._coreSpinMods
		local goldenCell = mods and mods.goldenCell

		if not goldenCell or not cascade then
			return
		end

		local rowNum = tonumber(goldenCell.row)
		local colNum = tonumber(goldenCell.col)
		local newRow = cascade.moved and colNum and cascade.moved[colNum] and cascade.moved[colNum][rowNum]

		if not newRow then
			mods.goldenCell = nil
		else
			goldenCell.row = newRow
		end
	end

	self.completeBlast = function (self, cascade, allWinningLines, newRewardLines, symbolsByLine, symbol)
		cascade.resolved = true

		if cascade.burstberry then
			self.result = {
				checked = true,
				won = true,
				_burstberryBaseCount = 2,
				_burstberry = true,
				winningLines = {
					0
				},
				newWinningLines = {
					0
				},
				symbol = cascade.selectedSymbol,
				symbolsByLine = {
					[0] = cascade.selectedSymbol
				},
				_winPityWaveId = self.result and self.result._winPityWaveId
			}
			newRewardLines = {
				0
			}
			symbolsByLine = self.result.symbolsByLine
			symbol = cascade.selectedSymbol
		else
			self.result._burstberry = nil
			self.result._burstberryBaseCount = nil
		end

		cascade.newRewardWinningLines = newRewardLines

		local result = self.result

		result.checked = true
		result.won = #newRewardLines > 0
		result.winningLines = newRewardLines
		result.newWinningLines = newRewardLines
		result.allWinningLinesAfterNudge = allWinningLines
		result._jackpot = not cascade.burstberry and Slot.isJackpotResult(result, allWinningLines, self.grid)
		result.symbol = newRewardLines[1] and symbolsByLine[newRewardLines[1]] or symbol
		result.symbolsByLine = symbolsByLine
		result.awarded = false
		result.fxStarted = false
		result.highlightActive = false
		result.ht = 0
		result.winSeq = nil
		result.visibleWinningLines = nil
		result._blast = true
		self.previousWinningLines = allWinningLines

		if not cascade.burstberry then
			require("src.game.achievements").onBlast(cascade.removed, #newRewardLines)
		end

		if type(self.onBlastComplete) == "function" then
			pcall(self.onBlastComplete, self.result, #newRewardLines > 0, {
				blastEvent = cascade,
				symbol = cascade.symbol
			})
		end

		if #newRewardLines > 0 and type(self.onWin) == "function" then
			self:recordPaidWinningLines(result.newWinningLines or result.winningLines)
			pcall(self.onWin, self.result)
			result.awarded = true
		end
	end

	self.annotateNudgePlan = function (self, plan, opts)
		local tokens = self:ensurePayoutTokens()

		plan.outgoingTokens = {}

		for _, cell in ipairs(plan.outgoingCells or {}) do
			plan.outgoingTokens[#plan.outgoingTokens + 1] = {
				id = tokens.ids[cell.row][cell.col],
				symbol = plan.oldGrid[cell.row][cell.col],
				row = cell.row,
				col = cell.col
			}
		end

		plan.waveId = opts and opts.waveId
		plan.spinKey = opts and opts.spinKey
		plan.spentNudge = not (opts and (opts.spentNudge == false or opts.isReboundAxisFollowup == true or opts.automatic == true))

		if plan.cycle then
			tokens.cycleUsed = true
		end
	end

	self.restoreStoppedReels = function (self)
		local cols = (self.ui and self.ui.slot and self.ui.slot.cols) or 3

		self.reels = self.reels or {}

		for col = 1, cols do
			if not self.reels[col] then
				local grid = self.grid or {}
				local finalSymbols = {
					grid[1] and grid[1][col],
					grid[2] and grid[2][col],
					grid[3] and grid[3][col]
				}

				self.reels[col] = {
					spinning = false,
					state = "stopped",
					t = 0,
					speed = 0,
					pos = 0,
					finalSymbols = finalSymbols,
					targetFinalSymbols = {
						finalSymbols[1],
						finalSymbols[2],
						finalSymbols[3]
					},
					hit = {
						squashY = 1,
						amp = 0.2,
						dur = 0.5,
						t = 0,
						squashX = 1,
						offset = 0,
						active = false
					}
				}
			end
		end
	end

	self.nudgeColumn = function (self, col, opts)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if self._witchTorchPending then
			return false, "witch_torch"
		end

		col = tonumber(col)

		if not col or col ~= math.floor(col) or col < 1 or col > (self.ui and self.ui.slot and self.ui.slot.cols or 0) then
			return false, "bad_col"
		end

		if self.ui and self.ui._preSpinSeq and self.ui._preSpinSeq.active and not self:canNudgeBeforeCopycap() then
			return false, "core_activation"
		end

		if self.spin and self.spin.active then
			return false, "spinning"
		end

		if self._doubleLedgerCascade and self._doubleLedgerCascade.active then
			return false, "double_ledger_cascade"
		end

		if self._luckyNail and self._luckyNail.active then
			return false, "lucky_nail"
		end

		if self.result and self.result._luckyNailResolved then
			return false, "lucky_nail_resolved"
		end

		if self.hasJackpotResult(self) then
			return false, "jackpot"
		end

		if not self.grid then
			return false, "no_grid"
		end

		if not self.reels or not self.reels[col] then
			return false, "no_reel"
		end

		for _, reel in ipairs(self.reels) do
			if reel.nudge and reel.nudge.active then
				return false, "nudge_active"
			end
		end

		if quest and quest.onNudgeUsed then
			quest.onNudgeUsed()
		end

		local buttons = (self.ui and self.ui.nudgeButtons) or {}
		local dur = tonumber(buttons.reelAnimDurSec or 0.18) or 0.18

		if dur <= 0 then
			dur = 0.01
		end

		local preview = self._resonoscopeNudgePreview
		local jesterCandle = require("src.game.cores").jester_candle
		local waveId = opts and opts.waveId

		local plan = require("src.game.machines").planNudge(self.grid, col, function (forCol)
			local symbol = nil

			if waveId then
				symbol = jesterCandle.incoming(forCol, waveId, opts)
			end

			if symbol then
				return symbol
			end

			local fallback = preview and tonumber(preview.col) == forCol and preview.symbol or nil

			if opts and (opts.direction == -1 or opts.axis == "horizontal" or opts.axis == "row") and (fallback == "Joker" or fallback == "J") then
				fallback = nil
			end

			return fallback or pickWeightedSymbol()
		end, opts)

		self:annotateNudgePlan(plan, opts)

		if waveId then
			jesterCandle.consume(plan, waveId)
		end

		self._resonoscopeNudgePreview = nil

		local _, _, symbolsByLineBefore = evaluateGridLocal(self.grid)

		plan.winningSymbolsBefore = symbolsByLineBefore
		plan.kind = "nudge"
		plan.active = true
		plan.t = 0
		plan.dur = dur
		plan.ownerCol = col
		plan.oldSymbols = plan.oldSymbolsByCol[col]
		plan.newSymbol = plan.newSymbolsByCol[col]
		plan.isReboundAxisFollowup = opts and opts.isReboundAxisFollowup == true
		self.reels[col].nudge = plan

		for _, c2 in ipairs(plan.columns) do
			if c2 ~= col then
				self.reels[c2].nudge = {
					active = true,
					t = 0,
					kind = "nudge",
					dur = dur,
					ownerCol = col,
					direction = plan.direction,
					cycle = plan.cycle,
					oldSymbols = plan.oldSymbolsByCol[c2],
					newSymbol = plan.newSymbolsByCol[c2]
				}
			end
		end

		if not plan.isReboundAxisFollowup then
			require("src.game.run_report").note("nudge", col)
			require("src.game.achievements").onAssist()
		else
			require("src.game.run_report").note("nudge", col, "followup")
		end

		return true, "started"
	end

	self.startMagicLampShift = function (self, found)
		if require("src.game.stone").blocksAssists(self) then
			return false, "stone"
		end

		if not found or not found.col or not self.grid or not self.result or self.result.won == true then
			return false
		end

		if self._doubleLedgerCascade or self._copycapPending or self._cellIconMorph then
			return false
		end

		for _, reel in ipairs(self.reels or {}) do
			if reel.nudge and reel.nudge.active then
				return false
			end
		end

		local lamp = require("src.game.cores").magic_lamp.find(self.grid, self._coreSpinMods and self._coreSpinMods.goldenCell)

		if not lamp then
			return false
		end

		local col = lamp.col

		if not self.reels[col] then
			return false
		end

		local plan = require("src.game.machines").planNudge(self.grid, col, function ()
			return pickWeightedSymbol()
		end, {
			direction = lamp.direction
		})
		local mlTiming = require("src.game.cores").magic_lamp.TIMING

		plan.kind = "magic_lamp"
		plan.active = true
		plan.t = -mlTiming.lead
		plan.dur = mlTiming.slide
		plan.antic = mlTiming.antic
		plan.anticRows = mlTiming.anticRows
		plan.ownerCol = col
		plan.oldSymbols = plan.oldSymbolsByCol[col]
		plan.newSymbol = plan.newSymbolsByCol[col]
		self.reels[col].nudge = plan
		self.spin.active = true

		if type(self.onMagicLampStart) == "function" then
			pcall(self.onMagicLampStart)
		end

		return true
	end

	self.completeMagicLampShift = function (self, nudge)
		self.spin.active = false
		self:evaluateWin()

		local result = self.result

		result.newWinningLines = result.winningLines
		result.visibleWinningLines = nil
		result.winSeq = nil
		result.highlightActive = false
		result.fxStarted = false
		result.awarded = false
		result._magicLampShifted = true
		result._corePostEvaluateComplete = true
		result._completedCoreRespinKey = "MagicLamp"
		self.previousWinningLines = result.winningLines

		if type(self.onPostEvaluate) == "function" then
			pcall(self.onPostEvaluate, result)
		end

		if result.won and not result.awarded then
			self:recordPaidWinningLines(result.newWinningLines or result.winningLines)

			if type(self.onWin) == "function" then
				pcall(self.onWin, result)
			end

			result.awarded = true
		end

		if result.won and not result.fxStarted then
			result.fxStarted = true
			result.ht = 0
			result.highlightActive = true
		end

		if type(self.onSpinEnd) == "function" then
			pcall(self.onSpinEnd, result)
		end
	end

	playStopSfx = function (self, reel, col)
		if not reel or reel._stopSfxPlayed then
			return
		end

		local sfx = nil

		if not (self.ui and self.ui.pauseOverlayState and self.ui.pauseOverlayState.active) then
			sfx = reel.stopSfx or self.reelStopSfx
		end

		if sfx then
			local volume = (self.ui and self.ui.menuSettings and self.ui.menuSettings.sfxVolume) or 1

			if sfx.setVolume then
				sfx:setVolume(volume * (reel.stopSfxVolumeMul or 1))
			end

			if sfx.setPitch then
				sfx:setPitch(reel.stopSfxPitch or 1.35)
			end

			if sfx.isPlaying and sfx:isPlaying() then
				sfx:stop()
			end

			if sfx.play then
				sfx:play()
			end
		end

		if reel.onImpact and not reel._impactCallbackPlayed then
			pcall(reel.onImpact, col)
			reel._impactCallbackPlayed = true
		end

		reel._stopSfxPlayed = true
	end

	easeOutQuad = function (t)
		return 1 - (1 - t) * (1 - t)
	end

	easeOutCubic = function (t)
		t = 1 - t

		return 1 - t * t * t
	end

	easeOutQuart = function (t)
		t = 1 - t

		return 1 - t * t * t * t
	end

	easeInOutQuad = function (t)
		if t >= 0.5 then
			return 1 - (-2 * t + 2) * (-2 * t + 2) / 2
		else
			return 2 * t * t
		end
	end

	self.update = function (self, dt)
		local witchTorch = self._witchTorchPending

		if witchTorch and witchTorch.plan and witchTorch.burnT then
			witchTorch.burnT = witchTorch.burnT + (dt or 0)
		end

		if self.result and self.result.highlightActive then
			self.result.ht = (self.result.ht or 0) + dt

			if self.result.ht >= (self.result.hd or 0.35) then
				self.result.highlightActive = false
			end
		end

		local cascade = self._doubleLedgerCascade

		if cascade and cascade.active then
			cascade.t = (cascade.t or 0) + (dt or 0)

			if cascade.phase == "fuse" then
				if cascade.t >= (cascade.fuseDur or 0.4) then
					cascade.phase = "vanish"
					cascade.t = 0

					if type(self.onBlastBurst) == "function" then
						pcall(self.onBlastBurst, cascade)
					end
				end
			elseif cascade.phase == "vanish" then
				if cascade.t >= (cascade.vanishDur or 0.3) then
					cascade.phase = "drop"
					cascade.t = 0
					self:carryPayoutTokens(cascade)
					self.grid = cascade.finalGrid

					if cascade.kind == "blast" then
						self:carryGoldenCellThroughBlast(cascade)
					end

					self:resolveGoldenLeverCell(self.grid)

					for col = 1, (self.ui.slot.cols or 3) do
						local reel = self.reels and self.reels[col]

						if reel then
							reel.finalSymbols = {
								self.grid[1] and self.grid[1][col],
								self.grid[2] and self.grid[2][col],
								self.grid[3] and self.grid[3][col]
							}
						end
					end
				end
			elseif cascade.phase == "drop" then
				local travelDur = cascade.dropTravelDur or 0.42
				local stagger = cascade.dropStagger or 0.075
				local contactRatio = cascade.dropContactRatio or 0.76
				local cols = self.ui.slot.cols or 3
				local lastCol = cascade.kind == "blast" and (cascade.lastLandCol or cols) or cols

				for col = 1, cols do
					local impactTime = (col - 1) * stagger + travelDur * contactRatio
					local landed = nil

					if cascade.kind ~= "blast" then
						landed = true
					else
						landed = cascade.landCols and cascade.landCols[col]
					end

					if cascade.t >= impactTime and not cascade.dropImpactPlayed[col] then
						cascade.dropImpactPlayed[col] = true

						local reel = landed and self.reels and self.reels[col]

						if reel then
							reel.hit = reel.hit or {}
							reel.hit.active = true
							reel.hit.t = 0
							reel.hit.dur = 0.24
							reel.hit.amp = (cascade.rise and -1 or 1) * (0.15 + (col == lastCol and 0.04 or 0))
							reel.hit.offset = 0
							reel.hit.squashX = 1
							reel.hit.squashY = 1
						end

						if landed and type(self.onDoubleLedgerDropImpact) == "function" then
							pcall(self.onDoubleLedgerDropImpact, col, col == lastCol)
						end
					end
				end

				if cascade.t >= (cascade.dropDur or 0.54) then
					cascade.phase = "impact"
					cascade.t = 0
				end
			elseif cascade.phase == "impact" then
				if cascade.t >= (cascade.impactDur or 0.12) then
					local winners, firstSymbol, symbolsByLine = evaluateGridLocal(self.grid)
					local beforeSet = {}

					for _, lineIdx in ipairs(cascade.beforeWinningLines or {}) do
						beforeSet[lineIdx] = true
					end

					local function lineMoved(lineIdx)
						local cells = LINES[lineIdx]

						if not cells then
							return false
						end

						for _, cell in ipairs(cells) do
							local entry = cascade.dropMap and cascade.dropMap[cell[2]] and cascade.dropMap[cell[2]][cell[1]]

							if entry and (entry.isNew or entry.fromRow ~= cell[1]) then
								return true
							end
						end

						return false
					end

					local newLines = {}

					for _, lineIdx in ipairs(winners) do
						if not beforeSet[lineIdx] or lineMoved(lineIdx) then
							table.insert(newLines, lineIdx)
						end
					end

					if self._payoutTokens and self._payoutTokens.cycleUsed then
						newLines = self:unpaidWinningLines(newLines)
					end

					local symbol = (newLines[1] and symbolsByLine[newLines[1]]) or firstSymbol

					if cascade.kind == "blast" then
						cascade.active = false
						self._doubleLedgerCascade = nil
						self.completeBlast(self, cascade, winners, newLines, symbolsByLine, symbol)
					else
						local newResult = {
							awarded = false,
							checked = true,
							fxStarted = false,
							_doubleLedgerCascade = true,
							hd = 0.35,
							ht = 0,
							highlightActive = false,
							won = #newLines > 0,
							winningLines = newLines,
							newWinningLines = newLines,
							allWinningLinesAfterCascade = winners,
							symbol = symbol,
							symbolsByLine = symbolsByLine,
							_jackpot = (self.result and self.result._jackpot == true) or false
						}

						newResult._jackpot = Slot.isJackpotResult(newResult, winners, self.grid)
						self.previousWinningLines = winners
						self.result = newResult
						cascade.active = false
						self._doubleLedgerCascade = nil

						if #winners > 0 then
							local winnersCopy = {}

							for i, lineIdx in ipairs(winners) do
								winnersCopy[i] = lineIdx
							end

							self._doubleLedgerCascadePending = {
								chained = true,
								lineId = winnersCopy[1],
								lineIds = winnersCopy
							}
						end

						if type(self.onDoubleLedgerCascadeComplete) == "function" then
							pcall(self.onDoubleLedgerCascadeComplete, newResult)
						end
					end
				end
			end
		end

		for col = 1, self.ui.slot.cols do
			local reel = self.reels[col]

			if reel and reel.spinSpark then
				if reel.spinning and (reel.state == "accelerate" or reel.state == "cruise") then
					reel.spinSpark.t = (reel.spinSpark.t or 0) + dt
				else
					reel.spinSpark = nil
				end
			end

			if reel and reel.hit and reel.hit.active then
				local hit = reel.hit

				hit.t = (hit.t or 0) + dt

				local dur = hit.dur or 0.35

				if hit.t >= dur then
					hit.active = false
					hit.offset = 0
					hit.squashX = 1
					hit.squashY = 1
				else
					local progress = math.max(0, math.min(1, hit.t / dur))
					local amp = hit.amp or 0.35

					if progress < 0.3 then
						local k = progress / 0.3

						k = k * k
						hit.offset = amp * k
						hit.squashX = 1 + 0.2 * k * 0.5
						hit.squashY = 1 - 0.2 * k
					elseif progress < 0.65 then
						local u = (progress - 0.3) / 0.35
						local v = 1 - (1 - u) * (1 - u) * (1 - u)
						local w = math.sin(u * math.pi) * 0.15

						hit.offset = (1 - v) * amp - w * amp
						hit.squashX = 1 - (1 - u) * 0.23
						hit.squashY = 1 + (1 - u) * 0.23 * 0.4
					else
						local u = (progress - 0.65) / 0.35
						local v = 1 - (1 - u) * (1 - u) * (1 - u) * (1 - u)

						hit.offset = hit.offset * (1 - v)
						hit.squashX = 1 + (hit.squashX - 1) * (1 - v)
						hit.squashY = 1 + (hit.squashY - 1) * (1 - v)
					end
				end
			end

			local cellMorph = reel and reel.cellMorph

			if cellMorph and cellMorph.active and cellMorph.phase == "impact" then
				cellMorph.t = (cellMorph.t or 0) + dt

				if cellMorph.t >= (cellMorph.impactDur or 0.3) then
					reel.cellMorph = nil
				end
			end
		end

		for col = 1, self.ui.slot.cols do
			local reel = self.reels[col]
			local nudge = reel and reel.nudge

			if nudge and nudge.active and (not nudge.ownerCol or nudge.ownerCol == col) then
				nudge.t = (nudge.t or 0) + dt

				for _, c2 in ipairs(nudge.columns or {
					col
				}) do
					local other = self.reels[c2]

					if other and other.nudge then
						other.nudge.t = nudge.t
					end
				end

				if nudge.t >= (nudge.dur or 0.18) then
					self:carryPayoutTokens(nudge)
					self.grid = nudge.finalGrid

					local nudgedCols = {}

					for _, c2 in ipairs(nudge.columns) do
						nudgedCols[c2] = true

						if self.reels[c2] then
							self.reels[c2].finalSymbols = {
								self.grid[1][c2],
								self.grid[2][c2],
								self.grid[3][c2]
							}
							self.reels[c2].nudge = nil
						end
					end

					local mods = self._coreSpinMods
					local goldenCell = mods and mods.goldenCell

					if goldenCell and nudgedCols[tonumber(goldenCell.col)] then
						local newRow = nudge.moved and nudge.moved[tonumber(goldenCell.col)] and nudge.moved[tonumber(goldenCell.col)][tonumber(goldenCell.row)]

						if not newRow then
							mods.goldenCell = nil
						else
							goldenCell.row = newRow
						end
					end

					nudge.goldenMoved = true

					if nudge.kind == "magic_lamp" then
						local mlTiming = require("src.game.cores").magic_lamp.TIMING
						local ownerReel = self.reels[nudge.ownerCol or col]

						if ownerReel then
							ownerReel.hit = {
								squashY = 1,
								t = 0,
								squashX = 1,
								offset = 0,
								active = true,
								dur = mlTiming.knockDur,
								amp = mlTiming.knockAmp * (nudge.direction == -1 and -1 or 1)
							}
						end

						self.completeMagicLampShift(self, nudge)
					else
						local winners, firstSymbol, symbolsByLine = evaluateGridLocal(self.grid)
						local keptLines = {}
						local rewardLines = {}

						for _, lineIdx in ipairs(winners) do
							local moved = false

							for _, c2 in ipairs(nudge.columns) do
								if lineContainsCol(lineIdx, c2) then
									moved = true

									break
								end
							end

							if moved then
								table.insert(keptLines, lineIdx)

								if (nudge.winningSymbolsBefore or {})[lineIdx] ~= symbolsByLine[lineIdx] then
									table.insert(rewardLines, lineIdx)
								end
							end
						end

						if self._payoutTokens and self._payoutTokens.cycleUsed then
							keptLines = self:unpaidWinningLines(keptLines)
							rewardLines = self:unpaidWinningLines(rewardLines)
						end

						nudge.resolved = true
						nudge.newRewardWinningLines = rewardLines

						if nudge.kind ~= "magic_lamp" then
							require("src.game.achievements").onNudge(#keptLines)
						end

						nudge.freshWinningLines = self:unpaidWinningLines(keptLines)

						local copycapPending = self._copycapPending

						if copycapPending and self.result == copycapPending.result then
							local restored = {}

							for k, v in pairs(self.result) do
								restored[k] = v
							end

							self.result = restored
						end

						local result = self.result

						result.checked = true
						result.won = #keptLines > 0
						result.winningLines = keptLines
						result.allWinningLinesAfterNudge = winners
						result._jackpot = Slot.isJackpotResult(result, winners, self.grid)
						result.newWinningLines = keptLines
						result.symbol = (keptLines[1] and symbolsByLine[keptLines[1]]) or firstSymbol
						result.symbolsByLine = symbolsByLine
						result.awarded = false
						result.fxStarted = false
						result.highlightActive = false
						result.ht = 0
						result.winSeq = nil
						result.visibleWinningLines = nil
						self.previousWinningLines = winners

						if type(self.onNudgeComplete) == "function" then
							pcall(self.onNudgeComplete, self.result, #keptLines > 0, {
								goldenMoved = true,
								nudgeCol = col,
								nudgeEvent = nudge,
								isReboundAxisFollowup = nudge.isReboundAxisFollowup == true
							})
						end

						if #keptLines > 0 and type(self.onWin) == "function" then
							self:recordPaidWinningLines(result.newWinningLines or result.winningLines)
							pcall(self.onWin, self.result)
							result.awarded = true
						end

						if copycapPending then
							copycapPending.nudged = true
							copycapPending.nudgeWon = copycapPending.nudgeWon or (#keptLines > 0)

							for _, lineIdx in ipairs(keptLines) do
								copycapPending.paidWinningSymbols[lineIdx] = symbolsByLine[lineIdx]
							end
						end
					end
				end
			end
		end

		for _, reel in ipairs(self.reels or {}) do
			if reel.nudge and reel.nudge.active and reel.nudge.kind == "magic_lamp" then
				return
			end
		end

		local copycapPending = self._copycapPending

		if copycapPending then
			if not copycapPending.ready then
				return
			end

			for _, reel in ipairs(self.reels) do
				if reel.nudge and reel.nudge.active then
					return
				end
			end

			if self.result.winSeq and self.result.winSeq.active then
				return
			end

			self.result = copycapPending.result
			self._copycapPending = nil
			copycapPending.opts.paidWinningSymbols = copycapPending.paidWinningSymbols
			copycapPending.opts.nudgeWon = copycapPending.nudgeWon

			local row = copycapPending.row
			local col = copycapPending.col
			local targetSymbol = copycapPending.targetSymbol

			if copycapPending.nudged then
				if type(copycapPending.opts.recheck) == "function" then
					local ok, newRow, newCol, newSymbol = pcall(copycapPending.opts.recheck, self.grid)

					if ok then
						row = newRow
						col = newCol
						targetSymbol = newSymbol
					end
				end
			end

			if not row or not col or not targetSymbol then
				self.endCopycapWithoutCopy(self, copycapPending.opts)

				return
			end

			self.startCellIconMorph(self, row, col, targetSymbol, copycapPending.opts)

			if type(copycapPending.opts.onStart) == "function" then
				pcall(copycapPending.opts.onStart)
			end

			return
		end

		local morph = self._cellIconMorph

		if morph then
			morph.t = (morph.t or 0) + (dt or 0)

			local reel = self.reels[morph.col]

			if reel and reel.cellMorph then
				reel.cellMorph.t = morph.t
			end

			if morph.phase == "cycle" then
				if morph.t < morph.dur then
					if morph.t >= (morph.nextCycleT or 0) then
						local symbol = pickWeightedSymbol()
						local tries = 0

						while symbol == morph.targetSymbol and tries < 8 do
							symbol = pickWeightedSymbol()
							tries = tries + 1
						end

						self.grid[morph.row][morph.col] = symbol

						if reel and reel.finalSymbols then
							reel.finalSymbols[morph.row] = symbol
						end

						morph.nextCycleT = morph.t + math.max(0.025, (morph.cycleInterval or 0.045) + math.max(0, math.min(1, morph.t / math.max(0.001, morph.dur))) * 0.035)
					end

					return
				end

				self.grid[morph.row][morph.col] = morph.targetSymbol
				self:resolveGoldenLeverCell(self.grid)

				if reel and reel.finalSymbols then
					reel.finalSymbols[morph.row] = morph.targetSymbol
				end

				morph.phase = "windup"
				morph.t = 0

				if reel and reel.cellMorph then
					reel.cellMorph.phase = "windup"
					reel.cellMorph.t = 0
					reel.cellMorph.windupDur = morph.windupDur
				end

				return
			end

			if morph.phase == "windup" then
				if morph.t < morph.windupDur then
					return
				end

				morph.phase = "slam"
				morph.t = 0

				if reel and reel.cellMorph then
					reel.cellMorph.phase = "slam"
					reel.cellMorph.t = 0
					reel.cellMorph.slamDur = morph.slamDur
				end

				return
			end

			if morph.phase == "slam" and morph.t < morph.slamDur then
				return
			end

			self.grid[morph.row][morph.col] = morph.targetSymbol
			self:resolveGoldenLeverCell(self.grid)

			if reel and reel.finalSymbols then
				reel.finalSymbols[morph.row] = morph.targetSymbol
			end

			if reel then
				reel.cellMorph = {
					t = 0,
					phase = "impact",
					active = true,
					row = morph.row,
					impactDur = morph.impactDur or 0.3
				}
			end

			self._cellIconMorph = nil
			self.replacePayoutToken(self, morph.row, morph.col)
			self.evaluateWin(self)

			if morph.paidWinningSymbols then
				local newLines = {}

				for _, lineIdx in ipairs(self.result.winningLines or {}) do
					if morph.paidWinningSymbols[lineIdx] ~= self.result.symbolsByLine[lineIdx] then
						newLines[#newLines + 1] = lineIdx
					end
				end

				self.result.winningLines = newLines
				self.result.newWinningLines = newLines
				self.result.symbol = newLines[1] and self.result.symbolsByLine[newLines[1]] or nil
				self.result.won = self.result.won or morph.nudgeWon == true
			end

			self.result._corePostEvaluateComplete = true
			self.result._copycapApplied = true
			self._cellIconMorphImpactDelay = math.max(0, tonumber(morph.settleDelay or 0.08) or 0.08)

			if type(self.onCopycapImpact) == "function" then
				pcall(self.onCopycapImpact, {
					row = morph.row,
					col = morph.col,
					symbol = morph.targetSymbol,
					result = self.result
				})
			end

			return
		end

		if self._cellIconMorphImpactDelay then
			self._cellIconMorphImpactDelay = math.max(0, (self._cellIconMorphImpactDelay or 0) - (dt or 0))

			if self._cellIconMorphImpactDelay > 0 then
				return
			end

			self._cellIconMorphImpactDelay = nil
			self.spin.active = false

			if type(self.onPostEvaluate) == "function" then
				pcall(self.onPostEvaluate, self.result)
			end

			if self.result.won and not self.result.awarded then
				if type(self.onWin) == "function" then
					self:recordPaidWinningLines(self.result.newWinningLines or self.result.winningLines)
					pcall(self.onWin, self.result)
				end

				self.result.awarded = true
			end

			if self.result.won and not self.result.fxStarted then
				self.result.highlightActive = true
				self.result.ht = 0
				self.result.hd = self.result.hd or 0.35
				self.result.fxStarted = true
			end

			if type(self.onSpinEnd) == "function" then
				pcall(self.onSpinEnd, self.result)
			end

			return
		end

		if not self.spin.active then
			return
		end

		local respin = self._singleReelRespin

		if respin and not respin.started then
			respin.delay = math.max(0, (respin.delay or 0) - (dt or 0))

			if respin.delay > 0 then
				return
			end

			respin.started = true

			if respin.reels then
				for _, entry in ipairs(respin.reels) do
					spinReel(self, entry.col, entry.targetFinalSymbols, entry.timing or respin.timing)
				end
			else
				spinReel(self, respin.col, respin.targetFinalSymbols, respin.timing)
			end

			local luckyNail = self._luckyNail

			if luckyNail and luckyNail.stopQueued then
				local reel = self.reels and self.reels[luckyNail.col]

				if reel and reel.manualStop then
					reel.manualStopRequested = true

					if reel.state == "accelerate" then
						reel.state = "cruise"
					end
				end
			end

			self.spin.t = 0
		end

		self.spin.t = self.spin.t + dt

		local allStopped = true

		for col = 1, self.ui.slot.cols do
			local reel = self.reels[col]

			if reel and reel.spinning then
				if reel.state == "accelerate" then
					reel.t = reel.t + dt

					local k = math.min(1, reel.t / reel.accelTime)

					reel.speed = reel.vmax * easeOutQuad(k)
					reel.pos = reel.pos + reel.speed * dt

					if k >= 1 then
						reel.state = "cruise"
						reel.t = 0
						reel.speed = reel.vmax
					end
				elseif reel.state == "cruise" then
					reel.speed = reel.vmax
					reel.pos = reel.pos + reel.speed * dt

					if reel.manualStop and reel.manualStopRequested then
						local targetShift = math.floor((reel.pos or 0) + 0.5)

						local function wrapIndex(index)
							return (index - 1) % reel.stripLen + 1
						end

						local newTarget = {}

						for r = 1, 3 do
							newTarget[r] = reel.strip[wrapIndex(reel.stripStart + r - targetShift - 1)]
						end

						reel.targetFinalSymbols = newTarget
						reel.targetShift = targetShift
						reel.manualStopRequestPos = reel.pos
						reel.pos = targetShift
						reel.state = "settle"
						reel.speed = 0
						reel.t = 0
						reel.startPos = targetShift
						reel.hit = reel.hit or {}
						reel.hit.active = true
						reel.hit.t = 0
						reel.hit.offset = 0
						reel.hit.squashX = 1
						reel.hit.squashY = 1
						playStopSfx(self, reel, col)
					else
						local timedOut = false

						if reel.hammerFate then
							timedOut = self:isHammerFateTimedOut()
						end

						if (reel.hammerFate and timedOut) or (not reel.hammerFate and self.spin.t >= reel.stopAt) then
							local targetShift = math.floor(reel.pos) + love.math.random((col - 1) + 4, (col - 1) + 6)

							reel.targetShift = targetShift

							if reel.strip and reel.stripLen and reel.stripStart then
								local function wrapIndex(index)
									return (index - 1) % reel.stripLen + 1
								end

								local stopIndex = wrapIndex(reel.stripStart - targetShift)

								reel.stopIndex = stopIndex

								if reel.targetFinalSymbols then
									reel.strip[stopIndex] = reel.targetFinalSymbols[1]
									reel.strip[wrapIndex(stopIndex + 1)] = reel.targetFinalSymbols[2]
									reel.strip[wrapIndex(stopIndex + 2)] = reel.targetFinalSymbols[3]
									reel.finalSymbols = {
										reel.targetFinalSymbols[1],
										reel.targetFinalSymbols[2],
										reel.targetFinalSymbols[3]
									}
								end

								self.reelStripPos[col] = stopIndex

								if not reel.hammerFate then
									local sequenceLen = math.max(reel.sequenceLen or 0, targetShift + 3)
									local sequence = {}

									for i = 1, sequenceLen do
										sequence[i] = reel.strip[wrapIndex(stopIndex + i - 1 - targetShift)]
									end

									sequence[0] = reel.strip[wrapIndex(stopIndex - targetShift - 1)]
									reel.sequence = sequence
									reel.sequenceLen = sequenceLen
								end
							end

							if reel.hardStop then
								reel.pos = reel.targetShift or reel.pos
								reel.state = "settle"
								reel.t = 0
								reel.startPos = reel.pos
								reel.speed = 0
								reel.hit = reel.hit or {}
								reel.hit.active = true
								reel.hit.t = 0
								reel.hit.offset = 0
								reel.hit.squashX = 1
								reel.hit.squashY = 1
								reel.spinSpark = nil
								playStopSfx(self, reel, col)
							else
								reel.state = "decelerate"
								reel.t = 0
								reel.startPos = reel.pos
								reel.speed = reel.vmax

								local dist = math.max(0, (reel.targetShift or reel.pos) - reel.pos)

								if dist <= 0 then
									reel.state = "settle"
									reel.t = 0
									reel.startPos = reel.pos
									reel.speed = 0
								else
									reel.decelAcc = (reel.speed * reel.speed) / (2 * dist)

									if not reel.decelAcc or reel.decelAcc <= 0 then
										reel.decelAcc = reel.vmax / math.max(0.001, reel.decelTime)
									end
								end
							end
						end
					end
				elseif reel.state == "manual_stop" then
					reel.speed = reel.vmax
					reel.pos = reel.pos + reel.speed * dt

					if reel.pos >= (reel.targetShift or reel.pos) then
						reel.pos = reel.targetShift or reel.pos
						reel.speed = 0
						reel.state = "settle"
						reel.t = 0
						reel.startPos = reel.pos
						reel.hit = reel.hit or {}
						reel.hit.active = true
						reel.hit.t = 0
						reel.hit.offset = 0
						reel.hit.squashX = 1
						reel.hit.squashY = 1
						playStopSfx(self, reel, col)
					end
				elseif reel.state == "decelerate" then
					local acc = reel.decelAcc or (reel.vmax / math.max(0.001, reel.decelTime))
					local step = reel.speed * dt - 0.5 * acc * dt * dt

					if step < 0 then
						step = 0
					end

					reel.pos = reel.pos + step
					reel.speed = reel.speed - acc * dt

					local target = reel.targetShift or reel.pos
					local remaining = target - reel.pos

					if remaining <= 0.15 then
						reel.hit = reel.hit or {}

						if not reel.hit.active then
							reel.hit.active = true
							reel.hit.t = 0
							reel.hit.dur = reel.hit.dur or 0.5
							reel.hit.amp = reel.hit.amp or 0.2
							reel.hit.offset = 0
							reel.hit.squashX = 1
							reel.hit.squashY = 1
						end
					end

					if reel.speed <= 0 or reel.pos >= target then
						if reel.pos > target then
							reel.pos = target
						end

						reel.speed = 0
						reel.state = "settle"
						reel.t = 0
						reel.startPos = reel.pos
						playStopSfx(self, reel, col)
						reel.hit = reel.hit or {}

						if not reel.hit.active then
							reel.hit.active = true
							reel.hit.t = 0
							reel.hit.dur = 0.5
							reel.hit.amp = 0.2
							reel.hit.offset = 0
							reel.hit.squashX = 1
							reel.hit.squashY = 1
						end
					end
				elseif reel.state == "settle" then
					reel.t = reel.t + dt

					local k = math.min(1, reel.t / reel.settleTime)

					reel.pos = reel.startPos + ((reel.targetShift or reel.startPos) - reel.startPos) * easeOutCubic(k)

					if k >= 1 then
						reel.pos = reel.targetShift or reel.startPos
						reel.state = "stopped"
						reel.spinning = false
						playStopSfx(self, reel, col)

						if reel.strip and reel.stripLen and reel.stripStart then
							local function wrapIndex(index)
								return (index - 1) % reel.stripLen + 1
							end

							local back1 = 1 - reel.pos
							local back2 = 2 - reel.pos
							local back3 = 3 - reel.pos

							reel.finalSymbols = {
								reel.strip[wrapIndex(reel.stripStart + back1 - 1)],
								reel.strip[wrapIndex(reel.stripStart + back2 - 1)],
								reel.strip[wrapIndex(reel.stripStart + back3 - 1)]
							}
						end

						if reel.hammerFate then
							self.updateHammerFateGoldenCell(self, col)
						end
					end
				end

				allStopped = false
			end
		end

		if allStopped and (self.spin.winHold or 0) > 0 then
			self.spin.reelsStopped = true
			self.spin.winHold = self.spin.winHold - dt
			allStopped = false
		end

		if allStopped then
			self.spin.active = false

			local rows = self.ui.slot.rows
			local cols = self.ui.slot.cols
			local grid = {}

			for r = 1, rows do
				grid[r] = {}
			end

			for c = 1, cols do
				local reel = self.reels[c]

				if reel and reel.finalSymbols then
					grid[1][c] = reel.finalSymbols[1]
					grid[2][c] = reel.finalSymbols[2]
					grid[3][c] = reel.finalSymbols[3]
				elseif reel and reel.strip and reel.stripLen and self.reelStripPos and self.reelStripPos[c] then
					local stripLen = reel.stripLen

					local function wrapIndex(index)
						return (index - 1) % stripLen + 1
					end

					local startPos = self.reelStripPos[c]

					grid[1][c] = reel.strip[wrapIndex(startPos)]
					grid[2][c] = reel.strip[wrapIndex(startPos + 1)]
					grid[3][c] = reel.strip[wrapIndex(startPos + 2)]
				elseif self.pendingGrid then
					grid[1][c] = self.pendingGrid[1] and self.pendingGrid[1][c]
					grid[2][c] = self.pendingGrid[2] and self.pendingGrid[2][c]
					grid[3][c] = self.pendingGrid[3] and self.pendingGrid[3][c]
				end
			end

			self.grid = grid
			self.pendingGrid = nil

			if self._singleReelRespin then
				for _, entry in ipairs(self._singleReelRespin.reels or {}) do
					for r = 1, 3 do
						self.replacePayoutToken(self, r, entry.col)
					end
				end
			end

			self.finishHammerFateSpin(self)

			for c = 1, cols do
				local reel = self.reels[c]

				if reel then
					reel.sequence = nil
					reel.sequenceLen = nil
					reel.pos = 0
					reel.speed = 0
				end
			end

			if not self.result.checked then
				local respin = self._singleReelRespin

				self.evaluateWin(self)

				if respin and respin.coreKey == "LuckyNail" then
					self.result._luckyNailResolved = true
					self.result._luckyNailRespin = true
					self._luckyNail = nil

					if self.result.won ~= true then
						respin.allowPostEvaluateChain = true
					end
				end

				if respin and respin.newWinsOnly then
					local copied = {}

					for _, lineIdx in ipairs(self.result.winningLines or {}) do
						table.insert(copied, lineIdx)
					end

					self.result.newWinningLines = copied
					self.result._twinCherriesApplied = true
				end

				if self._preRevealOutcomeMeta then
					for k, v in pairs(self._preRevealOutcomeMeta) do
						self.result[k] = v
					end

					self._preRevealOutcomeMeta = nil
				end

				if self._skipPostEvaluateHookOnce then
					self._skipPostEvaluateHookOnce = nil
					self._singleReelRespin = nil
					self.result._corePostEvaluateComplete = true
					self.result._completedCoreRespinKey = respin and respin.coreKey or nil
					self.result._completedCoreRespinPhase = respin and respin.coreRespinPhase or nil

					if respin then
						self.result._allowCorePostEvaluateChain = respin.allowPostEvaluateChain == true
					else
						self.result._allowCorePostEvaluateChain = nil
					end
				end

				if type(self.onPostEvaluate) == "function" then
					local ok, handled = pcall(self.onPostEvaluate, self.result)

					if ok and handled then
						return
					end
				end

				if self.result.won and not self.result.awarded then
					if type(self.onWin) == "function" then
						self:recordPaidWinningLines(self.result.newWinningLines or self.result.winningLines)
						pcall(self.onWin, self.result)
					end

					self.result.awarded = true
				end
			end

			if self.result.won and not self.result.fxStarted then
				self.result.highlightActive = true
				self.result.ht = 0
				self.result.hd = self.result.hd or 0.35
				self.result.fxStarted = true
			end

			if type(self.onSpinEnd) == "function" then
				pcall(self.onSpinEnd, self.result)
			end
		end
	end

	return self
end

Slot.new = new

return Slot
