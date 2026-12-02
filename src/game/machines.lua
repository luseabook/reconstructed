-- machines.lua (reconstructed from LuaJIT bytecode, stripped/GC64; listing is ground truth)
-- Original: Slotbound-iOS/src/game/machines.lua
-- Module: slot-machine variants ("nudge" and "blast"): skin/asset definitions, the
-- currently selected machine, core-to-machine compatibility, and pure planning
-- functions that compute blast removals/gravity (planBlast) and column/row shifts
-- (planNudge) on a 3x3 symbol grid without mutating the input grid.

if jit then
	jit.off(true, true)
end

local BASE = "src/sprites/background/mainbackground/"

local M = {}

M.ORDER = {
	"nudge",
	"blast",
}

M.defs = {
	nudge = {
		id = "nudge",
		assist = "nudge",
		descKey = "machine_nudge_desc",
		nameKey = "machine_nudge_name",
		skin = {
			slot = BASE .. "slotbackground.png",
			left = BASE .. "slotleftbackground.png",
			body = BASE .. "monsterbody.png",
			head = BASE .. "monsterhead.png",
			laugh = BASE .. "monsterheadlaugh.png",
			shadow = BASE .. "monsterheadshadow.png",
			eyes = {
				left = {
					x = 101,
					y = 24,
				},
				right = {
					x = 78,
					y = 24,
				},
			},
			swap = {
				"57404f",
				"342730",
				"6b505b",
				"765961",
				"3e3546",
			},
		},
	},
	blast = {
		id = "blast",
		assist = "blast",
		descKey = "machine_blast_desc",
		nameKey = "machine_blast_name",
		skin = {
			keepHeadColours = true,
			button = "src/sprites/background/button/blastbutton.png",
			headOffsetY = -8,
			bodyOffsetX = -6,
			slotOffsetX = -2,
			slot = BASE .. "blast/slotbackground.png",
			left = BASE .. "blast/slotleftbackground.png",
			body = BASE .. "blast/monsterbody.png",
			head = BASE .. "blast/monsterhead.png",
			laugh = BASE .. "blast/monsterheadlaugh.png",
			shadow = BASE .. "monsterheadshadow.png",
			eyes = {
				left = {
					x = 100,
					y = 28,
				},
				right = {
					x = 78,
					y = 28,
				},
			},
			swap = {
				"4c3641",
				"2d2029",
				"514749",
				"948b87",
				"3d3135",
			},
		},
	},
}

local current = "nudge"

function M.normalize(id)
	return type(id) == "string" and M.defs[id] and id or "nudge"
end

function M.get()
	return current
end

function M.set(id)
	current = M.normalize(id)

	return current
end

function M.def(id)
	return M.defs[M.normalize(id or current)]
end

function M.assist(id)
	return M.def(id).assist
end

function M.isBlast(id)
	return M.assist(id) == "blast"
end

function M.skinPaths(id)
	return M.def(id).skin
end

function M.swapSources(id)
	local swap = M.def(id).skin.swap or M.defs.nudge.skin.swap
	local out = {}

	for i, hex in ipairs(swap) do
		out[i] = {
			tonumber(hex:sub(1, 2), 16) / 255,
			tonumber(hex:sub(3, 4), 16) / 255,
			tonumber(hex:sub(5, 6), 16) / 255,
			1,
		}
	end

	return out
end

local hoverCache = {}

function M.hoverDef(id)
	local normalized = M.normalize(id or current)

	if not hoverCache[normalized] then
		hoverCache[normalized] = {
			id = "machine_" .. normalized,
			machineId = normalized,
		}
	end

	return hoverCache[normalized]
end

M.NUDGE_CORES = {
	GreedyPearl = true,
	CycleBell = true,
	ReverseAxis = true,
	ReboundAxis = true,
	SpareBattery = true,
	ResonoscopeChain = true,
	GoldenCrest = true,
	JesterCandle = true,
}

