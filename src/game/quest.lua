-- src/game/quest.lua
-- Reconstructed from LuaJIT bytecode (Slotbound iOS port).
-- Quest system. Contains a legacy quest set (28 hand-written quests grouped
-- by difficulty: 하/중/상) built by an immediately-called factory, and the
-- newer data-driven quest module: 68 definitions (grades C/B/A/S) with
-- runtime progress tracking, state export/import with version migrations,
-- and availability / conflict rules.

if jit then
	jit.off(true, true)
end

local legacy = (function()
	local function newQuest(def)
		return {
			completed = false,
			current = 0,
			number = def.number,
			id = def.id,
			name = def.name,
			description = def.description,
			difficulty = def.difficulty,
			objectiveType = def.objectiveType,
			target = def.target,
			appearanceCondition = def.appearanceCondition,
			getProgressText = function(self)
				return string.format("%d/%d", self.current, self.target)
			end,
			isAvailable = function(self, ctx)
				if not self.appearanceCondition then
					return true
				end

				return self.appearanceCondition(ctx)
			end,
			resetRoundProgress = function(self)
				self.current = 0
				self.completed = false
			end,
			addProgress = function(self, amount)
				if self.completed then
					return
				end

				self.current = math.min(self.target, self.current + (amount or 1))
				self.completed = self.target <= self.current
			end,
			setProgress = function(self, value)
				if self.completed then
					return
				end

				self.current = math.min(self.target, value)
				self.completed = self.target <= self.current
			end
		}
	end

	local legacyModule = {
		byDifficulty = {
			["하"] = {
				newQuest({
					target = 6,
					number = 1,
					difficulty = "하",
					description = "한 라운드에서 슬롯머신 스핀을 6번 할시",
					name = "한 라운드에 스핀 6회 사용",
					id = "spin_6_in_one_round",
					objectiveType = "round_spin_count"
				}),
				newQuest({
					target = 20,
					number = 2,
					difficulty = "하",
					description = "슬롯머신의 스핀을 총 20번 할시",
					name = "슬롯머신 총 20회 스핀",
					id = "spin_20_total",
					objectiveType = "total_spin_count",
					appearanceCondition = function(ctx)
						if ctx and ctx.activeQuests then
							for _, active in pairs(ctx.activeQuests) do
								if active == 13 or active == 24 then
									return false
								end
							end
						end

						return true
					end
				}),
				newQuest({
					target = 15,
					number = 3,
					difficulty = "하",
					description = "보유 정수가 15개 이상을 달성할 경우",
					name = "정수 15 이상 달성",
					id = "essence_15_total",
					objectiveType = "essence_count",
					appearanceCondition = function(ctx)
						return (ctx.essence or 0) <= 5
					end
				}),
				newQuest({
					target = 4,
					number = 4,
					difficulty = "하",
					description = "똑같은 종류의 심볼의 유닛이 4명이나 그 이상을 보유시",
					name = "동일 유닛 4명 소유",
					id = "same_unit_4",
					objectiveType = "same_unit_count",
					appearanceCondition = function(ctx)
						return (ctx.maxSameCount or 0) <= 3
					end
				}),
				newQuest({
					target = 4,
					number = 5,
					difficulty = "하",
					description = "다른 종류 심볼의 유닛이 4명이나 그 이상을 보유시",
					name = "서로 다른 4종 유닛 소유",
					id = "unique_unit_4",
					objectiveType = "unique_unit_count",
					appearanceCondition = function(ctx)
						return (ctx.uniqueCount or 0) <= 3
					end
				}),
				newQuest({
					target = 5,
					number = 6,
					difficulty = "하",
					description = "흡수를 5회나 그 이상 달성시",
					name = "흡수 5회 달성",
					id = "absorb_5",
					objectiveType = "total_absorb_count",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) >= 1 and (ctx.wave or 1) <= 10
					end
				}),
				newQuest({
					target = 3,
					number = 7,
					difficulty = "하",
					description = "3명의 유닛에 각각 흡수를 1회 혹은 그 이상을 할시",
					name = "3명의 유닛에 각각 흡수 1회 이상",
					id = "3_units_absorbed_once",
					objectiveType = "units_with_absorb_count"
				}),
				newQuest({
					target = 1,
					number = 8,
					difficulty = "하",
					description = "각인을 3개 이상 장착한 유닛을 보유시",
					name = "각인 3개 이상 장착 유닛 보유",
					id = "unit_with_3_imprints",
					objectiveType = "max_imprint_count",
					appearanceCondition = function(ctx)
						return (ctx.maxImprintCount or 0) < 2
					end
				}),
				newQuest({
					target = 1,
					number = 9,
					difficulty = "하",
					description = "2성으로 전직된 유닛 보유시",
					name = "1성 유닛을 2성까지 성장",
					id = "rank_up_to_2",
					objectiveType = "max_rank_count",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) >= 1 and (ctx.wave or 1) <= 10
					end
				}),
				newQuest({
					target = 1,
					number = 10,
					difficulty = "하",
					description = "전투시 1명 이하로 사망 했을 경우",
					name = "한 웨이브간 전투에서 1명 이하 사망",
					id = "wave_death_limit_1",
					objectiveType = "wave_deaths_le_1",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) > 10
					end
				}),
				newQuest({
					target = 1,
					number = 11,
					difficulty = "하",
					description = "전투시 1명만 남은채로 승리시",
					name = "마지막 유닛 1명 남은채로 승리",
					id = "win_with_last_unit",
					objectiveType = "win_with_one_survivor",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) >= 3
					end
				}),
				newQuest({
					target = 1,
					number = 12,
					difficulty = "하",
					description = "종류가 다른 심볼의 3명의 유닛들 1명의 유닛에게 흡수시",
					name = "서로 다른 3종의 유닛을 1명의 유닛에게 흡수",
					id = "absorb_3_unique_symbols",
					objectiveType = "absorber_unique_symbols_3"
				})
			},
			["중"] = {
				newQuest({
					target = 35,
					number = 13,
					difficulty = "중",
					description = "슬롯머신의 스핀을 총 35번 할시",
					name = "슬롯머신 35회 스핀",
					id = "spin_35_total",
					objectiveType = "total_spin_count",
					appearanceCondition = function(ctx)
						if ctx and ctx.activeQuests then
							for _, active in pairs(ctx.activeQuests) do
								if active == 2 or active == 24 then
									return false
								end
							end
						end

						return true
					end
				}),
				newQuest({
					target = 5,
					number = 14,
					difficulty = "중",
					description = "5웨이브 동안 일반 유닛만 사용 할 시",
					name = "5 웨이브 동안 일반 유닛만 사용",
					id = "normal_units_only_5_waves",
					objectiveType = "normal_units_only_waves",
					appearanceCondition = function(ctx)
						return ctx and (ctx.wave or 1) == 1
					end
				}),
				newQuest({
					target = 5,
					number = 15,
					difficulty = "중",
					description = "5 웨이브 동안 흡수를 안할시",
					name = "흡수 없이 5 웨이브 생존",
					id = "no_absorb_5_waves",
					objectiveType = "no_absorb_waves"
				}),
				newQuest({
					target = 5,
					number = 16,
					difficulty = "중",
					description = "5 웨이브 동안 넛지를 안 사용할시",
					name = "5 웨이브 동안 넛지 미사용",
					id = "no_nudge_5_waves",
					objectiveType = "no_nudge_waves",
					appearanceCondition = function(ctx)
						if require("src.ui.upgrade").getNudgeEnabled then
							return require("src.ui.upgrade").getNudgeEnabled()
						end

						return false
					end
				}),
				newQuest({
					target = 1,
					number = 17,
					difficulty = "중",
					description = "고급 이상 유닛만 흡수하여 전직시",
					name = "고급 이상 유닛만 흡수하여 유닛 전직",
					id = "advanced_promotion",
					objectiveType = "advanced_promotion"
				}),
				newQuest({
					target = 5,
					number = 18,
					difficulty = "중",
					description = "5 웨이브 동안 상점 미사용시",
					name = "5 웨이브 동안 상점 미사용",
					id = "no_shop_5_waves",
					objectiveType = "no_shop_waves",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) > 3
					end
				}),
				newQuest({
					target = 5,
					number = 19,
					difficulty = "중",
					description = "5 웨이브 동안 아이템 미사용시",
					name = "5 웨이브 동안 아이템 미사용",
					id = "no_item_5_waves",
					objectiveType = "no_item_waves",
					appearanceCondition = function(ctx)
						if ctx.ui and ctx.ui._legacyPurchased then
							for _, item in ipairs(ctx.ui._legacyPurchased) do
								if item.cooldownSec and item.cooldownSec > 0 then
									return true
								end
							end
						end

						return false
					end
				}),
				newQuest({
					target = 1,
					number = 20,
					difficulty = "중",
					description = "전장에 원거리 유닛만 있을 경우",
					name = "원거리 유닛만 유지",
					id = "ranged_units_only",
					objectiveType = "ranged_units_only",
					appearanceCondition = function(ctx)
						if ctx.battlefield and ctx.battlefield.rosterUnits then
							for _, unit in ipairs(ctx.battlefield.rosterUnits) do
								local role = unit.role or unit.base and unit.base.role

								if not (role == "archer" or role == "mage" or (unit.distance or unit.base and unit.base.distance or 0) >= 100) then
									return true
								end
							end
						end

						return false
					end
				}),
				newQuest({
					target = 1,
					number = 21,
					difficulty = "중",
					description = "유닛 5명 이하로 승리시",
					name = "유닛 5명 이하로 승리",
					id = "win_with_5_or_fewer_units",
					objectiveType = "win_with_5_or_fewer_units",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) > 5
					end
				}),
				newQuest({
					target = 1,
					number = 22,
					difficulty = "중",
					description = "웨이브 카운터 전투 시작 2초전에 슬롯머신 스핀 돌렸는데 당첨될시",
					name = "전투 시작 직전 스핀으로 당첨 만들기",
					id = "clutch_win",
					objectiveType = "clutch_win"
				}),
				newQuest({
					target = 10,
					number = 23,
					difficulty = "중",
					description = "3성 유닛 없이 10 웨이브 도달시",
					name = "3성 유닛 없이 10 웨이브 도달",
					id = "reach_wave_10_no_3_star",
					objectiveType = "reach_wave_10_no_3_star",
					appearanceCondition = function(ctx)
						return ctx and (ctx.wave or 1) == 1
					end
				})
			},
			["상"] = {
				newQuest({
					target = 60,
					number = 24,
					difficulty = "상",
					description = "슬롯머신의 스핀을 총 60번 할시",
					name = "슬롯머신 60회 스핀",
					id = "spin_60_total",
					objectiveType = "total_spin_count",
					appearanceCondition = function(ctx)
						if ctx and ctx.activeQuests then
							for _, active in pairs(ctx.activeQuests) do
								if active == 2 or active == 13 then
									return false
								end
							end
						end

						return true
					end
				}),
				newQuest({
					target = 1,
					number = 25,
					difficulty = "상",
					description = "체력이 1인 상태로 웨이브를 승리하거나 체력을 1만 남기고 웨이브 승리시",
					name = "체력 1 로 웨이브 승리",
					id = "win_with_1_hp",
					objectiveType = "win_with_1_hp"
				}),
				newQuest({
					target = 1,
					number = 26,
					difficulty = "상",
					description = "일반 희귀도 유닛만으로 심판 웨이브 클리어시",
					name = "일반 유닛만으로 심판 웨이브 클리어",
					id = "normal_units_only_judgement",
					objectiveType = "normal_units_only_judgement",
					appearanceCondition = function(ctx)
						return ctx and (ctx.wave or 1) == 1
					end
				}),
				newQuest({
					target = 1,
					number = 27,
					difficulty = "상",
					description = "전장에 4성 이상 유닛 1명만으로 웨이브 승리시",
					name = "4성 이상 유닛 1명만으로 웨이브 승리",
					id = "win_with_one_4_star",
					objectiveType = "win_with_one_4_star",
					appearanceCondition = function(ctx)
						if not ctx or (ctx.wave or 1) > 15 then
							return false
						end

						if ctx.battlefield and ctx.battlefield.rosterUnits then
							for _, unit in ipairs(ctx.battlefield.rosterUnits) do
								if (unit.rank or 1) >= 4 then
									return true
								end
							end
						end

						return false
					end
				}),
				newQuest({
					target = 1,
					number = 28,
					difficulty = "상",
					description = "유닛 3명 이하로 승리시",
					name = "유닛 3명 이하로 승리",
					id = "win_with_3_or_fewer_units",
					objectiveType = "win_with_3_or_fewer_units",
					appearanceCondition = function(ctx)
						return (ctx.wave or 1) > 5
					end
				})
			}
		}
	}

	legacyModule.roundSpinQuest = legacyModule.byDifficulty["하"][1]

	local function eachLegacyQuest(fn)
		for _, list in pairs(legacyModule.byDifficulty) do
			for _, quest in ipairs(list) do
				fn(quest)
			end
		end
	end

	legacyModule.onRoundStart = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "round_spin_count" then
				quest:resetRoundProgress()
			end
		end)
	end

	legacyModule.resetAllProgress = function()
		eachLegacyQuest(function(quest)
			quest:resetRoundProgress()
		end)
	end

	legacyModule.exportState = function()
		local state = {}

		eachLegacyQuest(function(quest)
			if quest.id then
				state[quest.id] = {
					current = math.max(0, tonumber(quest.current or 0) or 0),
					completed = quest.completed == true
				}
			end
		end)

		return state
	end

	legacyModule.importState = function(state)
		legacyModule.resetAllProgress()

		if type(state) ~= "table" then
			return false
		end

		eachLegacyQuest(function(quest)
			local entry = quest.id and state[quest.id] or nil

			if type(entry) == "table" then
				quest.current = math.max(0, math.min(quest.target or math.huge, tonumber(entry.current or 0) or 0))
				quest.completed = entry.completed == true or (quest.target or math.huge) <= quest.current
			end
		end)

		return true
	end

	legacyModule.onSpinUsed = function(n)
		local amount = n or 1

		eachLegacyQuest(function(quest)
			if quest.objectiveType == "round_spin_count" or quest.objectiveType == "total_spin_count" then
				quest:addProgress(amount)
			end
		end)
	end

	legacyModule.onEssenceChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "essence_count" then
				quest:setProgress(value)
			end
		end)
	end

	legacyModule.onUnitsChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "same_unit_count" then
				quest:setProgress(value)
			end
		end)
	end

	legacyModule.onUniqueUnitsChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "unique_unit_count" then
				quest:setProgress(value)
			end
		end)
	end

	legacyModule.onNudgeUsed = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "no_nudge_waves" then
				quest:setProgress(0)
			end
		end)
	end

	legacyModule.onShopUsed = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "no_shop_waves" then
				quest:setProgress(0)
			end
		end)
	end

	legacyModule.onItemUsed = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "no_item_waves" then
				quest:setProgress(0)
			end
		end)
	end

	legacyModule.onClutchWin = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "clutch_win" then
				quest:setProgress(1)
			end
		end)
	end

	legacyModule.onRosterCompositionChange = function(first, second)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "ranged_units_only" then
				if not second or not not first then
					quest:setProgress(0)
				else
					quest:setProgress(1)
				end
			end
		end)
	end

	legacyModule.onAbsorb = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "total_absorb_count" then
				quest:addProgress(1)
			elseif quest.objectiveType == "no_absorb_waves" then
				quest:setProgress(0)
			end
		end)
	end

	legacyModule.onAdvancedPromotion = function()
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "advanced_promotion" then
				quest:addProgress(1)
			end
		end)
	end

	legacyModule.onRosterAbsorbChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "units_with_absorb_count" then
				quest:setProgress(value)
			end
		end)
	end

	legacyModule.onWaveEnd = function(result)
		local deaths = result and result.allyDeaths or 0
		local survivors = result and result.survivors or 0
		local victory = (result and result.victory) == true
		local onlyNormal = (result and result.usedOnlyNormalUnits) == true

		eachLegacyQuest(function(quest)
			local objective = quest.objectiveType

			if objective == "wave_deaths_le_1" then
				if victory and deaths <= 1 then
					quest:setProgress(1)
				end
			elseif objective == "win_with_one_survivor" then
				if victory and survivors == 1 then
					quest:setProgress(1)
				end
			elseif objective == "win_with_1_hp" then
				if victory and result and result.basehp == 1 then
					quest:setProgress(1)
				end
			elseif objective == "normal_units_only_judgement" then
				if victory and result and result.waveId and result.waveId % 10 == 5 and onlyNormal then
					quest:setProgress(1)
				end
			elseif objective == "win_with_one_4_star" then
				if victory and result and result.rosterCount == 1 and result.maxRank and result.maxRank >= 4 then
					quest:setProgress(1)
				end
			elseif objective == "win_with_3_or_fewer_units" then
				if victory and result and result.rosterCount and result.rosterCount <= 3 then
					quest:setProgress(1)
				end
			elseif objective == "normal_units_only_waves" then
				if victory then
					if not onlyNormal then
						quest:setProgress(0)
					else
						quest:addProgress(1)
					end
				end
			elseif objective == "no_absorb_waves" then
				if victory then
					quest:addProgress(1)
				end
			elseif objective == "no_nudge_waves" then
				if victory then
					quest:addProgress(1)
				end
			elseif objective == "no_shop_waves" then
				if victory then
					quest:addProgress(1)
				end
			elseif objective == "no_item_waves" then
				if victory then
					quest:addProgress(1)
				end
			elseif objective == "ranged_only" then
				if victory and result.hasRanged and not result.hasMelee then
					quest:setProgress(1)
				end
			elseif objective == "win_with_5_or_fewer_units" then
				if victory and (result.rosterCount or 0) <= 5 then
					quest:setProgress(1)
				end
			elseif objective == "reach_wave_10_no_3_star" and victory then
				if (result.maxRank or 0) < 3 then
					quest:setProgress(result.waveId or 0)
				else
					quest:setProgress(0)
				end
			end
		end)
	end

	legacyModule.onMaxImprintsChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "max_imprint_count" then
				if value < 3 then
					quest:setProgress(0)
				else
					quest:setProgress(1)
				end
			end
		end)
	end

	legacyModule.onMaxRankChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "max_rank_count" then
				if value < 2 then
					quest:setProgress(0)
				else
					quest:setProgress(1)
				end
			end
		end)
	end

	legacyModule.onMaxAbsorbedUniqueSymbolsChange = function(value)
		eachLegacyQuest(function(quest)
			if quest.objectiveType == "absorber_unique_symbols_3" then
				if value >= 3 then
					quest:setProgress(1)
				else
					quest:setProgress(0)
				end
			end
		end)
	end

	return legacyModule
