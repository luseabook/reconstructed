-- promotion.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/promotion.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 晋升/转职系统。根据单位的符号 (W/A/S/M/H/D/Joker)、阶级与当前
--           子职业, 给出可晋升的职业选项; 另含波次氛围文案、吸收主轴判定、
--           骑士轴向选项构建、特性选项补齐与特性下降箭头计算。

if jit then
	jit.off(true, true)
end

local skill = require("src.data.skill")
local faction = require("src.data.faction")

local M = {}

M.waveMessages = {
	"균형이 흔들린다",
	"흐름이 변하고 있다",
	"새로운 회로가 열렸다",
	"기운이 응축된다",
	"형태가 바뀌기 시작한다",
	"기운이 응축된다",
	"조용한 진동이 퍼진다",
	"빛의 결이 달라졌다",
	"다른 층위가 감지된다",
	"정지된 파동이 깨어난다",
	"계산되지 않은 변화가 다가온다",
	"고요 속에 진동이 남는다",
	"공기가 흔들린다",
	"새로운 패턴이 떠오른다"
}

function M.getWaveMessage(index, lang)
	if not M.waveMessages or not M.waveMessages[index] then
		return nil
	end

	return require("src.data.language").getText("core_wave_message." .. index, lang or _G.currentGameLang or "ko")
end