M.BLAST_CORES = {
	SporeShroom = true,
	UpdraftFeather = true,
	BlastCart = true,
	OracleHandMirror = true,
	HotChili = true,
	Burstberry = true,
	PowderKeg = true,
	ArsonistLighter = true,
}

function M.coreMachine(core)
	if not core then
		return nil
	end

	if core.machine then
		return core.machine
	end

	local key = core.key or core.id

	return key and M.NUDGE_CORES[key] and "nudge" or key and M.BLAST_CORES[key] and "blast" or nil
end

function M.coreFits(core, machineId)
	local machine = M.coreMachine(core)

	return not machine or M.def(machineId).id == machine
end

M.BLAST_SYMBOLS = {
	D = true,
	M = true,
	H = true,
	S = true,
	A = true,
	W = true,
}

function M.countSymbols(grid)
	local counts = {}

	for row = 1, 3 do
		for col = 1, 3 do
			local sym = grid and grid[row] and grid[row][col]

			if sym then
				counts[sym] = (counts[sym] or 0) + 1
			end
		end
	end

	return counts
end

function M.blastable(grid, sym, opts)
	if not M.BLAST_SYMBOLS[sym] then
		return false
	end

	local needed = opts and opts.burstberry and 5 or opts and opts.keg and 3 or opts and opts.precision and 1 or 2
	local protect = opts and opts.protect

	if opts and opts.protectiveGlass or protect and grid and grid[protect.row] and grid[protect.row][protect.col] == sym then
		needed = math.max(2, needed)
	end

	return needed <= (M.countSymbols(grid)[sym] or 0)
end

function M.blastableRow(grid, row)
	local count = 0

	for col = 1, 3 do
		if M.BLAST_SYMBOLS[grid and grid[row] and grid[row][col]] then
			count = count + 1
		end
	end

	return count >= 2
end