end)()

local faction = require("src.data.faction")
local machines = require("src.game.machines")

local GRADE = {
	A = "상",
	B = "중",
	C = "하",
	S = "S"
}

local SYMBOLS = {
	D = true,
	M = true,
	W = true,
	H = true,
	A = true,
	S = true
}

local function deepCopy(value, seen)
	if type(value) ~= "table" then
		return value
	end

	if (seen or {})[value] then
		return seen[value]
	end

	local copy = {}

	seen = seen or {}
	seen[value] = copy

	for k, v in pairs(value) do
		copy[k] = deepCopy(v, seen)
	end

	return copy
end

local function countKeys(t)
	local n = 0

	for _ in pairs(t or {}) do
		n = n + 1
	end

	return n
end

local function maxImprintLevel(unit)
	local best = 0

	for _, imprint in pairs(unit.imprints or {}) do
		if imprint then
			best = math.max(best, tonumber(imprint.level) or 1)
		end
	end

	return best
end

local function isGateWave(wave, gate)
	return gate == "boss" and wave % 10 == 0 or gate == "judgment" and wave % 10 == 5 or gate == "any" and wave % 5 == 0
end

local function countGates(from, to, gate, need)
	local count = 0

	for w = from, to do
		if isGateWave(w, gate) then
			count = count + 1

			if need <= count then
				break
			end
		end
	end

	return count