function M.getRandomWaveMessage(unused, lang)
	local messages = M.waveMessages or {}

	if #messages == 0 then
		return nil
	end

	local index = love.math.random(1, #messages)

	return M.getWaveMessage(index, lang), index
end

-- 符号对应的吸收主轴: W=生命, S=攻击, A=攻速
local function axisForSymbol(sym)
	if sym == "W" then
		return "hp"
	elseif sym == "S" then
		return "atk"
	elseif sym == "A" then
		return "aspd"
	end

	return nil
end

-- 按吸收计数判定主轴: 某轴计数 >= 2 或不小于其它两轴即入选;
-- 多轴入选时优先上次吸收类型/单位符号对应的轴, 否则随机
function M.resolveDominantAxis(unit)
	if not unit then
		return "hp"
	end

	local hpCount = unit.HP_count or 0
	local atkCount = unit.ATK_count or 0
	local aspdCount = unit.ASPD_count or 0
	local candidates = {}

	if hpCount >= 2 or (atkCount <= hpCount and aspdCount <= hpCount) then
		table.insert(candidates, "hp")
	end

	if atkCount >= 2 or (hpCount <= atkCount and aspdCount <= atkCount) then
		table.insert(candidates, "atk")
	end

	if aspdCount >= 2 or (hpCount <= aspdCount and atkCount <= aspdCount) then
		table.insert(candidates, "aspd")
	end

	local seen = {}
	local unique = {}

	for _, axis in ipairs(candidates) do
		if not seen[axis] then
			seen[axis] = true

			table.insert(unique, axis)
		end
	end

	candidates = unique

	if #candidates == 1 then
		return candidates[1]
	end

	local lastAxis = axisForSymbol(unit.lastAbsorbType)

	if lastAxis then
		for _, axis in ipairs(candidates) do
			if axis == lastAxis then
				return axis
			end
		end
	end

	local symAxis = axisForSymbol(unit.sym)

	if symAxis then
		for _, axis in ipairs(candidates) do
			if axis == symAxis then
				return axis
			end
		end
	end

	return candidates[love.math.random(1, #candidates)]
end

-- 骑士晋升选项: 该轴默认骑士 + 该轴双人组随机一人 + 其余骑士随机一人
function M.buildKnightOptionsForAxis(axis)
	local defaults = {
		hp = {
			name = "기사",
			id = "MiniSwordMan03"
		},
		atk = {
			name = "공허기사",
			id = "공허기사"
		},
		aspd = {
			name = "엘프기사",
			id = "엘프기사"
		}
	}
	local pairsByAxis = {
		hp = {
			{
				name = "암기사",
				id = "암기사"
			},
			{
				name = "성기사",
				id = "성기사"
			}
		},
		atk = {
			{
				name = "화염기사",
				id = "화염기사"
			},
			{
				name = "사신기사",
				id = "사신기사"
			}
		},
		aspd = {
			{
				name = "해골 투사",
				id = "해골 투사"
			},
			{
				name = "야수기사",
				id = "야수기사"
			}
		}
	}
	local allKnights = {
		{
			name = "기사",
			id = "MiniSwordMan03"
		},
		{
			name = "암기사",
			id = "암기사"
		},
		{
			name = "성기사",
			id = "성기사"
		},
		{
			name = "공허기사",
			id = "공허기사"
		},
		{
			name = "화염기사",
			id = "화염기사"
		},
		{
			name = "사신기사",
			id = "사신기사"
		},
		{
			name = "엘프기사",
			id = "엘프기사"
		},
		{
			name = "해골 투사",
			id = "해골 투사"
		},
		{
			name = "야수기사",
			id = "야수기사"
		}
	}
	local first = defaults[axis] or defaults.hp
	local pairList = pairsByAxis[axis] or pairsByAxis.hp
	local second = pairList[love.math.random(1, #pairList)]
	local rest = {}

	local function isOther(option)
		return option.id ~= first.id and option.id ~= second.id
	end

	for _, option in ipairs(allKnights) do
		if isOther(option) then
			table.insert(rest, option)
		end
	end

	return {
		first,
		second,
		rest[love.math.random(1, #rest)]
	}
end

-- 核心晋升逻辑: 按单位符号/阶级/子职业查表给出选项 (数据表为原版常量)
function M.getPromotionOptions(unit, rank)
	if not unit then
		return nil
	end

	-- 选项缺技能图标时, 按其 id 查技能表补上第一个技能的图标
	local function withSkillIcon(option)
		if not option then
			return option
		end

		if option.skillIcon and option.skillIcon ~= "" then
			return option
		end

		local skills = skill.getSkillsForUnit({
			subclass = option.id,
			subclassKey = option.asset or option.id,
			subclassName = option.name,
			id = option.id,
			name = option.name
		})

		if skills and skills[1] and skills[1].icon then
			option.skillIcon = skills[1].icon
		end

		return option
	end

	-- 返回前统一处理: 补技能图标 + 标注阵营
	local function finalize(options)
		for _, option in ipairs(options) do
			withSkillIcon(option)

			option.faction = faction.getForChoice(option, unit)
		end

		return options
	end

	if (unit.sym == "Joker" or unit.sym == "J") and rank == 3 then
		local isTrickster = unit.subclass == "Trickster" or unit.subclassName == "트릭스터" or unit.subclassKey == "Trickster"
		local isFerretTamer = unit.subclass == "FerretTamer" or unit.subclassName == "페럿 조련사" or unit.subclassKey == "FerretTamer"

		if isTrickster then
			return finalize({
				{
					name = "환술사",
					classType = "지원형",
					asset = "Illusionist",
					id = "Illusionist",
					statArrows = {
						aspd = 0,
						atk = 3,
						distance = 1,
						hp = 3
					}
				}
			})
		elseif isFerretTamer then
			return finalize({
				{
					name = "서커스 단장",
					classType = "소환형",
					asset = "Ringmaster",
					id = "Ringmaster",
					statArrows = {
						aspd = 0,
						atk = 2,
						distance = 0,
						hp = 3
					}
				}
			})
		end

		return nil
	end

	if (unit.sym == "Joker" or unit.sym == "J") and rank == 2 then
		return finalize({
			{
				name = "트릭스터",
				classType = "지원형",
				asset = "Trickster",
				id = "Trickster",
				statArrows = {
					aspd = -1,
					atk = 2,
					distance = 1,
					hp = 2
				}
			},
			{
				name = "페럿 조련사",
				classType = "소환형",
				asset = "FerretTamer",
				id = "FerretTamer",
				statArrows = {
					aspd = 0,
					atk = 1,
					distance = 0,
					hp = 3
				}
			}
		})
	end

	if unit.sym == "W" then
		if rank == 5 then
			local isDruid = unit.subclass == "드루이드" or unit.subclassName == "드루이드" or unit.subclassKey == "드루이드"
			local isDarkSwordsman = unit.subclass == "암검사" or unit.subclassName == "암검사" or unit.subclassKey == "암검사"
			local isMagicSwordsman = unit.subclass == "마검사" or unit.subclassName == "마검사" or unit.subclassKey == "마검사"

			if isDruid or isDarkSwordsman or isMagicSwordsman then
				return finalize({
					{
						asset = "마그누스",
						id = "마그누스",
						name = "마그누스"
					}
				})
			end
		end

		if rank == 4 then
			local isPaladin = unit.subclass == "성기사" or unit.subclassName == "성기사" or unit.subclassKey == "성기사"
			local isElfKnight = unit.subclass == "엘프기사" or unit.subclassName == "엘프기사" or unit.subclassKey == "엘프기사"
			local isSkeleton = unit.subclass == "해골 투사" or unit.subclassName == "해골 투사" or unit.subclassKey == "해골 투사" or unit.subclass == "해골기사" or unit.subclassName == "해골기사" or unit.subclassKey == "해골기사"

			if unit.subclass == "MiniSwordMan03" or unit.subclassName == "기사" or unit.subclassKey == "MiniSwordMan03" then
				return finalize({
					{
						asset = "플레어",
						id = "플레어",
						name = "플레어"
					}
				})
			elseif isPaladin then
				return finalize({
					{
						id = "팔라딘",
						name = "팔라딘",
						skillDesc = "3초마다 모든 아군에게 2초간 받는 피해 20% 감소 보호막 부여",
						asset = "팔라딘",
						skillName = "천상의 보호"
					},
					{
						id = "레버넌트",
						name = "레버넌트",
						skillDesc = "공격 시 20% 확률로 준 피해의 50%만큼 광역 피해",
						asset = "레버넌트",
						skillName = "심연의 복수"
					}
				})
			elseif isElfKnight then
				return finalize({
					{
						id = "드루이드",
						name = "드루이드",
						skillDesc = "공격 시 25% 확률로 대상을 관통하는 검기 발사",
						asset = "드루이드",
						skillName = "바람의 상처"
					}
				})
			elseif isSkeleton then
				return finalize({
					{
						name = "마검사",
						classType = "균형형",
						skillDesc = "3초마다 주변 적들에게 ATK 60% 피해를 입히고 1초간 둔화시킵니다",
						asset = "마검사",
						id = "마검사",
						skillName = "공포의 시선",
						statArrows = {
							aspd = 1,
							atk = 3,
							distance = 0,
							hp = 3
						}
					},
					{
						name = "암검사",
						classType = "치명형",
						skillDesc = "공격 시 15% 확률로 대상을 1.5초간 침묵 상태로 만듭니다",
						asset = "암검사",
						id = "암검사",
						skillName = "어둠의 침묵",
						statArrows = {
							aspd = -2,
							atk = 5,
							distance = 0,
							hp = 2
						}
					}
				})
			end
		end

		if rank == 2 then
			local isSlayer = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "슬레이어" or value == "Slayer" or value == "슬레이어 (Slayer)" then
					isSlayer = true

					break
				end
			end

			if isSlayer or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "공속형",
						name = "듀라한",
						asset = "듀라한",
						id = "듀라한",
						statArrows = {
							aspd = 4,
							atk = 2,
							distance = 0,
							hp = 2
						}
					},
					{
						keepStatArrows = true,
						classType = "방어형",
						name = "백기사",
						asset = "백기사",
						id = "백기사",
						statArrows = {
							aspd = -1,
							atk = 3,
							distance = 0,
							hp = 4
						}
					}
				})
			end

			local isMaceSoldier = unit.subclass == "철퇴병" or unit.subclassName == "철퇴병" or unit.subclassKey == "철퇴병"
			local isFighter = unit.subclass == "투사" or unit.subclassName == "투사" or unit.subclassKey == "투사"
			local isSkeleton = unit.subclass == "해골 투사" or unit.subclassName == "해골 투사" or unit.subclassKey == "해골 투사" or unit.subclass == "해골기사" or unit.subclassName == "해골기사" or unit.subclassKey == "해골기사"

			return finalize({
				{
					skillName = "전직 특성",
					id = isMaceSoldier and "엘프병사" or isFighter and "성기사" or isSkeleton and "마검사" or "MiniSwordMan02",
					name = isMaceSoldier and "엘프병사" or isFighter and "성기사" or isSkeleton and "마검사" or "병사",
					asset = isMaceSoldier and "엘프병사" or isFighter and "성기사" or isSkeleton and "마검사" or "MiniSwordMan02",
					classType = isSkeleton and "균형형" or nil,
					statArrows = isSkeleton and {
						aspd = 1,
						atk = 3,
						distance = 0,
						hp = 3
					} or nil,
					skillDesc = isMaceSoldier and "민첩 특화 전직" or isFighter and "성역 수호 특화 전직" or isSkeleton and "공포 시선 특화 전직" or "기본 전사 상위 전직"
				},
				{
					id = isMaceSoldier and "사수 병사" or isFighter and "염투사" or isSkeleton and "암검사" or "해적",
					name = isMaceSoldier and "사수 병사" or isFighter and "염투사" or isSkeleton and "암검사" or "해적",
					asset = isMaceSoldier and "사수 병사" or isFighter and "염투사" or isSkeleton and "암검사" or "해적",
					classType = isSkeleton and "치명형" or nil,
					statArrows = isSkeleton and {
						aspd = -2,
						atk = 5,
						distance = 0,
						hp = 2
					} or nil,
					skillName = isMaceSoldier and "전직 특성" or isFighter and "전직 특성" or isSkeleton and "전직 특성" or "칼날 파동",
					skillDesc = isMaceSoldier and "자연 특화 전직" or isFighter and "화염 수호 특화 전직" or isSkeleton and "침묵 오라 특화 전직" or "4초마다 공격력 100%를 최대 2명에게 파동 타격"
				}
			})
		end

		if rank == 3 then
			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "듀라한" or value == "Dullahan" or value == "듀라한 (Dullahan)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공속형",
							name = "팬텀",
							asset = "팬텀",
							id = "팬텀",
							statArrows = {
								aspd = 5,
								atk = 3,
								distance = 0,
								hp = 4
							}
						}
					})
				elseif value == "백기사" or value == "White Knight" or value == "백기사 (White Knight)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "방어형",
							name = "성배기사",
							asset = "성배기사",
							id = "성배기사",
							statArrows = {
								aspd = -2,
								atk = 3,
								distance = 0,
								hp = 5
							}
						}
					})
				end
			end
		end

		if unit.subclass == "MiniSwordMan02" or unit.subclassName == "병사" or unit.subclassKey == "MiniSwordMan02" then
			return finalize({
				{
					id = "MiniSwordMan03",
					name = "기사",
					skillDesc = "4초마다 1.5초간 모든 피해를 막고 공격한 적에게 피해 반사",
					asset = "MiniSwordMan03",
					skillName = "반격 태세"
				}
			})
		end

		if unit.subclass == "해적" or unit.subclassName == "해적" or unit.subclassKey == "해적" then
			return finalize({
				{
					id = "해적왕",
					name = "해적왕",
					skillDesc = "전방으로 ATK 130% 폭풍의 칼날을 날려 최대 3명 피해",
					asset = "해적왕",
					skillName = "폭풍의 칼날"
				}
			})
		end

		if unit.subclass == "엘프병사" or unit.subclassName == "엘프병사" or unit.subclassKey == "엘프병사" then
			return finalize({
				{
					id = "엘프기사",
					name = "엘프기사",
					skillDesc = "1.5초마다 ATK 110% 연속 베기",
					asset = "엘프기사",
					skillName = "질풍 연격"
				}
			})
		end

		if unit.subclass == "사수 병사" or unit.subclassName == "사수 병사" or unit.subclassKey == "사수 병사" then
			return finalize({
				{
					id = "바그",
					name = "바그",
					skillDesc = "자연의 힘으로 각성한 상위 전직",
					asset = "바그",
					skillName = "자연의 맹세"
				}
			})
		end

		if unit.subclass == "성기사" or unit.subclassName == "성기사" or unit.subclassKey == "성기사" then
			return finalize({
				{
					id = "템플러",
					name = "템플러",
					skillDesc = "신격에 각성한 단일 상위 전직",
					asset = "템플러",
					skillName = "신성 강림"
				}
			})
		end

		if unit.subclass == "염투사" or unit.subclassName == "염투사" or unit.subclassKey == "염투사" then
			return finalize({
				{
					id = "플레어",
					name = "플레어",
					skillDesc = "화염의 힘으로 각성한 단일 상위 전직",
					asset = "플레어",
					skillName = "화염 각성"
				}
			})
		end

		if unit.subclass == "마검사" or unit.subclassName == "마검사" or unit.subclassKey == "마검사" then
			return finalize({
				{
					name = "게이즈",
					classType = "증폭형",
					skillDesc = "심연의 눈을 뜬 단일 상위 전직",
					asset = "게이즈",
					id = "게이즈",
					skillName = "심연의 응시",
					statArrows = {
						aspd = 1,
						atk = 4,
						distance = 0,
						hp = 3
					}
				}
			})
		end

		if unit.subclass == "암검사" or unit.subclassName == "암검사" or unit.subclassKey == "암검사" then
			return finalize({
				{
					name = "마그누스",
					classType = "범위형",
					skillDesc = "어둠의 힘을 완성한 단일 상위 전직",
					asset = "마그누스",
					id = "마그누스",
					skillName = "심연의 군주",
					statArrows = {
						aspd = -4,
						atk = 4,
						distance = 1,
						hp = 5
					}
				}
			})
		end

		local knightPair = {
			{
				id = "암기사",
				name = "암기사",
				skillDesc = "다음 공격 피해의 25% 회복 (재사용 2초)",
				asset = "암기사",
				skillName = "암영 흡혈"
			},
			{
				id = "성기사",
				name = "성기사",
				skillDesc = "1초마다 최저 체력 아군 HP 2% 회복",
				asset = "성기사",
				skillName = "성스러운 회복"
			}
		}
		local pairPick = love.math.random(1, #knightPair)

		return finalize({
			{
				id = "MiniSwordMan03",
				name = "기사",
				skillDesc = "4초마다 1.5초간 모든 피해를 막고 공격한 적에게 피해 반사",
				asset = "MiniSwordMan03",
				skillName = "반격 태세"
			},
			knightPair[pairPick],
			knightPair[pairPick == 1 and 2 or 1]
		})
	elseif unit.sym == "A" then
		if rank == 2 then
			if require("src.game.projectiles").gunslinger_bullet.isSharpshooter(unit) or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "지원형",
						name = "큐피드",
						asset = "큐피드",
						id = "큐피드",
						statArrows = {
							aspd = 2,
							atk = 2,
							distance = 0,
							hp = 2
						}
					},
					{
						keepStatArrows = true,
						classType = "공격형",
						name = "은빛사수",
						asset = "은빛사수",
						id = "은빛사수",
						statArrows = {
							aspd = -3,
							atk = 3,
							distance = 3,
							hp = 1
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "해골궁수" or value == "Skeleton Archer" or value == "해골궁수 (Skeleton Archer)" then
					return finalize({
						{
							name = "암흑사수",
							classType = "공속형",
							asset = "암흑사수",
							id = "암흑사수",
							statArrows = {
								aspd = 3,
								atk = 2,
								distance = 0,
								hp = 2
							}
						},
						{
							name = "환영사수",
							classType = "공격형",
							asset = "환영사수",
							id = "환영사수",
							statArrows = {
								aspd = -3,
								atk = 4,
								distance = 1,
								hp = 1
							}
						}
					})
				end
			end

			if unit.subclass == "총포수" or unit.subclassName == "총포수" or unit.subclassKey == "총포수" then
				return finalize({
					{
						asset = "화포수",
						id = "화포수",
						name = "화포수"
					},
					{
						asset = "척탄병",
						id = "척탄병",
						name = "척탄병"
					}
				})
			end

			if unit.subclass == "정찰병" or unit.subclassName == "정찰병" or unit.subclassKey == "정찰병" then
				return finalize({
					{
						id = "엘프 궁수",
						name = "엘프 궁수",
						skillDesc = "자연의 기운을 깃든 정찰병 상위 전직",
						asset = "엘프 궁수",
						skillName = "전직 특성"
					},
					{
						id = "레인저",
						name = "레인저",
						skillDesc = "빠른 연사력을 지닌 정찰병 상위 전직",
						asset = "레인저",
						skillName = "전직 특성"
					}
				})
			end

			return finalize({
				{
					id = "MiniArcherMan02",
					name = "석궁수",
					skillDesc = "2개의 화살로 최대 2명에게 각 80% 피해",
					asset = "MiniArcherMan02",
					skillName = "멀티샷"
				},
				{
					id = "순찰자",
					name = "순찰자",
					skillDesc = "적의 약점을 노려 ATK 180% 피해",
					asset = "순찰자",
					skillName = "정밀 사격"
				}
			})
		end

		if rank == 3 then
			if require("src.game.projectiles").gunslinger_bullet.isSilverSniper(unit) then
				return finalize({
					{
						keepStatArrows = true,
						classType = "공격형",
						name = "이클립스",
						asset = "이클립스",
						id = "이클립스",
						statArrows = {
							aspd = 0,
							atk = 3,
							distance = 4,
							hp = 2
						}
					}
				})
			end

			if require("src.game.projectiles").gunslinger_bullet.isCupid(unit) then
				return finalize({
					{
						keepStatArrows = true,
						classType = "지원형",
						name = "세라프",
						asset = "세라프",
						id = "세라프",
						statArrows = {
							aspd = 1,
							atk = 3,
							distance = 0,
							hp = 3
						}
					}
				})
			end

			local isCrossbowman = unit.subclass == "MiniArcherMan02" or unit.subclassName == "석궁수" or unit.subclassKey == "MiniArcherMan02"

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "암흑사수" or value == "Dark Archer" or value == "암흑사수 (Dark Archer)" then
					return finalize({
						{
							name = "레이븐",
							classType = "공속형",
							asset = "레이븐",
							id = "레이븐",
							statArrows = {
								aspd = 3,
								atk = 3,
								distance = 0,
								hp = 3
							}
						}
					})
				elseif value == "환영사수" or value == "Illusion Archer" or value == "환영사수 (Illusion Archer)" then
					return finalize({
						{
							name = "미라지",
							classType = "공격형",
							asset = "미라지",
							id = "미라지",
							statArrows = {
								aspd = 0,
								atk = 4,
								distance = 0,
								hp = 3
							}
						}
					})
				end
			end

			if unit.subclass == "화포수" or unit.subclassName == "화포수" or unit.subclassKey == "화포수" then
				return finalize({
					{
						asset = "캐노니어",
						id = "캐노니어",
						name = "캐노니어"
					}
				})
			end

			if unit.subclass == "척탄병" or unit.subclassName == "척탄병" or unit.subclassKey == "척탄병" then
				return finalize({
					{
						asset = "폭파대장",
						id = "폭파대장",
						name = "폭파대장"
					}
				})
			end

			local isPatroller = unit.subclass == "순찰자" or unit.subclassName == "순찰자" or unit.subclassKey == "순찰자"
			local isElfArcher = unit.subclass == "엘프궁수" or unit.subclassName == "엘프궁수" or unit.subclassKey == "엘프궁수" or unit.subclass == "엘프 궁수" or unit.subclassName == "엘프 궁수" or unit.subclassKey == "엘프 궁수"
			local isRanger = unit.subclass == "레인저" or unit.subclassName == "레인저" or unit.subclassKey == "레인저"

			if isCrossbowman then
				return finalize({
					{
						id = "MiniArcherMan03",
						name = "장궁병",
						skillDesc = "3개의 화살로 최대 3명에게 각 100% 피해",
						asset = "MiniArcherMan03",
						skillName = "트리플샷"
					}
				})
			end

			if isPatroller then
				return finalize({
					{
						id = "명사수",
						name = "명사수",
						skillDesc = "적의 약점을 노려 공격력의 180% 피해",
						asset = "명사수",
						skillName = "정밀 사격"
					}
				})
			end

			if isElfArcher then
				return finalize({
					{
						asset = "하이 엘프",
						id = "하이 엘프",
						name = "하이 엘프"
					}
				})
			end

			if isRanger then
				return finalize({
					{
						asset = "데드아이",
						id = "데드아이",
						name = "데드아이"
					}
				})
			end
		end

		if rank == 4 then
			local isPatroller = unit.subclass == "순찰자" or unit.subclassName == "순찰자" or unit.subclassKey == "순찰자"
			local isElfShooter = unit.subclass == "엘프 사수" or unit.subclassName == "엘프 사수" or unit.subclassKey == "엘프 사수"
			local isSkeletonShooter = unit.subclass == "해골 사수" or unit.subclassName == "해골 사수" or unit.subclassKey == "해골 사수"

			if unit.subclass == "MiniArcherMan03" or unit.subclassName == "장궁병" or unit.subclassKey == "MiniArcherMan03" or isPatroller then
				return finalize({
					{
						asset = "로빈 후드",
						id = "로빈 후드",
						name = "로빈 후드"
					}
				})
			elseif isElfShooter or isSkeletonShooter then
				return finalize({
					{
						asset = "바이올",
						id = "바이올",
						name = "바이올"
					}
				})
			end
		end

		if rank == 5 then
			local isViol = unit.subclass == "바이올" or unit.subclassName == "바이올" or unit.subclassKey == "바이올"

			if unit.subclass == "로빈 후드" or unit.subclassName == "로빈 후드" or unit.subclassKey == "로빈 후드" then
				return finalize({
					{
						asset = "그린 섀도우",
						id = "그린 섀도우",
						name = "그린 섀도우"
					}
				})
			end

			if isViol then
				return finalize({
					{
						asset = "바이올렛 둠",
						id = "바이올렛 둠",
						name = "바이올렛 둠"
					}
				})
			end
		end

		local function archerFallback(axis)
			return {
				{
					asset = "MiniArcherMan03",
					id = "MiniArcherMan03",
					name = "장궁병"
				},
				{
					id = "명사수",
					name = "명사수",
					skillDesc = "약해진 적을 노려 강한 한 발을 발사",
					asset = "명사수",
					skillName = "헤드샷"
				}
			}
		end

		return finalize(archerFallback(M.resolveDominantAxis(unit)))
	elseif unit.sym == "D" then
		if rank == 2 then
			local isAngel = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "천사" or value == "Angel" or value == "천사 (Angel)" then
					isAngel = true
				end
			end

			if isAngel or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "균형형",
						name = "대천사",
						asset = "대천사",
						id = "대천사",
						statArrows = {
							aspd = -1,
							atk = 3,
							distance = 0,
							hp = 3
						}
					},
					{
						keepStatArrows = true,
						classType = "범위형",
						name = "타락천사",
						asset = "타락천사",
						id = "타락천사",
						statArrows = {
							aspd = -3,
							atk = 1,
							distance = 0,
							hp = 1
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "셰이드" or value == "Shade" or value == "셰이드 (Shade)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "방어형",
							name = "스펙터",
							asset = "LegendarySpecter",
							id = "LegendarySpecter",
							statArrows = {
								aspd = -3,
								atk = 3,
								distance = 0,
								hp = 4
							}
						},
						{
							keepStatArrows = true,
							classType = "치명형",
							name = "리퍼",
							asset = "리퍼",
							id = "리퍼",
							statArrows = {
								aspd = -2,
								atk = 4,
								distance = 0,
								hp = 2
							}
						}
					})
				end

				if value == "수호자" or value == "Guardian" or value == "수호자 (Guardian)" then
					return finalize({
						{
							name = "팔라딘",
							classType = "균형형",
							asset = "RarePaladin",
							id = "RarePaladin",
							statArrows = {
								aspd = -2,
								atk = 2,
								distance = 0,
								hp = 3
							}
						},
						{
							name = "서리칼날",
							classType = "공격형",
							asset = "서리칼날",
							id = "서리칼날",
							statArrows = {
								aspd = 1,
								atk = 1,
								distance = 0,
								hp = 1
							}
						}
					})
				end
			end

			local grade = unit.grade

			if type(grade) == "string" then
				grade = grade:lower()
			end

			if (unit.subclass == "드루이드" or unit.subclassName == "드루이드" or unit.subclassKey == "드루이드") and grade == "advanced" then
				return finalize({
					{
						id = "엔트",
						name = "엔트",
						skillDesc = "고대 수목의 힘으로 결투사의 형태를 완성합니다.",
						asset = "엔트",
						skillName = "숲의 각성"
					},
					{
						id = "빅터",
						name = "빅터",
						skillDesc = "칼 끝에서 피가 타오르는 결투사로 각성합니다.",
						asset = "빅터",
						skillName = "피의 각성"
					}
				})
			end

			return finalize({
				{
					id = "황제",
					name = "황제",
					skillDesc = "기본 결투사 상위 전직",
					asset = "황제",
					skillName = "전직 특성"
				},
				{
					id = "베테랑",
					name = "베테랑",
					skillDesc = "기본 결투사 분기 전직",
					asset = "베테랑",
					skillName = "전직 특성"
				}
			})
		end

		if rank == 3 then
			local isArchangel = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "대천사" or value == "Archangel" or value == "대천사 (Archangel)" then
					isArchangel = true
				end
			end

			if isArchangel or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "균형형",
						name = "도미니온",
						asset = "도미니온",
						id = "도미니온",
						statArrows = {
							aspd = 0,
							atk = 3,
							distance = 1,
							hp = 4
						}
					}
				})
			end

			local isFallenAngel = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "타락천사" or value == "Fallen Angel" or value == "타락천사 (Fallen Angel)" then
					isFallenAngel = true
				end
			end

			if isFallenAngel then
				return finalize({
					{
						keepStatArrows = true,
						classType = "범위형",
						name = "파멸의 천사",
						asset = "파멸의 천사",
						id = "파멸의 천사",
						statArrows = {
							aspd = -1,
							atk = 3,
							distance = 1,
							hp = 4
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "LegendarySpecter" or value == "스펙터" or value == "Specter" or value == "스펙터 (Specter)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "방어형",
							name = "타이탄",
							asset = "CrownRevenant",
							id = "CrownRevenant",
							statArrows = {
								aspd = -1,
								atk = 3,
								distance = 0,
								hp = 4
							}
						}
					})
				end

				if value == "리퍼" or value == "Reaper" or value == "리퍼 (Reaper)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "치명형",
							name = "소울리퍼",
							asset = "소울리퍼",
							id = "소울리퍼",
							statArrows = {
								aspd = 0,
								atk = 3,
								distance = 0,
								hp = 3
							}
						}
					})
				end
			end
		end

		if rank == 3 and (tostring(unit.grade):lower() == "rare" or tostring(unit.grade):lower() == "r") then
			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "서리칼날" or value == "Frostblade" or value == "서리칼날 (Frostblade)" then
					return finalize({
						{
							name = "빙결여제",
							classType = "공격형",
							asset = "빙결여제",
							id = "빙결여제",
							statArrows = {
								aspd = 0,
								atk = 2,
								distance = 0,
								hp = 2
							}
						}
					})
				end

				if value == "RarePaladin" or value == "Paladin" or value == "팔라딘" or value == "팔라딘 (Paladin)" then
					return finalize({
						{
							name = "심판관",
							classType = "균형형",
							asset = "심판관",
							id = "심판관",
							statArrows = {
								aspd = 0,
								atk = 3,
								distance = 0,
								hp = 3
							}
						}
					})
				end
			end
		end

		if rank == 3 then
			if unit.subclass == "황제" or unit.subclassName == "황제" or unit.subclassKey == "황제" then
				return finalize({
					{
						asset = "검황",
						id = "검황",
						name = "검황"
					}
				})
			end

			if unit.subclass == "베테랑" or unit.subclassName == "베테랑" or unit.subclassKey == "베테랑" then
				return finalize({
					{
						asset = "장군",
						id = "장군",
						name = "장군"
					}
				})
			end

			if unit.subclass == "엔트" or unit.subclassName == "엔트" or unit.subclassKey == "엔트" then
				return finalize({
					{
						id = "엔트로드",
						name = "엔트로드",
						skillDesc = "고대 수목의 정수를 이어받은 최종 분기입니다.",
						asset = "엔트로드",
						skillName = "숲주의 계승"
					}
				})
			end

			if unit.subclass == "빅터" or unit.subclassName == "빅터" or unit.subclassKey == "빅터" then
				return finalize({
					{
						id = "프랑켄슈타인",
						name = "프랑켄슈타인",
						skillDesc = "금단의 힘으로 완성된 괴물 보디입니다.",
						asset = "프랑켄슈타인",
						skillName = "인조 각성"
					}
				})
			end

			if unit.subclass == "드루이드" or unit.subclassName == "드루이드" or unit.subclassKey == "드루이드" then
				return finalize({
					{
						id = "바그",
						name = "바그",
						skillDesc = "자연의 힘으로 각성한 상위 전직",
						asset = "바그",
						skillName = "자연의 맹세"
					}
				})
			end

			if unit.subclass == "해적왕" or unit.subclassName == "해적왕" or unit.subclassKey == "해적왕" then
				return finalize({
					{
						asset = "검황",
						id = "검황",
						name = "검황"
					},
					{
						asset = "망령",
						id = "망령",
						name = "망령"
					}
				})
			end
		end

		if rank == 5 then
			local isGloom = unit.subclass == "글룸" or unit.subclassName == "글룸" or unit.subclassKey == "글룸"

			if unit.subclass == "글로리" or unit.subclassName == "글로리" or unit.subclassKey == "글로리" then
				return finalize({
					{
						asset = "루시엘",
						id = "루시엘",
						name = "루시엘"
					}
				})
			end

			if isGloom then
				return finalize({
					{
						asset = "카오스",
						id = "카오스",
						name = "카오스"
					}
				})
			end
		end

		if rank == 4 then
			local isSwordSaint = unit.subclass == "검성제" or unit.subclassName == "검성제" or unit.subclassKey == "검성제"
			local isSwordEmperor = unit.subclass == "검황" or unit.subclassName == "검황" or unit.subclassKey == "검황"
			local isWraith = unit.subclass == "망령" or unit.subclassName == "망령" or unit.subclassKey == "망령"

			if unit.subclass == "성황" or unit.subclassName == "성황" or unit.subclassKey == "성황" or isSwordSaint then
				return finalize({
					{
						asset = "글로리",
						id = "글로리",
						name = "글로리"
					}
				})
			end

			if isSwordEmperor or isWraith then
				return finalize({
					{
						asset = "글룸",
						id = "글룸",
						name = "글룸"
					}
				})
			end
		end

		local axis = M.resolveDominantAxis(unit)
		local swordEmperorEntry = {
			asset = "검황",
			id = "검황",
			name = "검황"
		}
		local darkGeneralEntry = {
			id = "암흑장군",
			name = "암흑장군",
			skillDesc = "4초마다, 구체로 적 최대 3명에게 ATK 120% 피해를 주고 1초간 스턴.",
			asset = "암흑장군",
			skillName = "어둠의 구체"
		}
		local woodWardenEntry = {
			id = "우드워든",
			name = "우드워든",
			skillDesc = "4초마다, 지면에서 뿌리가 튀어나와 적 최대 3명에게 ATK 140% 피해.",
			asset = "우드워든",
			skillName = "뿌리 일격"
		}
		local darkOptions = {
			swordEmperorEntry,
			darkGeneralEntry,
			woodWardenEntry
		}
		local unusedPick = darkOptions[love.math.random(1, #darkOptions)]

		return finalize({
			swordEmperorEntry,
			darkGeneralEntry,
			woodWardenEntry
		})
	elseif unit.sym == "S" then
		if rank == 5 and (unit.subclass == "크러셔" or unit.subclassName == "크러셔" or unit.subclassKey == "크러셔") then
			return finalize({
				{
					asset = "젠",
					id = "젠",
					name = "젠"
				}
			})
		end

		if rank == 2 then
			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "랜서" or value == "Lancer" or value == "랜서 (Lancer)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "천공병",
							asset = "천공병",
							id = "천공병",
							statArrows = {
								aspd = 0,
								atk = 2,
								distance = 1,
								hp = 3
							}
						},
						{
							keepStatArrows = true,
							classType = "범위형",
							name = "창술사",
							asset = "창술사",
							id = "창술사",
							statArrows = {
								aspd = -2,
								atk = 2,
								distance = 2,
								hp = 2
							}
						}
					})
				end

				if value == "백골 창병" or value == "Bone Spearman" or value == "백골 창병 (Bone Spearman)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "방어형",
							name = "흑위병",
							asset = "흑위병",
							id = "흑위병",
							statArrows = {
								aspd = -1,
								atk = 2,
								distance = 1,
								hp = 4
							}
						},
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "망령병",
							asset = "망령병",
							id = "망령병",
							statArrows = {
								aspd = 2,
								atk = 4,
								distance = -1,
								hp = 2
							}
						}
					})
				end
			end

			if (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "공격형",
						name = "천공병",
						asset = "천공병",
						id = "천공병",
						statArrows = {
							aspd = 0,
							atk = 2,
							distance = 1,
							hp = 3
						}
					},
					{
						keepStatArrows = true,
						classType = "범위형",
						name = "창술사",
						asset = "창술사",
						id = "창술사",
						statArrows = {
							aspd = -2,
							atk = 2,
							distance = 2,
							hp = 2
						}
					}
				})
			end

			if unit.subclass == "창투사" or unit.subclassName == "창투사" or unit.subclassKey == "창투사" then
				return finalize({
					{
						asset = "고대 창병",
						id = "고대 창병",
						name = "고대 창병",
						classType = "균형형"
					},
					{
						asset = "투기 창병",
						id = "투기 창병",
						name = "투기 창병",
						classType = "공격형"
					}
				})
			end

			if unit.subclass == "보병" or unit.subclassName == "보병" or unit.subclassKey == "보병" then
				return finalize({
					{
						id = "엘프 보병",
						name = "엘프 보병",
						skillDesc = "정예 엘프 보병으로 전직",
						asset = "엘프 보병",
						skillName = "전직 특성"
					},
					{
						id = "바이킹",
						name = "바이킹",
						skillDesc = "강인한 전사로 전직",
						asset = "바이킹",
						skillName = "전직 특성"
					}
				})
			end

			return finalize({
				{
					id = "MiniSpearMan02",
					name = "창위병",
					skillDesc = "기본 창병 상위 전직",
					asset = "MiniSpearMan02",
					skillName = "전직 특성"
				},
				{
					id = "약탈자",
					name = "약탈자",
					skillDesc = "약탈 특화 전직",
					asset = "약탈자",
					skillName = "전직 특성"
				}
			})
		end

		if rank == 4 then
			local isHuscarl = unit.subclass == "허스칼" or unit.subclassName == "허스칼" or unit.subclassKey == "허스칼"
			local isElfGuard = unit.subclass == "엘프 근위병" or unit.subclassName == "엘프 근위병" or unit.subclassKey == "엘프 근위병"
			local isSkeletonGuard = unit.subclass == "해골 근위병" or unit.subclassName == "해골 근위병" or unit.subclassKey == "해골 근위병"

			if unit.subclass == "MiniSpearMan03" or unit.subclassName == "근위병" or unit.subclassKey == "MiniSpearMan03" or isHuscarl then
				return finalize({
					{
						asset = "크러셔",
						id = "크러셔",
						name = "크러셔"
					}
				})
			elseif isElfGuard or isSkeletonGuard then
				return finalize({
					{
						asset = "소울 리퍼",
						id = "소울 리퍼",
						name = "소울 리퍼"
					}
				})
			end
		end

		if rank == 3 then
			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "천공병" or value == "Sky Spearman" or value == "천공병 (Sky Spearman)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "발키리",
							asset = "발키리",
							id = "발키리",
							statArrows = {
								aspd = 1,
								atk = 3,
								distance = 1,
								hp = 3
							}
						}
					})
				end

				if value == "창술사" or value == "Spear Adept" or value == "창술사 (Spear Adept)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "범위형",
							name = "랜스마스터",
							asset = "랜스마스터",
							id = "랜스마스터",
							statArrows = {
								aspd = 0,
								atk = 3,
								distance = 1,
								hp = 2
							}
						}
					})
				end

				if value == "흑위병" or value == "Black Guard" or value == "흑위병 (Black Guard)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "방어형",
							name = "처형자",
							asset = "처형자",
							id = "처형자",
							statArrows = {
								aspd = 0,
								atk = 4,
								distance = 2,
								hp = 5
							}
						}
					})
				elseif value == "망령병" or value == "Wraith Spearman" or value == "망령병 (Wraith Spearman)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "레버넌트",
							asset = "SpearRevenant",
							id = "SpearRevenant",
							statArrows = {
								aspd = 3,
								atk = 5,
								distance = -1,
								hp = 3
							}
						}
					})
				end
			end

			if unit.subclass == "투기 창병" or unit.subclassName == "투기 창병" or unit.subclassKey == "투기 창병" then
				return finalize({
					{
						asset = "글래디에이터",
						id = "글래디에이터",
						name = "글래디에이터",
						classType = "공격형"
					}
				})
			end

			if unit.subclass == "고대 창병" or unit.subclassName == "고대 창병" or unit.subclassKey == "고대 창병" then
				return finalize({
					{
						asset = "스파르타",
						id = "스파르타",
						name = "스파르타",
						classType = "균형형"
					}
				})
			end

			local isSpearGuard = unit.subclass == "MiniSpearMan02" or unit.subclassName == "창위병" or unit.subclassKey == "MiniSpearMan02"
			local isRaider = unit.subclass == "약탈자" or unit.subclassName == "약탈자" or unit.subclassKey == "약탈자"
			local isViking = unit.subclass == "바이킹" or unit.subclassName == "바이킹" or unit.subclassKey == "바이킹"
			local isElfSpearman = unit.subclass == "엘프창병" or unit.subclassName == "엘프창병" or unit.subclassKey == "엘프창병"

			if unit.subclass == "엘프 보병" or unit.subclassName == "엘프 보병" or unit.subclassKey == "엘프 보병" then
				return finalize({
					{
						id = "하이 엘프 보병",
						name = "하이 엘프 보병",
						skillDesc = "하이 엘프 보병으로 전직",
						asset = "하이 엘프 보병",
						skillName = "전직 특성"
					}
				})
			end

			if isViking then
				return finalize({
					{
						id = "바바리안",
						name = "바바리안",
						skillDesc = "바바리안으로 전직",
						asset = "바바리안",
						skillName = "전직 특성"
					}
				})
			end

			if isSpearGuard then
				return finalize({
					{
						id = "MiniSpearMan03",
						name = "근위병",
						skillDesc = "2초마다 1초간 받는 피해 -40%. 해당 시간 피격 시 즉시 반격 (ATK 50%)",
						asset = "MiniSpearMan03",
						skillName = "결벽의 방진"
					}
				})
			end

			if isRaider then
				return finalize({
					{
						id = "무법자",
						name = "무법자",
						skillDesc = "무법자 특화 전직",
						asset = "무법자",
						skillName = "전직 특성"
					}
				})
			end

			if isElfSpearman then
				return finalize({
					{
						asset = "엘프 근위병",
						id = "엘프 근위병",
						name = "엘프 근위병"
					},
					{
						asset = "해골 근위병",
						id = "해골 근위병",
						name = "해골 근위병"
					}
				})
			end
		end

		return finalize({
			{
				id = "MiniSpearMan03",
				name = "근위병",
				skillDesc = "2초마다 1초간 받는 피해 -40%. 해당 시간 피격 시 즉시 반격 (ATK 50%)",
				asset = "MiniSpearMan03",
				skillName = "결벽의 방진"
			},
			{
				id = "허스칼",
				name = "허스칼",
				skillDesc = "상위 창병 전직",
				asset = "허스칼",
				skillName = "전직 특성"
			}
		})
	elseif unit.sym == "M" then
		if rank == 2 then
			if require("src.game.projectiles").gunslinger_bullet.isForbiddenMage(unit) then
				return finalize({
					{
						keepStatArrows = true,
						classType = "지원형",
						name = "예지술사",
						asset = "예지술사",
						id = "예지술사",
						statArrows = {
							aspd = 0,
							atk = 2,
							distance = 1,
							hp = 2
						}
					},
					{
						keepStatArrows = true,
						classType = "소환형",
						name = "리치",
						asset = "리치",
						id = "리치",
						statArrows = {
							aspd = -1,
							atk = 1,
							distance = 1,
							hp = 2
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "해골술사" or value == "Bone Mage" or value == "해골술사 (Bone Mage)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "심연술사",
							asset = "심연술사",
							id = "심연술사",
							statArrows = {
								aspd = -3,
								atk = 4,
								distance = 0,
								hp = 2
							}
						},
						{
							keepStatArrows = true,
							classType = "지원형",
							name = "흑마법사",
							asset = "흑마법사",
							id = "흑마법사",
							statArrows = {
								aspd = 0,
								atk = 1,
								distance = 0,
								hp = 3
							}
						}
					})
				elseif value == "비술사" or value == "Arcanist" or value == "비술사 (Arcanist)" then
					return finalize({
						{
							name = "수정술사",
							classType = "지원형",
							asset = "수정술사",
							id = "수정술사",
							statArrows = {
								aspd = 0,
								atk = 2,
								distance = 0,
								hp = 2
							}
						},
						{
							name = "화령술사",
							classType = "소환형",
							asset = "화령술사",
							id = "화령술사",
							statArrows = {
								aspd = -1,
								atk = 1,
								distance = 0,
								hp = 1
							}
						}
					})
				end
			end

			if unit.subclass == "마도사" or unit.subclassName == "마도사" or unit.subclassKey == "마도사" then
				return finalize({
					{
						id = "엘프법사",
						name = "엘프법사",
						skillDesc = "엘프 마법사 상위 전직",
						asset = "엘프법사",
						skillName = "전직 특성"
					},
					{
						id = "야생법사",
						name = "야생법사",
						skillDesc = "4초마다 마력 구체를 발사해 최대 3명의 적에게 ATK 110% 피해",
						asset = "야생법사",
						skillName = "마력 구체"
					}
				})
			end

			return finalize({
				{
					id = "주술사",
					name = "주술사",
					skillDesc = "4초마다 마력 구체를 발사해 최대 3명의 적에게 ATK 110% 피해",
					asset = "주술사",
					skillName = "마력 구체"
				},
				{
					id = "치유술사",
					name = "치유술사",
					skillDesc = "치유의 장을 생성해, 3초 동안 범위 내 체력이 가장 낮은 아군 2명의 체력을 5%씩 회복",
					asset = "치유술사",
					skillName = "치유의 장"
				}
			})
		end

		if rank == 3 then
			if require("src.game.projectiles").gunslinger_bullet.isLich(unit) then
				return finalize({
					{
						keepStatArrows = true,
						classType = "소환형",
						name = "리치로드",
						asset = "리치로드",
						id = "리치로드",
						statArrows = {
							aspd = 0,
							atk = 3,
							distance = 1,
							hp = 2
						}
					}
				})
			end

			if require("src.game.projectiles").gunslinger_bullet.isDiviner(unit) then
				return finalize({
					{
						keepStatArrows = true,
						classType = "지원형",
						name = "예언자",
						asset = "예언자",
						id = "예언자",
						statArrows = {
							aspd = 0,
							atk = 3,
							distance = 1,
							hp = 3
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "심연술사" or value == "Abyss Mage" or value == "심연술사 (Abyss Mage)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "아크메이지",
							asset = "아크메이지",
							id = "아크메이지",
							statArrows = {
								aspd = 1,
								atk = 4,
								distance = 0,
								hp = 3
							}
						}
					})
				elseif value == "흑마법사" or value == "Dark Mage" or value == "흑마법사 (Dark Mage)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "지원형",
							name = "워록",
							asset = "워록",
							id = "워록",
							statArrows = {
								aspd = 0,
								atk = 4,
								distance = 0,
								hp = 3
							}
						}
					})
				elseif value == "수정술사" or value == "Crystal Mage" or value == "수정술사 (Crystal Mage)" then
					return finalize({
						{
							name = "운디네",
							classType = "지원형",
							asset = "운디네",
							id = "운디네",
							statArrows = {
								aspd = 1,
								atk = 3,
								distance = 0,
								hp = 3
							}
						}
					})
				elseif value == "화령술사" or value == "Flamecaller" or value == "화령술사 (Flamecaller)" then
					return finalize({
						{
							name = "샐러맨더",
							classType = "소환형",
							asset = "샐러맨더",
							id = "샐러맨더",
							statArrows = {
								aspd = 0,
								atk = 2,
								distance = 0,
								hp = 2
							}
						}
					})
				end
			end

			if unit.subclass == "주술사" or unit.subclassName == "주술사" or unit.subclassKey == "주술사" then
				return finalize({
					{
						id = "대주술사",
						name = "대주술사",
						skillDesc = "대주술사 전직",
						asset = "대주술사",
						skillName = "전직 특성"
					}
				})
			end

			if unit.subclass == "치유술사" or unit.subclassName == "치유술사" or unit.subclassKey == "치유술사" then
				return finalize({
					{
						id = "대사제",
						name = "대사제",
						skillDesc = "치유 성역을 생성해, 3초 동안 범위 내 체력이 가장 낮은 아군 3명의 체력을 7%씩 회복",
						asset = "대사제",
						skillName = "치유 성역"
					}
				})
			end

			if unit.subclass == "야생법사" or unit.subclassName == "야생법사" or unit.subclassKey == "야생법사" then
				return finalize({
					{
						id = "원시법사",
						name = "원시법사",
						skillDesc = "원시법사 전직",
						asset = "원시법사",
						skillName = "전직 특성"
					}
				})
			end

			if unit.subclass == "엘프법사" or unit.subclassName == "엘프법사" or unit.subclassKey == "엘프법사" then
				return finalize({
					{
						id = "엘프 현자",
						name = "엘프 현자",
						skillDesc = "엘프 현자 전직",
						asset = "엘프 현자",
						skillName = "전직 특성"
					}
				})
			end

			if unit.subclass == "엘프 주술사" or unit.subclassName == "엘프 주술사" or unit.subclassKey == "엘프 주술사" then
				return finalize({
					{
						id = "엘프 현자",
						name = "엘프 현자",
						skillDesc = "엘프 현자 전직",
						asset = "엘프 현자",
						skillName = "전직 특성"
					},
					{
						id = "해골 마도사",
						name = "해골 마도사",
						skillDesc = "해골 마도사 전직",
						asset = "해골 마도사",
						skillName = "전직 특성"
					}
				})
			end
		end

		if rank == 4 then
			local isHealer = unit.subclass == "치유술사" or unit.subclassName == "치유술사" or unit.subclassKey == "치유술사"
			local isElfSage = unit.subclass == "엘프 현자" or unit.subclassName == "엘프 현자" or unit.subclassKey == "엘프 현자"
			local isSkeletonMage = unit.subclass == "해골 마도사" or unit.subclassName == "해골 마도사" or unit.subclassKey == "해골 마도사"
			local isPrimalMage = unit.subclass == "원시법사" or unit.subclassName == "원시법사" or unit.subclassKey == "원시법사"

			if unit.subclass == "대주술사" or unit.subclassName == "대주술사" or unit.subclassKey == "대주술사" or isHealer then
				return finalize({
					{
						id = "루나 현자",
						name = "루나 현자",
						skillDesc = "루나 현자 전직",
						asset = "루나 현자",
						skillName = "전직 특성"
					}
				})
			end
		end

		if rank == 5 and (unit.subclass == "루나 현자" or unit.subclassName == "루나 현자" or unit.subclassKey == "루나 현자") then
			return finalize({
				{
					id = "안틀러",
					name = "안틀러",
					skillDesc = "안틀러 전직",
					asset = "안틀러",
					skillName = "전직 특성"
				}
			})
		end

		if M.resolveDominantAxis(unit) ~= "hp" then
			local first = {
				id = "현자 엘프",
				name = "현자 엘프",
				skillDesc = "4초마다 아군 중 ATK 가장 높은 유닛 1명에게 3초간 ATK +30%",
				asset = "현자 엘프",
				skillName = "정령의 축복"
			}
			local pair = {
				{
					id = "암흑술사",
					name = "암흑술사",
					skillDesc = "3초마다 ATK 170% 강화된 어둠의 탄환 발사",
					asset = "암흑술사",
					skillName = "어둠의 탄환"
				},
				{
					id = "본메이지",
					name = "본메이지",
					skillDesc = "4초마다 적 1명에게 3초간 부패의 저주 (받는 피해 +20%)",
					asset = "본메이지",
					skillName = "부패의 저주"
				}
			}
			local pickIndex = love.math.random(1, #pair)
			local pick = pair[pickIndex]
			local rest = {}

			for index, entry in ipairs(pair) do
				if index ~= pickIndex then
					table.insert(rest, entry)
				end
			end

			return finalize({
				first,
				pick,
				rest[love.math.random(1, #rest)]
			})
		else
			local first = {
				id = "현자 엘프",
				name = "현자 엘프",
				skillDesc = "4초마다 아군 중 ATK 가장 높은 유닛 1명에게 3초간 ATK +30%",
				asset = "현자 엘프",
				skillName = "정령의 축복"
			}
			local pair = {
				{
					id = "암흑술사",
					name = "암흑술사",
					skillDesc = "3초마다 ATK 170% 강화된 어둠의 탄환 발사",
					asset = "암흑술사",
					skillName = "어둠의 탄환"
				},
				{
					id = "본메이지",
					name = "본메이지",
					skillDesc = "4초마다 적 1명에게 3초간 부패의 저주 (받는 피해 +20%)",
					asset = "본메이지",
					skillName = "부패의 저주"
				}
			}
			local pick = pair[love.math.random(1, #pair)]
			local rest = {}

			local function isOther(entry)
				return entry.id ~= first.id and entry.id ~= pick.id
			end

			for _, entry in ipairs({
				{
					id = "현자 엘프",
					name = "현자 엘프",
					skillDesc = "4초마다 아군 중 ATK 가장 높은 유닛 1명에게 3초간 ATK +30%",
					asset = "현자 엘프",
					skillName = "정령의 축복"
				},
				{
					id = "암흑술사",
					name = "암흑술사",
					skillDesc = "3초마다 ATK 170% 강화된 어둠의 탄환 발사",
					asset = "암흑술사",
					skillName = "어둠의 탄환"
				},
				{
					id = "본메이지",
					name = "본메이지",
					skillDesc = "4초마다 적 1명에게 3초간 부패의 저주 (받는 피해 +20%)",
					asset = "본메이지",
					skillName = "부패의 저주"
				}
			}) do
				if isOther(entry) then
					table.insert(rest, entry)
				end
			end

			return finalize({
				first,
				pick,
				rest[love.math.random(1, #rest)]
			})
		end
	elseif unit.sym == "H" then
		if rank == 2 then
			local isBeastCavalry = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "환수기병" or value == "Beast Cavalry" or value == "환수기병 (Beast Cavalry)" then
					isBeastCavalry = true

					break
				end
			end

			if isBeastCavalry or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "방어형",
						name = "실반",
						asset = "실반",
						id = "실반",
						statArrows = {
							aspd = -1,
							atk = 2,
							distance = 0,
							hp = 3
						}
					},
					{
						keepStatArrows = true,
						classType = "공격형",
						name = "페이즈",
						asset = "페이즈",
						id = "페이즈",
						statArrows = {
							aspd = 1,
							atk = 3,
							distance = 0,
							hp = 1
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "사령기병" or value == "Dread Cavalry" or value == "사령기병 (Dread Cavalry)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "치명형",
							name = "나이트메어",
							asset = "나이트메어",
							id = "나이트메어",
							statArrows = {
								aspd = -1,
								atk = 4,
								distance = 0,
								hp = 3
							}
						},
						{
							keepStatArrows = true,
							classType = "지원형",
							name = "월광사제",
							asset = "월광사제",
							id = "월광사제",
							statArrows = {
								aspd = 0,
								atk = 1,
								distance = 5,
								hp = 1
							}
						}
					})
				elseif value == "경기병" or value == "Light Cavalry" or value == "경기병 (Light Cavalry)" then
					return finalize({
						{
							name = "초원 기병",
							classType = "범위형",
							asset = "초원 기병",
							id = "초원 기병",
							statArrows = {
								aspd = -3,
								atk = 3,
								distance = 0,
								hp = 1
							}
						},
						{
							name = "후사르",
							classType = "지원형",
							asset = "후사르",
							id = "후사르",
							statArrows = {
								aspd = 1,
								atk = 1,
								distance = 0,
								hp = 3
							}
						}
					})
				end
			end

			if unit.subclass == "철기병" or unit.subclassName == "철기병" or unit.subclassKey == "철기병" or tostring(unit.grade or "") == "advanced" then
				return finalize({
					{
						id = "엘프 기병",
						name = "엘프 기병",
						skillDesc = "엘프 기병으로 전직",
						asset = "엘프 기병",
						skillName = "전직 특성"
					},
					{
						id = "야만 기병",
						name = "야만 기병",
						skillDesc = "야만 기병으로 전직",
						asset = "야만 기병",
						skillName = "전직 특성"
					}
				})
			end

			return finalize({
				{
					id = "돌격병",
					name = "돌격병",
					skillDesc = "기본 기병 상위 전직",
					asset = "돌격병",
					skillName = "전직 특성"
				},
				{
					id = "도끼 기병",
					name = "도끼 기병",
					skillDesc = "도끼 기병으로 전직",
					asset = "도끼 기병",
					skillName = "전직 특성"
				}
			})
		end

		if rank == 3 then
			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "페이즈" or value == "Phase" or value == "페이즈 (Phase)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "공격형",
							name = "크로노워커",
							asset = "크로노워커",
							id = "크로노워커",
							statArrows = {
								aspd = 0,
								atk = 3,
								distance = 1,
								hp = 2
							}
						}
					})
				end
			end

			local isSylvan = false

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "실반" or value == "Sylvan" or value == "실반 (Sylvan)" then
					isSylvan = true

					break
				end
			end

			if isSylvan or (unit.grade == "prism" or unit.jackpot5th == true) and not unit.subclass and not unit.subclassName and not unit.subclassKey then
				return finalize({
					{
						keepStatArrows = true,
						classType = "방어형",
						name = "숲의 심장",
						asset = "숲의 심장",
						id = "숲의 심장",
						statArrows = {
							aspd = 0,
							atk = 3,
							distance = 1,
							hp = 4
						}
					}
				})
			end

			for _, field in ipairs({
				"subclass",
				"subclassName",
				"subclassKey"
			}) do
				local value = unit[field]

				if value == "월광사제" or value == "Moon Priestess" or value == "월광사제 (Moon Priestess)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "지원형",
							name = "초승달 여왕",
							asset = "초승달 여왕",
							id = "초승달 여왕",
							statArrows = {
								aspd = 1,
								atk = 3,
								distance = 1,
								hp = 3
							}
						}
					})
				elseif value == "나이트메어" or value == "Nightmare" or value == "나이트메어 (Nightmare)" then
					return finalize({
						{
							keepStatArrows = true,
							classType = "치명형",
							name = "아포칼립스",
							asset = "아포칼립스",
							id = "아포칼립스",
							statArrows = {
								aspd = 0,
								atk = 4,
								distance = 0,
								hp = 4
							}
						}
					})
				elseif value == "초원 기병" or value == "Steppe Cavalry" or value == "초원 기병 (Steppe Cavalry)" then
					return finalize({
						{
							name = "켄타우로스",
							classType = "범위형",
							asset = "켄타로우스",
							id = "켄타로우스",
							statArrows = {
								aspd = 1,
								atk = 3,
								distance = 1,
								hp = 3
							}
						}
					})
				elseif value == "후사르" or value == "Hussar" or value == "후사르 (Hussar)" then
					return finalize({
						{
							name = "윙드 후사르",
							classType = "지원형",
							asset = "윙드 후사르",
							id = "윙드 후사르",
							statArrows = {
								aspd = 0,
								atk = 2,
								distance = 0,
								hp = 4
							}
						}
					})
				end
			end

			local isElfCavalry = unit.subclass == "엘프 기병" or unit.subclassName == "엘프 기병" or unit.subclassKey == "엘프 기병"
			local isSavageCavalry = unit.subclass == "야만 기병" or unit.subclassName == "야만 기병" or unit.subclassKey == "야만 기병"
			local isAxeCavalry = unit.subclass == "도끼 기병" or unit.subclassName == "도끼 기병" or unit.subclassKey == "도끼 기병"

			if unit.subclass == "돌격병" or unit.subclassName == "돌격병" or unit.subclassKey == "돌격병" then
				return finalize({
					{
						asset = "MiniHorseMan03",
						id = "MiniHorseMan03",
						name = "중기병"
					}
				})
			end

			if isAxeCavalry then
				return finalize({
					{
						id = "무법 기병",
						name = "무법 기병",
						skillDesc = "무법 기병으로 전직",
						asset = "무법 기병",
						skillName = "전직 특성"
					}
				})
			end

			if isSavageCavalry then
				return finalize({
					{
						id = "광폭 기병",
						name = "광폭 기병",
						skillDesc = "광폭 기병으로 전직",
						asset = "광폭 기병",
						skillName = "전직 특성"
					}
				})
			end

			if isElfCavalry then
				return finalize({
					{
						id = "하이 엘프 기병",
						name = "하이 엘프 기병",
						skillDesc = "하이 엘프 기병으로 전직",
						asset = "하이 엘프 기병",
						skillName = "전직 특성"
					}
				})
			end
		end

		if rank == 4 then
			local isBerserkCavalry = unit.subclass == "광폭 기병" or unit.subclassName == "광폭 기병" or unit.subclassKey == "광폭 기병"

			if unit.subclass == "하이 엘프 기병" or unit.subclassName == "하이 엘프 기병" or unit.subclassKey == "하이 엘프 기병" or isBerserkCavalry then
				return finalize({
					{
						asset = "그리즐",
						id = "그리즐",
						name = "그리즐"
					}
				})
			end

			local isWarBear = unit.subclass == "워베어" or unit.subclassName == "워베어" or unit.subclassKey == "워베어"

			if unit.subclass == "MiniHorseMan03" or unit.subclassName == "중기병" or unit.subclassKey == "MiniHorseMan03" or unit.subclassKey == "중기병" or isWarBear then
				return finalize({
					{
						asset = "그리즐",
						id = "그리즐",
						name = "그리즐"
					}
				})
			end

			local isElfHeavyCavalry = unit.subclass == "엘프 중기병" or unit.subclassName == "엘프 중기병" or unit.subclassKey == "엘프 중기병"

			if unit.subclass == "해골 중기병" or unit.subclassName == "해골 중기병" or unit.subclassKey == "해골 중기병" or isElfHeavyCavalry then
				return finalize({
					{
						asset = "데스 나이트",
						id = "데스 나이트",
						name = "데스 나이트"
					}
				})
			end
		end

		if rank == 5 then
			local isDeathKnight = unit.subclass == "데스 나이트" or unit.subclassName == "데스 나이트" or unit.subclassKey == "데스 나이트" or unit.subclass == "Death Knight"

			if unit.subclass == "그리즐" or unit.subclassName == "그리즐" or unit.subclassKey == "그리즐" or unit.subclass == "Grizzle" then
				return finalize({
					{
						asset = "우르간",
						id = "우르간",
						name = "우르간"
					}
				})
			end

			if isDeathKnight then
				return finalize({
					{
						asset = "데스 로드",
						id = "데스 로드",
						name = "데스 로드"
					}
				})
			end
		end

		return finalize({
			{
				asset = "MiniHorseMan03",
				id = "MiniHorseMan03",
				name = "중기병"
			},
			{
				asset = "워베어",
				id = "워베어",
				name = "워베어"
			}
		})
	end

	return finalize({
		{
			name = "클래스 A",
			id = "C1"
		},
		{
			name = "클래스 B",
			id = "C2"
		},
		{
			name = "클래스 C",
			id = "C3"
		}
	})
end

function M.expandTraitChoices(options, rank, enabled, pickRandom)
	if not enabled or rank ~= 3 or type(options) ~= "table" or #options == 0 or #options >= 3 then
		return options
	end

	pickRandom = pickRandom or function(count)
		return love.math.random(count)
	end

	local out = {}

	for _, option in ipairs(options) do
		out[#out + 1] = option
	end

	while #out < 3 do
		local copy = {}

		for key, value in pairs(options[pickRandom(#options)]) do
			copy[key] = value
		end

		out[#out + 1] = copy
	end

	return out
end

-- 特性下降箭头数: 按四舍五入后的数值差比例计算, 最多 -4; 不满足条件返回 nil
function M.traitDropArrows(before, after, cap)
	local roundedBefore = math.floor((tonumber(before) or 0) + 0.5)
	local roundedAfter = math.floor((tonumber(after) or 0) + 0.5)

	if not tonumber(cap) or roundedBefore <= 0 then
		return nil
	end

	local roundedCap = math.floor(tonumber(cap) + 0.5)

	if roundedCap <= roundedAfter or roundedBefore <= roundedAfter then
		return nil
	end

	return -math.min(4, math.floor((roundedBefore - roundedAfter) * 10 / roundedBefore) + 1)
end

return M