function M.blastableRows(grid)
	local rows = {}

	for row = 1, 3 do
		if M.blastableRow(grid, row) then
			rows[#rows + 1] = row
		end
	end

	return rows
end

function M.blastableSymbols(grid, opts)
	local symbols = {}

	for _, sym in ipairs({
		"W",
		"A",
		"S",
		"M",
		"H",
		"D",
	}) do
		if M.blastable(grid, sym, opts) then
			symbols[#symbols + 1] = sym
		end
	end

	return symbols
end

-- opts fields used: protect={row,col}, row, extraCell={row,col}, expand,
-- rise, firstIncomingByCol, cleanPowder.
-- spawnFn(col, row, powderSymOrNil) supplies symbols for cells vacated by gravity.
function M.planBlast(grid, sym, spawnFn, opts)
	opts = opts or {}

	local oldGrid = {}
	local finalGrid = {}
	local targetCells = {}
	local dropMap = {}
	local moved = {}

	for row = 1, 3 do
		finalGrid[row] = {}
		oldGrid[row] = {}

		for col = 1, 3 do
			oldGrid[row][col] = grid[row][col]
		end
	end

	local protectedCell, protectedKey = nil, nil

	if opts.protect and oldGrid[opts.protect.row] and oldGrid[opts.protect.row][opts.protect.col] == sym then
		protectedCell = {
			row = opts.protect.row,
			col = opts.protect.col,
		}
		protectedKey = tostring(opts.protect.row) .. ":" .. tostring(opts.protect.col)
	end

	local primaryRemoved = 0
	local primaryTargetCells = {}

	for row = 1, 3 do
		for col = 1, 3 do
			local key = tostring(row) .. ":" .. tostring(col)
			local hit

			if opts.row and row == opts.row and M.BLAST_SYMBOLS[oldGrid[row][col]] == true or not opts.row and oldGrid[row][col] == sym then
				hit = true
			else
				hit = false
			end

			if hit and key ~= protectedKey then
				primaryTargetCells[key] = true
				targetCells[key] = true
				primaryRemoved = primaryRemoved + 1
			end
		end
	end

	if opts.extraCell and oldGrid[opts.extraCell.row] and M.BLAST_SYMBOLS[oldGrid[opts.extraCell.row][opts.extraCell.col]] then
		local key = tostring(opts.extraCell.row) .. ":" .. tostring(opts.extraCell.col)

		if not targetCells[key] and key ~= protectedKey then
			primaryTargetCells[key] = true
			targetCells[key] = true
			primaryRemoved = primaryRemoved + 1
		end
	end

	if opts.expand then
		for key in pairs(primaryTargetCells) do
			local rowText, colText = key:match("^(%d+):(%d+)$")
			local row = tonumber(rowText)
			local col = tonumber(colText)

			for _, dir in ipairs({
				{ -1, 0 },
				{ 1, 0 },
				{ 0, -1 },
				{ 0, 1 },
			}) do
				local nRow = row + dir[1]
				local nCol = col + dir[2]
				local nKey = tostring(nRow) .. ":" .. tostring(nCol)

				if oldGrid[nRow] and M.BLAST_SYMBOLS[oldGrid[nRow][nCol]] and nKey ~= protectedKey then
					targetCells[nKey] = true
				end
			end
		end
	end

	local removed = 0
	local incomingCells = {}
	local rise = opts.rise == true

	for col = 1, 3 do
		dropMap[col] = {}
		moved[col] = {}

		local writeRow = rise and 1 or 3
		local step = rise and 1 or -1
		local startRow = rise and 1 or 3
		local endRow = rise and 3 or 1

		for srcRow = startRow, endRow, step do
			if not targetCells[tostring(srcRow) .. ":" .. tostring(col)] then
				finalGrid[writeRow][col] = oldGrid[srcRow][col]
				dropMap[col][writeRow] = {
					isNew = false,
					fromRow = srcRow,
				}
				moved[col][srcRow] = writeRow
				writeRow = writeRow + step
			else
				removed = removed + 1
			end
		end

		local fillFrom = rise and writeRow or 1
		local fillTo = rise and 3 or writeRow
		local gap = fillTo - fillFrom + 1

		for dstRow = fillFrom, fillTo do
			local firstSym

			if dstRow == (rise and fillFrom or fillTo) then
				firstSym = opts.firstIncomingByCol and opts.firstIncomingByCol[col]
			else
				firstSym = false
			end

			finalGrid[dstRow][col] = firstSym or spawnFn(col, dstRow, opts.cleanPowder and sym or nil)
			incomingCells[#incomingCells + 1] = {
				row = dstRow,
				col = col,
			}
			dropMap[col][dstRow] = {
				isNew = true,
				fromRow = rise and dstRow + gap or dstRow - gap,
			}
		end
	end

	return {
		oldGrid = oldGrid,
		finalGrid = finalGrid,
		targetCells = targetCells,
		dropMap = dropMap,
		moved = moved,
		removed = removed,
		primaryRemoved = primaryRemoved,
		primaryTargetCells = primaryTargetCells,
		selectedCount = primaryRemoved,
		protectedCell = protectedCell,
		incomingCells = incomingCells,
	}
end

-- opts fields used: axis ("horizontal"/"row" transposes and recurses), direction,
-- linkedCol, isReboundAxisFollowup, cycle.
-- spawnFn(col) supplies the symbol entering a column when not cycling.
function M.planNudge(grid, col, spawnFn, opts)
	opts = opts or {}

	if opts.axis == "horizontal" or opts.axis == "row" then
		local transposed = {
			{},
			{},
			{},
		}

		for row = 1, 3 do
			for c = 1, 3 do
				transposed[c][row] = grid[row][c]
			end
		end

		local subOpts = {}

		for key, value in pairs(opts) do
			if key ~= "axis" then
				subOpts[key] = value
			end
		end

		local plan = M.planNudge(transposed, col, spawnFn, subOpts)
		local newOldGrid = {
			{},
			{},
			{},
		}
		local newFinalGrid = {
			{},
			{},
			{},
		}
		local sources = {
			{},
			{},
			{},
		}

		for row = 1, 3 do
			for c = 1, 3 do
				sources[row][c] = { row, c }
				newFinalGrid[row][c] = plan.finalGrid[c][row]
				newOldGrid[row][c] = plan.oldGrid[c][row]

				if plan.moved[row] then
					sources[row][c] = nil

					for fromCol, mappedCol in pairs(plan.moved[row]) do
						if mappedCol == c then
							sources[row][c] = { row, fromCol }

							break
						end
					end
				end
			end
		end

		local outgoing = {}

		for _, cell in ipairs(plan.outgoingCells) do
			outgoing[#outgoing + 1] = {
				row = cell.col,
				col = cell.row,
			}
		end

		plan.outgoingCells = outgoing
		plan.sources = sources
		plan.finalGrid = newFinalGrid
		plan.oldGrid = newOldGrid
		plan.newSymbolsByRow = plan.newSymbolsByCol
		plan.oldSymbolsByRow = plan.oldSymbolsByCol
		plan.rows = plan.columns
		plan.axis = "horizontal"

		return plan
	end

	local direction = opts.direction == -1 and -1 or 1
	local columns = { col }
	local linkedCol = tonumber(opts.linkedCol)

	if not opts.isReboundAxisFollowup and linkedCol and linkedCol == math.floor(linkedCol) and linkedCol >= 1 and linkedCol <= 3 and math.abs(linkedCol - col) == 1 then
		columns[#columns + 1] = linkedCol
	end

	local moved = {}
	local finalGrid = {}
	local oldGrid = {}
	local oldSymbolsByCol = {}
	local newSymbolsByCol = {}
	local outgoingSymbols = {}
	local outgoingCells = {}

	for row = 1, 3 do
		oldGrid[row] = {}
		finalGrid[row] = {}

		for c = 1, 3 do
			oldGrid[row][c] = grid[row][c]
			finalGrid[row][c] = grid[row][c]
		end
	end

	for _, c in ipairs(columns) do
		moved[c] = {}

		local column = {
			oldGrid[1][c],
			oldGrid[2][c],
			oldGrid[3][c],
		}

		oldSymbolsByCol[c] = column

		local incoming = opts.cycle and column[direction == 1 and 3 or 1] or spawnFn(c)

		newSymbolsByCol[c] = incoming

		if not opts.cycle then
			outgoingCells[#outgoingCells + 1] = {
				row = direction == 1 and 3 or 1,
				col = c,
			}

			local outgoingSym = column[direction == 1 and 3 or 1]

			if M.BLAST_SYMBOLS[outgoingSym] then
				outgoingSymbols[#outgoingSymbols + 1] = outgoingSym
			end
		end

		for srcRow = 1, 3 do
			local dstRow = srcRow + direction

			if dstRow >= 1 and dstRow <= 3 then
				moved[c][srcRow] = dstRow
				finalGrid[dstRow][c] = column[srcRow]
			elseif opts.cycle then
				dstRow = direction == 1 and 1 or 3
				moved[c][srcRow] = dstRow
				finalGrid[dstRow][c] = column[srcRow]
			end
		end

		finalGrid[direction == 1 and 1 or 3][c] = incoming
	end

	return {
		oldGrid = oldGrid,
		finalGrid = finalGrid,
		moved = moved,
		columns = columns,
		direction = direction,
		cycle = opts.cycle == true,
		cyclic = opts.cycle == true,
		outgoingSymbols = outgoingSymbols,
		outgoingCells = outgoingCells,
		removedSymbols = outgoingSymbols,
		oldSymbolsByCol = oldSymbolsByCol,
		newSymbolsByCol = newSymbolsByCol,
	}
end

return M