end

local M = {
	byDifficulty = {
		["하"] = {},
		["중"] = {},
		["상"] = {},
		S = {}
	},
	byId = {},
	definitions = {
		{
			within = 6,
			n = 6,
			name = "수확",
			event = "win",
			kind = "count",
			id = "C01"
		},
		{
			within = 4,
			n = 1,
			name = "첫 전직",
			event = "rank2",
			kind = "count",
			id = "C02"
		},
		{
			within = 5,
			n = 1,
			name = "숙련자",
			event = "imprints2",
			kind = "count",
			id = "C03"
		},
		{
			within = 6,
			n = 5,
			name = "집중 흡수",
			event = "absorb",
			kind = "count",
			id = "C04"
		},
		{
			name = "굳건한 셋",
			n = 3,
			maxWave = 150,
			kind = "streak",
			id = "C05",
			conditions = {
				deaths = 1
			}
		},
		{
			name = "건강한 셋",
			n = 3,
			maxWave = 150,
			kind = "streak",
			id = "C06",
			conditions = {
				hp = 0.7
			}
		},
		{
			name = "손대지 않는 승부",
			n = 4,
			kind = "streak",
			id = "C07",
			conditions = {
				zero = "nudge"
			}
		},
		{
			name = "상점 없는 원정",
			n = 4,
			kind = "streak",
			id = "C08",
			conditions = {
				zero = "shop"
			}
		},
		{
			name = "올인",
			n = 5,
			event = "spin",
			kind = "wave",
			id = "C09"
		},
		{
			name = "비축 자금",
			n = 3,
			minWave = 2,
			kind = "streak",
			id = "C10",
			conditions = {
				gold = 500
			}
		},
		{
			name = "같은 깃발",
			n = 3,
			kind = "streak",
			id = "C11",
			makeup = true,
			conditions = {
				same = 3
			}
		},
		{
			name = "가벼운 심판",
			n = 1,
			gate = "judgment",
			maxWave = 150,
			kind = "gate",
			id = "C12",
			conditions = {
				deaths = 1
			}
		},
		{
			name = "건강한 심판",
			n = 1,
			gate = "judgment",
			maxWave = 150,
			kind = "gate",
			id = "C13",
			conditions = {
				hp = 0.5
			}
		},
		{
			name = "신병 둘",
			n = 1,
			gate = "judgment",
			maxWave = 5,
			kind = "gate",
			id = "C14",
			conditions = {
				recruits = 2
			}
		},
		{
			name = "네 계열의 심판",
			n = 1,
			gate = "judgment",
			minWave = 6,
			kind = "gate",
			id = "C15",
			makeup = true,
			conditions = {
				families = 4
			}
		},
		{
			within = 4,
			n = 2,
			name = "한 번에 둘",
			event = "win",
			kind = "wave",
			id = "C16"
		},
		{
			within = 7,
			n = 2,
			name = "두 칸의 차이",
			event = "assist",
			kind = "count",
			id = "C17"
		},
		{
			name = "다섯의 대열",
			n = 4,
			kind = "streak",
			id = "C18",
			makeup = true,
			conditions = {
				units_min = 5
			}
		},
		{
			within = 3,
			n = 1,
			name = "도박사의 본능",
			event = "poorwin",
			kind = "count",
			id = "C19"
		},
		{
			name = "홀수의 법칙",
			n = 3,
			kind = "streak",
			id = "C20",
			makeup = true,
			conditions = {
				odd = true
			}
		},
		{
			within = 8,
			n = 9,
			name = "쏟아지는 수확",
			event = "win",
			kind = "count",
			id = "B01"
		},
		{
			within = 8,
			n = 2,
			name = "두 명의 2성",
			event = "rank2",
			kind = "count",
			id = "B02"
		},
		{
			within = 5,
			n = 1,
			name = "깊어진 각인",
			event = "imprint3",
			kind = "count",
			id = "B03"
		},
		{
			name = "흠 없는 셋",
			n = 3,
			maxWave = 150,
			kind = "streak",
			id = "B04",
			conditions = {
				deaths = 0
			}
		},
		{
			name = "건강한 넷",
			n = 4,
			maxWave = 120,
			kind = "streak",
			id = "B05",
			conditions = {
				hp = 0.7
			}
		},
		{
			name = "봉인된 넛지",
			n = 5,
			kind = "streak",
			id = "B06",
			conditions = {
				zero = "nudge"
			}
		},
		{
			name = "자급자족",
			n = 6,
			kind = "streak",
			id = "B07",
			conditions = {
				zero = "shop"
			}
		},
		{
			name = "세 베테랑",
			n = 3,
			kind = "streak",
			id = "B08",
			makeup = true,
			conditions = {
				rank2 = 3
			}
		},
		{
			within = 8,
			n = 3,
			name = "세 칸의 차이",
			event = "assist",
			kind = "count",
			id = "B09"
		},
		{
			name = "전쟁 자금",
			n = 3,
			minWave = 2,
			kind = "streak",
			id = "B10",
			conditions = {
				gold = 1200
			}
		},
		{
			name = "한 번에 셋",
			n = 3,
			event = "win",
			kind = "wave",
			id = "B11"
		},
		{
			name = "무손실 공략",
			n = 1,
			gate = "judgment",
			maxWave = 120,
			kind = "gate",
			id = "B12",
			conditions = {
				deaths = 0
			}
		},
		{
			name = "보스 공략",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "B13",
			conditions = {
				deaths = 1
			}
		},
		{
			name = "2성의 저력",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "B14",
			makeup = true,
			conditions = {
				rank2 = 2
			}
		},
		{
			name = "거뜬한 심판",
			n = 1,
			gate = "judgment",
			maxWave = 120,
			kind = "gate",
			id = "B15",
			conditions = {
				hp = 0.7
			}
		},
		{
			name = "같은 깃발의 심판",
			n = 1,
			gate = "judgment",
			minWave = 6,
			kind = "gate",
			id = "B16",
			makeup = true,
			conditions = {
				same = 4
			}
		},
		{
			name = "결속",
			n = 3,
			kind = "streak",
			id = "B17",
			makeup = true,
			conditions = {
				synergy = {
					1
				}
			}
		},
		{
			within = 7,
			n = 2,
			name = "두 줄의 행운",
			event = "win",
			kind = "spin",
			id = "B18"
		},
		{
			within = 8,
			n = 2,
			name = "운명의 선택",
			event = "families",
			kind = "spin",
			id = "B19"
		},
		{
			within = 10,
			n = 1,
			name = "구사일생",
			event = "lastone",
			kind = "count",
			id = "B20"
		},
		{
			name = "신병 훈련소",
			n = 1,
			gate = "judgment",
			minWave = 6,
			kind = "gate",
			id = "B21",
			makeup = true,
			conditions = {
				rank1 = 3
			}
		},
		{
			name = "릴레이 경주",
			n = 3,
			kind = "streak",
			id = "B22",
			conditions = {
				relay = true
			}
		},
		{
			within = 8,
			n = 11,
			name = "폭풍 수확",
			event = "win",
			kind = "count",
			id = "A01"
		},
		{
			within = 10,
			n = 1,
			fresh = true,
			event = "rank3",
			kind = "count",
			id = "A02",
			name = "완성형"
		},
		{
			within = 7,
			n = 1,
			name = "각인의 달인",
			event = "imprint4",
			kind = "count",
			id = "A03"
		},
		{
			name = "흠 없는 다섯",
			n = 5,
			minWave = 11,
			maxWave = 120,
			kind = "streak",
			id = "A04",
			conditions = {
				deaths = 0
			}
		},
		{
			name = "압도적 셋",
			n = 3,
			maxWave = 120,
			kind = "streak",
			id = "A05",
			conditions = {
				hp = 0.8
			}
		},
		{
			within = 9,
			n = 4,
			name = "네 칸의 차이",
			event = "assist",
			kind = "count",
			id = "A06"
		},
		{
			name = "고립된 원정",
			n = 5,
			kind = "streak",
			id = "A07",
			conditions = {
				zero = {
					"nudge",
					"shop"
				}
			}
		},
		{
			name = "다섯 계열의 보스",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "A08",
			makeup = true,
			conditions = {
				families = 5
			}
		},
		{
			name = "한 번에 네 줄",
			n = 4,
			event = "line",
			kind = "wave",
			id = "A09"
		},
		{
			name = "잠긴 금고",
			n = 3,
			minWave = 2,
			kind = "streak",
			id = "A10",
			conditions = {
				gold = 2000
			}
		},
		{
			name = "끈질긴 여섯",
			n = 6,
			maxWave = 120,
			kind = "streak",
			id = "A11",
			conditions = {
				deaths = 1
			}
		},
		{
			name = "압도적 공략",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "A12",
			conditions = {
				hp = 0.5
			}
		},
		{
			name = "무손실 보스",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "A13",
			conditions = {
				deaths = 0
			}
		},
		{
			name = "같은 깃발의 보스",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "A14",
			makeup = true,
			conditions = {
				same = 5
			}
		},
		{
			within = 8,
			n = 2,
			name = "깊어진 각인 둘",
			event = "imprint3",
			kind = "count",
			id = "A15"
		},
		{
			name = "이중 결속",
			n = 3,
			kind = "streak",
			id = "A16",
			makeup = true,
			conditions = {
				synergy = {
					1,
					1
				}
			}
		},
		{
			name = "여섯 개의 운명",
			n = 1,
			gate = "boss",
			kind = "gate",
			id = "A17",
			makeup = true,
			conditions = {
				families = 6
			}
		},
		{
			within = 10,
			n = 6,
			name = "여섯 계열의 축복",
			event = "summonfamily",
			kind = "count",
			id = "A18"
		},
		{
			name = "연속 공략",
			n = 2,
			gate = "judgment",
			maxWave = 120,
			kind = "gate",
			id = "S01",
			conditions = {
				deaths = 0
			}
		},
		{
			within = 10,
			n = 16,
			name = "끝없는 수확",
			event = "win",
			kind = "count",
			id = "S02"
		},
		{
			name = "끈질긴 일곱",
			n = 7,
			minWave = 11,
			maxWave = 120,
			kind = "streak",
			id = "S03",
			conditions = {
				deaths = 1
			}
		},
		{
			within = 9,
			n = 1,
			name = "각인의 정점",
			event = "imprint5",
			kind = "count",
			id = "S04"
		},
		{
			within = 10,
			n = 3,
			name = "세 명의 2성",
			event = "rank2",
			kind = "count",
			id = "S05"
		},
		{
			within = 14,
			n = 2,
			minWave = 11,
			event = "rank3",
			kind = "count",
			id = "S06",
			name = "두 명의 완성형"
		},
		{
			name = "철벽의 다섯",
			n = 5,
			minWave = 11,
			maxWave = 120,
			kind = "streak",
			id = "S07",
			conditions = {
				hp = 0.7
			}
		},
		{
			name = "결속된 군단",
			n = 5,
			minWave = 11,
			maxWave = 120,
			kind = "streak",
			id = "S08",
			conditions = {
				deaths = 1,
				synergy = {
					1,
					1
				}
			}
		}
	},
	UNIT_TEST = {
		rank2 = function(unit)
			return (tonumber(unit.rank) or 1) >= 2
		end,
		rank3 = function(unit)
			return (tonumber(unit.rank) or 1) >= 3
		end,
		imprints2 = function(unit)
			local count = 0

			for _, imprint in pairs(unit.imprints or {}) do
				if imprint then
					count = count + 1
				end
			end

			return count >= 2
		end,
		imprint2 = function(unit)
			return maxImprintLevel(unit) >= 2
		end,
		imprint3 = function(unit)
			return maxImprintLevel(unit) >= 3
		end,
		imprint4 = function(unit)
			return maxImprintLevel(unit) >= 4
		end,
		imprint5 = function(unit)
			return maxImprintLevel(unit) >= 5
		end
	},
	runtime = {
		counts = {}
	}
}

M.get = function(id)
	if M.byId[id] then
		return M.byId[id]
	end

	for _, list in pairs(legacy.byDifficulty) do
		for _, quest in ipairs(list) do
			if quest.number == id then
				return quest
			end
		end
	end
end

M.currentWave = function()
	local rt = M.runtime

	if rt.start and rt.wave then
		return rt.wave
	end

	return (rt.bf and rt.bf.wave and rt.bf.wave.id or 0) + 1
end

for _, def in ipairs(M.definitions) do
	def.conditions = def.conditions or {}
	def.number = def.id
	def.grade = def.id:sub(1, 1)
	def.difficulty = GRADE[def.grade]
	def.target = def.kind == "spin" and 1 or def.n
	def.current = 0
	def.completed = false
	def.failed = false
	def.history = {}

	def.resetRoundProgress = function(self)
		self.current = 0
		self.completed = false
		self.failed = false
		self.history = {}
		self.completedWave = nil
		self.seen = nil
		self.familiesSeen = nil
	end

	def.getProgressText = function(self)
		return string.format("%d/%d", self.current, self.target)
	end

	def.setProgress = function(self, value)
		self.current = math.max(0, math.min(self.target, value))

		if self.target <= self.current and not self.completed then
			self.completedWave = M.currentWave()

			require("src.game.achievements").onQuestDone(self.id)
		end

		self.completed = self.target <= self.current
	end

	def.addProgress = function(self, amount)
		if not self.completed and not self.failed then
			self:setProgress(self.current + (amount or 1))
		end
	end

	def.isAvailable = function(self, ctx)
		return M.isAvailable(self, ctx)
	end

	-- Note: the original calls this with a colon (M:isAvailable(self)), so
	-- M.isAvailable receives M itself as the quest argument.
	def.appearanceCondition = function(self)
		return M:isAvailable(self)
	end

	M.byId[def.id] = def

	table.insert(M.byDifficulty[def.difficulty], def)
end

M.roundSpinQuest = legacy.roundSpinQuest

function M.context(ui, bf, overrides)
	local ctx = {
		initial = false,
		coins = 0,
		ui = ui,
		battlefield = bf,
		roster = bf and bf.rosterUnits or {},
		difficulty = bf and bf.difficulty or 1,
		wave = (bf and bf.wave and bf.wave.id or 0) + 1,
		essence = bf and bf.essence or 0,
		machine = machines.get()
	}

	local hook = rawget(_G, "__slotQuestContext")

	if hook then
		local override = hook()

		if override and override.battlefield == bf then
			for k, v in pairs(override) do
				ctx[k] = v
			end
		end
	end

	for k, v in pairs(overrides or {}) do
		ctx[k] = v
	end

	ctx.finalWave = ctx.endless and math.huge or ctx.finalWave or ctx.difficulty * 10
	ctx.roster = ctx.battlefield and ctx.battlefield.rosterUnits or ctx.roster or {}

	return ctx
end

local function lastWaveOf(ctx)
	return ctx.endless and math.huge or ctx.finalWave - 1
end

function M.cycleEnd(ctx)
	return math.min(lastWaveOf(ctx), math.ceil(ctx.wave / 10) * 10)
end

function M.bind(ui, bf)
	M.runtime.ui = ui
	M.runtime.bf = bf
end

function M.resetAllProgress()
	legacy.resetAllProgress()

	for _, def in ipairs(M.definitions) do
		def.resetRoundProgress(def)

		def.assignedWave = nil
		def.deadline = nil
		def.machine = nil
	end

	M.runtime = {
		counts = {}
	}
end

function M.onRoundStart()
	legacy.onRoundStart()
end

function M.action(name, amount)
	local rt = M.runtime

	if not rt.ui or not rt.ui._stoneInitialized then
		return
	end

	rt.counts[name] = (rt.counts[name] or 0) + (amount or 1)
end

local function activeQuests()
	local list = {}
	local rt = M.runtime

	if not rt.ui or not rt.ui._stoneInitialized then
		return list, 0, 0
	end

	local wave = M.currentWave()
	local lastWave = lastWaveOf(M.context(rt.ui, rt.bf))

	for _, id in pairs(rt.ui._stoneQuests or {}) do
		local q = M.byId[id]

		if q and q.assignedWave and q.assignedWave <= wave and wave <= lastWave and not q.completed and not q.failed and (not q.deadline or q.deadline >= wave) then
			list[#list + 1] = q
		end
	end

	return list, wave, lastWave
end

function M.progress(event, amount, lines)
	local rt = M.runtime

	for _, q in ipairs(activeQuests()) do
		if q.event == event then
			if q.kind == "count" then
				q:setProgress(q.current + (amount or 1))
			elseif q.kind == "wave" then
				q:setProgress(rt.counts[event] or 0)
			elseif q.kind == "spin" and q.n <= (lines or 0) then
				q.setProgress(q, 1)
			end
		end
	end
end

function M.onSlotWin(result)
	if not result or not result.won or result.stonePack then
		return
	end

	local lineList = result.newWinningLines or result.winningLines or {}
	local lines = math.max(1, #lineList)
	local assisted = result.allWinningLinesAfterNudge ~= nil

	M.action("win")
	M.progress("win", 1, lines)
	M.action("line", lines)
	M.progress("line", lines)

	if assisted then
		M.action("assist")
		M.progress("assist", 1, lines)
	end

	local hook = rawget(_G, "__slotQuestContext")
	local override = hook and hook()

	if override and (tonumber(override.coins) or math.huge) <= 200 then
		M.action("poorwin")
		M.progress("poorwin", 1)
	end

	local seen = {}
	local familyCount = 0

	for _, lineIdx in ipairs(lineList) do
		local symbol = result.symbolsByLine and result.symbolsByLine[lineIdx]

		if SYMBOLS[symbol] and not seen[symbol] then
			seen[symbol] = true
			familyCount = familyCount + 1
		end
	end

	M.progress("families", 1, familyCount)

	if familyCount > 0 then
		for _, q in ipairs(activeQuests()) do
			if q.event == "summonfamily" then
				q.familiesSeen = q.familiesSeen or {}

				for symbol in pairs(seen) do
					q.familiesSeen[symbol] = true
				end

				q.setProgress(q, countKeys(q.familiesSeen))
			end
		end
	end
end

function M.refreshRoster()
	local rt = M.runtime

	if not rt.ui or not rt.ui._stoneInitialized or not rt.bf then
		return
	end

	local roster = rt.bf.rosterUnits or {}
	local active = {}

	for _, q in ipairs(activeQuests()) do
		active[q] = true
	end

	for _, id in pairs(rt.ui._stoneQuests or {}) do
		local q = M.byId[id]

		if q and M.UNIT_TEST[q.event] and q.assignedWave and not q.completed and not q.failed then
			local test = M.UNIT_TEST[q.event]

			if not q.seen then
				q.seen = setmetatable({}, {
					__mode = "k"
				})

				for _, unit in ipairs(roster) do
					if test(unit) then
						q.seen[unit] = true
					end
				end
			elseif active[q] then
				for _, unit in ipairs(roster) do
					if not q.seen[unit] and test(unit) then
						q.seen[unit] = true

						q.setProgress(q, q.current + 1)
					end
				end
			end
		end
	end
end

function M.onSpinUsed(n, skipNew)
	legacy.onSpinUsed(n)

	if not skipNew then
		M.action("spin", n)
		M.progress("spin", n)
	end
end

function M.onNudgeUsed()
	legacy.onNudgeUsed()
	M.action("nudge")
end

function M.onBlastUsed()
	M.action("blast")
end

function M.onShopUsed()
	legacy.onShopUsed()
	M.action("shop")
end

function M.onAbsorb()
	legacy.onAbsorb()
	M.action("absorb")
	M.progress("absorb", 1)
end

function M.onAcquire(bf, amount)
	if M.runtime.bf == bf then
		M.action("acquire", amount)
	end
end

for _, name in ipairs({
	"onEssenceChange",
	"onUnitsChange",
	"onUniqueUnitsChange",
	"onItemUsed",
	"onClutchWin",
	"onRosterCompositionChange",
	"onAdvancedPromotion",
	"onRosterAbsorbChange",
	"onMaxImprintsChange",
	"onMaxAbsorbedUniqueSymbolsChange"
}) do
	M[name] = legacy[name]
end

function M.onMaxRankChange(value)
	legacy.onMaxRankChange(value)
	M.refreshRoster()
end

function M.features(ctx)
	local f = {
		evenLV = 0,
		rank2 = 0,
		rank1 = 0,
		units = #ctx.roster,
		families = {},
		ranks = {},
		coins = ctx.coins or 0,
		essence = ctx.essence or 0,
		factions = faction.countUniqueTypes(ctx.roster),
		tiers = {}
	}

	for _, unit in ipairs(ctx.roster) do
		if SYMBOLS[unit.sym] then
			f.families[unit.sym] = (f.families[unit.sym] or 0) + 1
		end

		local rank = tonumber(unit.rank) or 1

		f.ranks[#f.ranks + 1] = rank

		if rank == 1 then
			f.rank1 = f.rank1 + 1
		end

		if rank >= 2 then
			f.rank2 = f.rank2 + 1
		end

		if math.max(1, math.floor(tonumber(unit.absorbLV) or 1)) % 2 == 0 then
			f.evenLV = f.evenLV + 1
		end
	end

	for fid, count in pairs(f.factions) do
		local tier = 0

		for i, threshold in ipairs(faction.getThresholds(fid) or {}) do
			if threshold <= count then
				tier = i
			end
		end

		f.tiers[#f.tiers + 1] = tier
	end

	table.sort(f.tiers, function(a, b)
		return b < a
	end)

	f.familyCount = countKeys(f.families)
	f.maxSame = 0

	for _, count in pairs(f.families) do
		f.maxSame = math.max(f.maxSame, count)
	end

	return f
end

function M.beginBattle(bf, ctx)
	if M.runtime.bf ~= bf then
		return
	end

	M.refreshRoster()

	ctx = ctx or M.context(M.runtime.ui, bf)

	local rt = M.runtime

	rt.start = M.features(ctx)
	rt.wave = bf.wave.id
	rt.refs = {}
	rt.dead = {}
	rt.ending = nil
	rt.names = {}

	for i, unit in ipairs(ctx.roster) do
		rt.refs[i] = unit.allyRef
		rt.names[i] = tostring(unit.subclassName or unit.subclass or unit.name or unit.sym or i)
	end
end

function M.onDeath(bf, ref)
	if M.runtime.bf ~= bf then
		return
	end

	local rt = M.runtime

	for _, r in pairs(rt.refs or {}) do
		if r == ref then
			rt.dead[ref] = true

			break
		end
	end
end

function M.captureEnd(bf)
	local rt = M.runtime

	if rt.bf ~= bf or not rt.start then
		return
	end

	local ending = {
		recruits = 0,
		survivors = 0,
		hp = 1,
		deaths = countKeys(rt.dead)
	}
	local hpSum = 0
	local maxSum = 0
	local topDamage = 0

	for i = 1, rt.start.units do
		local ref = rt.refs and rt.refs[i]
		local alive = ref and ref.alive == true and not ref.dying and (ref.hp or 0) > 0
		local maxhp = math.max(1, tonumber(ref and ref.maxhp) or 1)

		hpSum = hpSum + (alive and math.max(0, math.min(maxhp, ref.hp or 0)) or 0)
		maxSum = maxSum + maxhp

		if alive and rt.start.ranks[i] == 1 then
			ending.recruits = ending.recruits + 1
		end

		if alive then
			ending.survivors = ending.survivors + 1
		end

		if topDamage < (tonumber(ref and ref._battleDamageDealt) or 0) then
			topDamage = tonumber(ref and ref._battleDamageDealt) or 0
			ending.top = rt.names and rt.names[i]
		end
	end

	if maxSum > 0 then
		ending.hp = hpSum / maxSum
	end

	rt.ending = ending
end

function M.matches(q, start, ending, counts)
	if not start or start.units < 1 then
		return false
	end

	for key, need in pairs(q.conditions) do
		if key == "zero" then
			for _, z in ipairs(type(need) == "table" and need or {
				need
			}) do
				if (counts[z == "nudge" and q.machine == "blast" and "blast" or z] or 0) > 0 then
					return false
				end
			end
		elseif key == "spins" and need < (counts.spin or 0) then
			return false
		elseif key == "gold" and start.coins < need then
			return false
		elseif key == "essence" and start.essence < need then
			return false
		elseif key == "units_min" and start.units < need then
			return false
		elseif key == "units_max" and need < start.units then
			return false
		elseif key == "rank2" and start.rank2 < need then
			return false
		elseif key == "rank1" and start.rank1 < need then
			return false
		elseif key == "odd" and (start.evenLV or 0) > 0 then
			return false
		elseif key == "relay" and (not ending or not ending.top) then
			return false
		elseif key == "recruits" and ending.recruits < need then
			return false
		elseif key == "deaths" and need < ending.deaths then
			return false
		elseif key == "hp" and need > ending.hp + 1e-09 then
			return false
		elseif key == "same" and start.maxSame < need then
			return false
		elseif key == "families" and start.familyCount < need then
			return false
		elseif key == "one_family" and (start.familyCount ~= 1 or start.maxSame ~= start.units) then
			return false
		elseif key == "synergy" then
			for i, tierNeed in ipairs(need) do
				if tierNeed > (start.tiers[i] or 0) then
					return false
				end
			end
		end
	end

	return true
end

function M.onWaveEnd(result)
	legacy.onWaveEnd(result)

	local rt = M.runtime
	local waveId = tonumber(result and result.waveId)

	if not waveId or not rt.ui or not rt.start or rt.wave ~= waveId or rt.lastFinished == waveId then
		return
	end

	if not rt.ending then
		M.captureEnd(rt.bf)
	end

	M.refreshRoster()

	local ctx = M.context(rt.ui, rt.bf)
	local cycleEnd = M.cycleEnd(ctx)

	for _, id in pairs(rt.ui._stoneQuests or {}) do
		local q = M.byId[id]

		if q and not q.completed and not q.failed and q.assignedWave and q.assignedWave <= waveId then
			local continuing = result.victory == true and waveId < ctx.finalWave

			if q.kind == "streak" then
				if not continuing or not M.matches(q, rt.start, rt.ending, rt.counts) then
					q.history = {}
				else
					local topName = (q.conditions.relay and rt.ending and rt.ending.top) or nil

					if topName then
						for i = #q.history, 1, -1 do
							if q.history[i].top == topName then
								for _ = 1, i do
									table.remove(q.history, 1)
								end

								break
							end
						end
					end

					q.history[#q.history + 1] = {
						wave = waveId,
						spins = rt.counts.spin or 0,
						top = topName
					}

					while q.n < #q.history do
						table.remove(q.history, 1)
					end
				end

				q:setProgress(#q.history)

				if not q.completed and math.min(cycleEnd, q.deadline or cycleEnd) - waveId < q.n - q.current then
					q.failed = true
				end
			elseif q.kind == "gate" then
				if isGateWave(waveId, q.gate) then
					if continuing and M.matches(q, rt.start, rt.ending, rt.counts) then
						q:setProgress(q.current + 1)
					else
						q.failed = true
					end
				end

				if not q.completed and not q.failed and countGates(waveId + 1, cycleEnd, q.gate, q.n - q.current) < q.n - q.current then
					q.failed = true
				end
			else
				if q.event == "lastone" and continuing and rt.ending and rt.ending.survivors == 1 then
					q:setProgress(q.current + 1)
				end

				if q.kind == "wave" then
					q.current = 0
				end

				if not q.completed and (q.deadline and q.deadline <= waveId or cycleEnd <= waveId) then
					q.failed = true
				end
			end
		end
	end

	rt.lastFinished = waveId
	rt.counts = {}
	rt.start = nil
	rt.ending = nil
	rt.refs = nil
	rt.dead = nil
end

local EXPORT_FIELDS = {
	"current",
	"completed",
	"failed",
	"history",
	"assignedWave",
	"deadline",
	"machine",
	"completedWave",
	"familiesSeen"
}

local MIGRATION_SET_A = {
	B16 = true,
	A11 = true,
	B13 = true,
	C12 = true,
	A14 = true,
	A13 = true,
	B08 = true,
	B15 = true,
	C09 = true
}

local MIGRATIONS = {
	[4] = {
		A09 = true
	},
	[5] = MIGRATION_SET_A
}

for id in pairs(MIGRATION_SET_A) do
	MIGRATIONS[4][id] = true
end

function M.exportState()
	local state = {
		version = 6,
		legacy = legacy.exportState(),
		quests = {},
		counts = deepCopy(M.runtime.counts),
		lastFinished = M.runtime.lastFinished
	}

	for _, def in ipairs(M.definitions) do
		if def.assignedWave then
			local entry = {}

			for _, field in ipairs(EXPORT_FIELDS) do
				entry[field] = deepCopy(def[field])
			end

			state.quests[def.id] = entry
		end
	end

	return state
end

function M.importState(state)
	M.resetAllProgress()

	if type(state) ~= "table" then
		return false
	end

	if state.version ~= 2 and state.version ~= 3 and state.version ~= 4 and state.version ~= 5 and state.version ~= 6 then
		return legacy.importState(state)
	end

	legacy.importState(state.legacy)

	local migration = MIGRATIONS[state.version] or {}

	for id, saved in pairs(state.quests or {}) do
		local q = M.byId[id]

		if q and type(saved) == "table" then
			if migration[id] then
				if saved.completed == true then
					q.current = q.target
					q.completed = true
					q.assignedWave = saved.assignedWave
					q.machine = saved.machine
					q.completedWave = saved.completedWave
				end
			elseif state.version >= 4 then
				for _, field in ipairs(EXPORT_FIELDS) do
					q[field] = deepCopy(saved[field])
				end

				q.history = q.history or {}
				q.failed = q.failed == true
				q.completed = q.completed == true
				q.current = math.min(q.target, math.max(0, tonumber(q.current) or 0))

				if q.assignedWave and not q.failed and not q.completed and q.target > 0 and q.target <= q.current then
					q:setProgress(q.current)
				end
			elseif saved.completed == true then
				q.current = q.target
				q.completed = true
				q.assignedWave = saved.assignedWave
				q.machine = saved.machine
			end
		end
	end

	if state.version >= 3 then
		M.runtime.counts = deepCopy(state.counts or {})
		M.runtime.lastFinished = state.lastFinished
	end

	return true
end

function M.isAvailable(q, ctx)
	ctx = ctx or M.context(M.runtime.ui, M.runtime.bf)

	if not ctx.finalWave then
		ctx = M.context(ctx.ui, ctx.battlefield, ctx)
	end

	if q.grade == "S" and not ctx.endless then
		return false
	end

	if q.conditions.synergy and not faction.isEnabled() then
		return false
	end

	if M.usesNudge(q) and ctx.machine ~= "nudge" and ctx.machine ~= "blast" then
		return false
	end

	if q.minWave and ctx.wave < q.minWave or q.maxWave and q.maxWave < ctx.wave then
		return false
	end

	local lastWave = lastWaveOf(ctx)

	if lastWave < ctx.wave then
		return false
	end

	if q.within and lastWave < ctx.wave + q.within - 1 then
		return false
	end

	local remaining = M.cycleEnd(ctx) - ctx.wave + 1

	if q.kind == "streak" and remaining < q.n + 2 then
		return false
	end

	if q.kind == "wave" and not q.within and remaining < 4 then
		return false
	end

	if q.kind == "gate" and countGates(ctx.wave, lastWave, q.gate, q.n) < q.n then
		return false
	end

	if q.n == 1 and q.event and q.event:find("imprint", 1, true) and M.UNIT_TEST[q.event] then
		for _, unit in ipairs(ctx.roster or {}) do
			if M.UNIT_TEST[q.event](unit) then
				return false
			end
		end
	end

	if q.fresh then
		for _, unit in ipairs(ctx.roster or {}) do
			if M.UNIT_TEST.rank2(unit) then
				return false
			end
		end
	end

	if q.makeup and #(ctx.roster or {}) > 0 and M.matches(q, M.features(ctx), {
		recruits = 0,
		deaths = 0,
		hp = 1
	}, {}) then
		return false
	end

	if #(ctx.roster or {}) > 0 then
		if ctx.wave >= 11 and M.makeupGap(q, M.features(ctx)) > 1 then
			return false
		end

		if q.kind == "count" and M.rosterRoom(q, ctx) < q.n then
			return false
		end
	end

	return true
end

function M.makeupGap(q, f)
	local gap = 0

	for key, need in pairs(q.conditions or {}) do
		local g = 0

		if key == "same" then
			g = need - f.maxSame
		elseif key == "families" then
			g = need - f.familyCount
		elseif key == "units_min" then
			g = need - f.units
		elseif key == "rank2" then
			g = need - f.rank2
		elseif key == "rank1" then
			g = need - f.rank1
		elseif key == "odd" then
			g = f.evenLV or 0
		elseif key == "synergy" then
			local deficits = {}

			for fid, count in pairs(f.factions or {}) do
				local first = (faction.getThresholds(fid) or {})[1]

				if first then
					deficits[#deficits + 1] = math.max(0, first - count)
				end
			end

			table.sort(deficits)

			for i = 1, #need do
				g = g + (deficits[i] or 2)
			end
		end

		if gap < g then
			gap = g
		end
	end

	return gap
end

function M.rosterRoom(q, ctx)
	local test = M.UNIT_TEST[q.event]

	if not test then
		return math.huge
	end

	local missing = 0

	for _, unit in ipairs(ctx.roster or {}) do
		if not test(unit) then
			missing = missing + 1
		end
	end

	local upg = package.loaded["src.ui.upgrade"]

	return missing + math.max(0, (ctx.unitCap or 5 + (tonumber(type(upg) == "table" and upg.getMaxUnitBonus and upg.getMaxUnitBonus()) or 0)) - (ctx.battlefield and upg.getOwnedUnitCount and upg:getOwnedUnitCount() or #(ctx.roster or {})))
end

function M.usesNudge(q)
	if q.event == "assist" then
		return true
	end

	local zero = q.conditions and q.conditions.zero

	if type(zero) == "table" then
		for _, z in ipairs(zero) do
			if z == "nudge" then
				return true
			end
		end

		return false
	end

	return zero == "nudge"
end

local TAGS = {}

for tag, ids in pairs({
	harvest = {
		"C01",
		"B01",
		"A01",
		"S02"
	},
	burst = {
		"C16",
		"B11",
		"A09"
	},
	promote = {
		"C02",
		"B02",
		"A02",
		"B08",
		"B14",
		"S05",
		"S06"
	},
	imprint = {
		"C03",
		"B03",
		"A03",
		"A15",
		"S04"
	},
	absorb = {
		"C04"
	},
	deaths = {
		"C05",
		"B04",
		"A04",
		"A11",
		"S03",
		"S08",
		"B20"
	},
	health = {
		"C06",
		"B05",
		"A05",
		"S07"
	},
	nudge = {
		"C07",
		"C17",
		"B06",
		"B09",
		"A06",
		"A07"
	},
	shop = {
		"C08",
		"B07",
		"A07"
	},
	hoard = {
		"C09",
		"C10",
		"B10",
		"A10",
		"C19"
	},
	family = {
		"C11",
		"B16",
		"A14"
	},
	gatehealth = {
		"C13",
		"B15",
		"A12"
	},
	recruits = {
		"C14",
		"B21"
	},
	variety = {
		"C15",
		"A08",
		"A17",
		"A18"
	},
	crowd = {
		"C18"
	},
	gateclean = {
		"C12",
		"B12",
		"B13",
		"A13",
		"S01"
	},
	synergy = {
		"B17",
		"A16",
		"S08"
	},
	lines = {
		"B18",
		"A09",
		"B19"
	},
	parity = {
		"C20"
	},
	relay = {
		"B22"
	}
}) do
	for _, id in ipairs(ids) do
		TAGS[id] = TAGS[id] or {}
		TAGS[id][tag] = true
	end
end

local function sharesTag(a, b)
	for tag in pairs(TAGS[a.id] or {}) do
		if (TAGS[b.id] or {})[tag] then
			return true
		end
	end

	return false
end

local function minUnits(c)
	return math.max(c.units_min or 1, c.families or 0, c.same or 0, c.recruits or 0, c.rank2 or 0, c.rank1 or 0)
end

local CONFLICT = {
	absorb = {
		A02 = true,
		C04 = true,
		A15 = true,
		A03 = true,
		C03 = true,
		B03 = true,
		C02 = true,
		S06 = true,
		B02 = true,
		S05 = true,
		B08 = true,
		S04 = true,
		B14 = true
	},
	spin = {
		B11 = true,
		S02 = true,
		A01 = true,
		B18 = true,
		B19 = true,
		C19 = true,
		A09 = true,
		C17 = true,
		A18 = true,
		C16 = true,
		B09 = true,
		B01 = true,
		A06 = true,
		C01 = true,
		C09 = true
	}
}

-- Parallel table to CONFLICT; in the original every set here is empty.
local CONFLICT_EMPTY = {
	absorb = {},
	spin = {}
}

function M.restricted(q)
	local c = q.conditions or {}

	return c.zero ~= nil or c.spins ~= nil
end

function M.compatible(a, b)
	if not a.conditions or not b.conditions then
		return true
	end

	if sharesTag(a, b) then
		return false
	end

	for kind, set in pairs(CONFLICT) do
		if set[a.id] and CONFLICT_EMPTY[kind][b.id] then
			return false
		end

		if set[b.id] and CONFLICT_EMPTY[kind][a.id] then
			return false
		end
	end

	local gatePair = (a.kind == "gate" and b.kind == "gate" and (a.gate == b.gate or a.gate == "any" or b.gate == "any")) or (a.kind == "gate" and b.kind == "streak") or (a.kind == "streak" and b.kind == "gate")

	if not gatePair then
		return true
	end

	if (a.conditions.units_max or math.huge) < minUnits(b.conditions) or (b.conditions.units_max or math.huge) < minUnits(a.conditions) then
		return false
	end

	if a.conditions.one_family and (b.conditions.families or 0) > 1 then
		return false
	end

	if b.conditions.one_family and (a.conditions.families or 0) > 1 then
		return false
	end

	return true
end

function M.assign(q, ctx)
	q:resetRoundProgress()

	q.assignedWave = ctx.wave
	q.machine = ctx.machine
	q.deadline = q.within and ctx.wave + q.within - 1 or (q.kind == "streak" or q.kind == "wave") and M.cycleEnd(ctx) or nil

	if M.UNIT_TEST[q.event] then
		q.seen = setmetatable({}, {
			__mode = "k"
		})

		for _, unit in ipairs(ctx.roster or {}) do
			if M.UNIT_TEST[q.event](unit) then
				q.seen[unit] = true
			end
		end
	end
end

function M.description(q, lang)
	local language = require("src.data.language")

	if not q.conditions then
		return language.getQuestName(q.id, q.name, lang)
	end

	local key = "quest.desc." .. q.id

	if q.machine == "blast" and M.usesNudge(q) then
		key = key .. ".blast"
	end

	return language.getText(key, lang)
end

local highlightTermsCache = {}

function M.highlightTerms(lang)
	lang = lang or "ko"

	if highlightTermsCache[lang] == nil then
		local language = require("src.data.language")
		local terms = {}

		for term in language.getText("quest.highlight_terms", lang):gmatch("[^|]+") do
			terms[#terms + 1] = term
		end

		highlightTermsCache[lang] = terms
	end

	return highlightTermsCache[lang]
end

function M.statusText(q, lang, ui, bf)
	local language = require("src.data.language")

	if q.completed then
		return language.getText("quest_status_complete", lang), "complete"
	end

	if q.failed then
		return language.getText("quest_status_failed", lang), "failed"
	end

	if q.deadline then
		local left = q.deadline - M.context(ui or M.runtime.ui, bf or M.runtime.bf).wave + 1

		if left >= 1 then
			return language.getPlural("quest.waves_left", left, lang), "deadline"
		end
	end

	return language.getText("quest_status_incomplete", lang), "incomplete"
end

return M
