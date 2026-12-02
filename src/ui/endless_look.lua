-- src/ui/endless_look.lua
-- Endless-mode look generator: recolours unit portraits by tribe, builds
-- per-frame pixel maps (body/inner/outer/eyes/gems) and draws the elite/boss
-- aura, ring, glow and sweep effects, plus the heat/overtime label effects.
-- Reconstructed from the stripped LuaJIT bytecode; the disassembly listing
-- was treated as ground truth wherever the ljd draft disagreed with it.

if jit then
  jit.off(true, true)
end

local floor = math.floor
local max = math.max
local min = math.min
local sin = math.sin
local pi = math.pi

local ORDER = {
  "deep",
  "blood",
  "frost",
  "ash",
  "venom",
  "royal",
  "shadow",
  "sand"
}

local SAMPLE = {
  "Orc",
  "Observer",
  "Wasteland Warrior",
  "Axe Lizard",
  "Clawed Demon",
  "Space Knight"
}

local PARTS = {
    ["MiniOrc.png"] = {
      kin = "Orcs",
      roles = {
        BROWN = "leather",
        RED = "cloth",
        GREEN = "body",
        STEEL = "metal"
      }
    },
    ["03Observer.png"] = {
      kin = "Eyes",
      roles = {
        SLATE = "body"
      }
    },
    ["04WastelandWarrior.png"] = {
      kin = "Gnolls",
      roles = {
        BROWN = "body",
        GREY = "keep",
        BRICK = "cloth",
        STEEL = "metal"
      },
      eyes = {
        f7f757 = true
      }
    },
    ["02AxeLizard.png"] = {
      kin = "Lizard",
      roles = {
        BROWN = "body",
        SLATE = "cloth",
        RED = "accent",
        STEEL = "metal"
      }
    },
    ["05ClawedDemon.png"] = {
      kin = "Demon",
      roles = {
        BRICK = "body",
        STEEL = "metal"
      },
      eyes = {
        d01000 = true
      }
    },
    ["04Space Knight.png"] = {
      kin = "Star",
      roles = {
        BLUE = "body",
        GOLD = "metal",
        PURPLE = "cloth"
      },
      eyes = {
        ["27fff8"] = true
      }
    },
    ["MiniOrcShaman.png"] = {
      kin = "Orcs",
      boss = "caster",
      roles = {
        BROWN = "leather",
        GREEN = "body",
        GREY = "keep",
        RED = "cloth",
        STEEL = "fur"
      }
    },
    ["MiniOrcWerewolf.png"] = {
      kin = "Orcs",
      boss = "beast",
      roles = {
        BROWN = "leather",
        GREEN = "body",
        GREY = "fur",
        RED = "cloth",
        STEEL = "metal"
      },
      eyes = {
        f0d50a = true
      }
    },
    ["MiniOrcPriest.png"] = {
      kin = "Orcs",
      boss = "caster",
      roles = {
        BROWN = "leather",
        GREEN = "body",
        GREY = "cloth",
        RED = "accent",
        STEEL = "metal"
      }
    },
    ["01Beholder.png"] = {
      kin = "Eyes",
      boss = "aberration",
      roles = {
        SLATE = "body"
      },
      glints = {
        e5e9de = true
      }
    },
    ["02VenomMaw.png"] = {
      kin = "Eyes",
      boss = "aberration",
      roles = {
        SLATE = "body"
      },
      extra = {
        body = "444468 646496 9f9fc6"
      },
      eyes = {
        f0d50a = true
      }
    },
    ["03CaveBasilisk.png"] = {
      kin = "Lizard",
      boss = "beast",
      roles = {
        SLATE = "body"
      },
      extra = {
        body = "566987"
      },
      eyes = {
        ac3232 = true
      }
    },
    ["01Dunefang.png"] = {
      kin = "Gnolls",
      boss = "beast",
      roles = {
        BROWN = "body",
        GREY = "keep",
        BRICK = "cloth",
        STEEL = "metal"
      },
      eyes = {
        f7f757 = true
      }
    },
    ["02Bloodtail.png"] = {
      kin = "Gnolls",
      boss = "beast",
      roles = {
        GREY = "body",
        SLATE = "cloth",
        BROWN = "leather"
      },
      extra = {
        body = "3d3b39",
        accent = "9a8a70 6d6158"
      },
      eyes = {
        f7f757 = true
      }
    },
    ["03WastelandPiper.png"] = {
      kin = "Gnolls",
      boss = "beast",
      roles = {
        BROWN = "leather",
        GREY = "keep",
        BRICK = "body"
      },
      bodyMap = {
        blood = {
          352,
          0.72,
          1
        }
      },
      extra = {
        accent = "dd9a39 9f5f00"
      },
      eyes = {
        f7f757 = true
      }
    },
    ["01DragonkinShaman.png"] = {
      kin = "Lizard",
      boss = "caster",
      roles = {
        BROWN = "keep",
        RED = "cloth",
        BRICK = "body"
      },
      extra = {
        metal = "f0d50a e09128"
      }
    },
    ["02SpineTyrant.png"] = {
      kin = "Lizard",
      boss = "beast",
      roles = {},
      extra = {
        cloth = "650714 a82113",
        leather = "6a3a29 8e5b3d",
        body = "383857 777798 a5acbe"
      },
      eyes = {
        f8e93d = true
      }
    },
    ["03RazorscaleElder.png"] = {
      kin = "Lizard",
      boss = "caster",
      roles = {},
      extra = {
        cloth = "a82113 650714",
        leather = "6a3a29 59322d 8e5b3d 946b5b",
        body = "383857 777798 a5acbe",
        metal = "f8e93d a07d1e fff795"
      }
    },
    ["01DarkLord.png"] = {
      kin = "Demon",
      armored = true,
      boss = "armored",
      roles = {
        GREY = "keep",
        SLATE = "cloth",
        RED = "accent",
        STEEL = "metal"
      }
    },
    ["02Skeleton Dragon.png"] = {
      kin = "Bone",
      boss = "dragon",
      roles = {
        STEEL = "body"
      },
      extra = {
        body = "42596c"
      }
    },
    ["03Doom Dragon.png"] = {
      kin = "Demon",
      boss = "dragon",
      roles = {
        GREY = "body",
        BRICK = "cloth"
      },
      gearMap = {
        ash = {
          cloth = {
            18,
            0.75,
            1.15
          }
        }
      },
      eyes = {
        d01000 = true
      }
    },
    ["01Twin Star Lords.png"] = {
      kin = "Star",
      armored = true,
      boss = "armored",
      roles = {
        BLUE = "cloth"
      },
      extra = {
        cloth = "52a6e7 22324d 90d5f6 6e96c9 3d547c 3f548c 5585c8",
        keep = "b39524 f8e93d fff688",
        accent = "8034cd 55269a"
      },
      glints = {
        fff688 = true,
        f8e93d = true
      }
    },
    ["01Twin Star Lords_2.png"] = {
      kin = "Star",
      armored = true,
      boss = "armored",
      roles = {
        BLUE = "cloth"
      },
      extra = {
        cloth = "52a6e7 22324d 90d5f6 6e96c9 3d547c 3f548c 5585c8",
        keep = "b39524 f8e93d fff688",
        accent = "8034cd 55269a"
      },
      glints = {
        fff688 = true,
        f8e93d = true
      }
    },
    ["02Star Judge.png"] = {
      kin = "Star",
      armored = true,
      boss = "caster",
      roles = {},
      extra = {
        cloth = "48508f 292c47 242a55 3c4165 8034cd 491b8c",
        metal = "9196a3",
        accent = "e9ba65 9c5e2f"
      },
      glints = {
        e8e8e8 = true
      }
    },
    ["03Cosmic Sovereign.png"] = {
      kin = "Star",
      armored = true,
      boss = "armored",
      roles = {
        BLUE = "cloth"
      },
      extra = {
        cloth = "a3daf9 52a6e7",
        keep = "f8e93d b39524",
        accent = "7164bd 4558ac 22286e ac60f5 42387a 31375c"
      },
      glints = {
        f8e93d = true,
        f5fcfd = true,
        fafdfe = true
      }
    }
}

local LOOK = {
    shade = {
      265,
      0.35,
      0.55
    },
    wraith = {
      190,
      0.18,
      1.25
    },
    gilt = {
      44,
      0.8,
      1.15
    },
    statue = {
      30,
      0.06,
      0.95
    },
    frost = {
      200,
      0.35,
      1.15
    },
    vampire = {
      352,
      0.5,
      0.88
    },
    venom = {
      92,
      0.45,
      0.95
    },
    mirror = {
      210,
      0.08,
      1.22
    }
}

local KIND = {
    champion = {
      color = "gold",
      ring = "crest"
    },
    giant = {},
    runt = {
      color = "mint",
      ring = "solid"
    },
    ironclad = {
      color = "steel",
      ring = "double"
    },
    regen = {
      color = "green",
      ring = "wisp"
    },
    berserk = {
      color = "ember",
      ring = "lit"
    },
    splitter = {
      color = "purple",
      ring = "solid"
    },
    shade = {
      look = "shade"
    },
    wraith = {
      look = "wraith",
      alpha = 0.62
    },
    gilt = {
      look = "gilt",
      shine = true
    },
    statue = {
      look = "statue"
    },
    frost = {
      look = "frost",
      color = "ice",
      ring = "lit"
    },
    ember = {
      color = "ember",
      ring = "wisp"
    },
    vampire = {
      look = "vampire"
    },
    guardian = {
      color = "blue",
      ring = "double"
    },
    venom = {
      look = "venom"
    },
    mirror = {
      look = "mirror",
      color = "steel",
      ring = "lit"
    },
    charger = {
      color = "ash",
      ring = "wisp"
    }
}

local module = {
  ORDER = ORDER,
  SAMPLE = SAMPLE,
  PARTS = PARTS,
  LOOK = LOOK,
  KIND = KIND
}

-- hex colour -> {cluster name, shade index 0..4}
local colorClusters = {
  ["186820"] = {
    "GREEN",
    1
  },
  ["209830"] = {
    "GREEN",
    2
  },
  ["48d060"] = {
    "GREEN",
    3
  },
  ["623f2a"] = {
    "BROWN",
    1
  },
  ["705030"] = {
    "BROWN",
    1
  },
  b07040 = {
    "BROWN",
    2
  },
  c88850 = {
    "BROWN",
    3
  },
  f8c090 = {
    "BROWN",
    4
  },
  ["57201a"] = {
    "BRICK",
    1
  },
  ["6f2f27"] = {
    "BRICK",
    2
  },
  a7473f = {
    "BRICK",
    3
  },
  df5f57 = {
    "BRICK",
    4
  },
  ["901000"] = {
    "RED",
    1
  },
  d01000 = {
    "RED",
    2
  },
  e0540d = {
    "RED",
    3
  },
  ["373757"] = {
    "SLATE",
    1
  },
  ["4f4f77"] = {
    "SLATE",
    2
  },
  ["777797"] = {
    "SLATE",
    3
  },
  a7a7bf = {
    "SLATE",
    4
  },
  ["312e2d"] = {
    "GREY",
    0
  },
  ["3e3b39"] = {
    "GREY",
    1
  },
  ["4e4b49"] = {
    "GREY",
    2
  },
  ["73716f"] = {
    "GREY",
    3
  },
  ["5a7b94"] = {
    "STEEL",
    1
  },
  ["608898"] = {
    "STEEL",
    1
  },
  ["8cadc6"] = {
    "STEEL",
    2
  },
  ["98c0d0"] = {
    "STEEL",
    3
  },
  b5d6de = {
    "STEEL",
    3
  },
  d8f8f8 = {
    "STEEL",
    4
  },
  ["2754a0"] = {
    "BLUE",
    1
  },
  ["4275bd"] = {
    "BLUE",
    2
  },
  ["7faef0"] = {
    "BLUE",
    3
  },
  b2ddff = {
    "BLUE",
    4
  },
  ["7310ad"] = {
    "PURPLE",
    1
  },
  ["9343d9"] = {
    "PURPLE",
    2
  },
  c68df7 = {
    "PURPLE",
    3
  },
  dfbdfc = {
    "PURPLE",
    4
  },
  bfa71f = {
    "GOLD",
    1
  },
  dfc76f = {
    "GOLD",
    2
  },
  f7f757 = {
    "GOLD",
    3
  }
}

-- kin -> tribe -> {hue, saturation, lightness} body palette
local kinPalettes = {
  Orcs = {
    deep = {
      160,
      0.5,
      0.85
    },
    blood = {
      10,
      0.55,
      0.98
    },
    frost = {
      195,
      0.16,
      1.12
    },
    ash = {
      28,
      0.16,
      0.95
    },
    venom = {
      70,
      0.58,
      1
    },
    royal = {
      150,
      0.62,
      0.92
    },
    shadow = {
      225,
      0.26,
      0.82
    },
    sand = {
      38,
      0.48,
      1.06
    }
  },
  Eyes = {
    deep = {
      200,
      0.5,
      0.88
    },
    blood = {
      352,
      0.48,
      0.98
    },
    frost = {
      200,
      0.22,
      1.15
    },
    ash = {
      26,
      0.14,
      1
    },
    venom = {
      88,
      0.38,
      1
    },
    royal = {
      268,
      0.5,
      1.02
    },
    shadow = {
      272,
      0.32,
      0.82
    }
  },
  Gnolls = {
    deep = {
      20,
      0.5,
      0.8
    },
    blood = {
      12,
      0.68,
      0.98
    },
    frost = {
      40,
      0.08,
      1.25
    },
    ash = {
      30,
      0.16,
      0.95
    },
    royal = {
      38,
      0.66,
      1.08
    },
    shadow = {
      25,
      0.24,
      0.7
    },
    sand = {
      40,
      0.42,
      1.1
    }
  },
  Lizard = {
    deep = {
      175,
      0.48,
      0.88
    },
    blood = {
      8,
      0.58,
      0.98
    },
    frost = {
      200,
      0.22,
      1.08
    },
    ash = {
      25,
      0.12,
      0.95
    },
    venom = {
      82,
      0.58,
      1
    },
    royal = {
      145,
      0.58,
      1.02
    },
    shadow = {
      262,
      0.28,
      0.82
    },
    sand = {
      36,
      0.48,
      1.02
    }
  },
  Demon = {
    deep = {
      338,
      0.55,
      0.85
    },
    blood = {
      352,
      0.74,
      1
    },
    frost = {
      212,
      0.34,
      1.08
    },
    ash = {
      18,
      0.2,
      0.95
    },
    venom = {
      92,
      0.48,
      0.98
    },
    royal = {
      298,
      0.5,
      1.02
    },
    shadow = {
      268,
      0.36,
      0.82
    }
  },
  Star = {
    deep = {
      224,
      0.62,
      0.85
    },
    blood = {
      342,
      0.58,
      0.98
    },
    frost = {
      200,
      0.16,
      1.12
    },
    ash = {
      250,
      0.12,
      0.98
    },
    venom = {
      165,
      0.55,
      1
    },
    royal = {
      272,
      0.58,
      1.02
    },
    shadow = {
      256,
      0.48,
      0.8
    }
  },
  Bone = {
    deep = {
      200,
      0.15,
      0.85
    },
    blood = {
      5,
      0.3,
      0.95
    },
    frost = {
      200,
      0.14,
      1.05
    },
    ash = {
      260,
      0.05,
      0.75
    },
    royal = {
      44,
      0.5,
      1.05
    },
    shadow = {
      265,
      0.2,
      0.8
    }
  }
}

-- tribe -> {target hue, max hue delta, saturation scale, value}
local tribeAdjust = {
  deep = {
    190,
    22,
    0.9,
    0.86
  },
  blood = {
    8,
    22,
    1.05,
    0.98
  },
  frost = {
    200,
    16,
    0.55,
    1.1
  },
  ash = {
    30,
    0,
    0.4,
    0.92
  },
  venom = {
    70,
    20,
    1,
    1
  },
  royal = {
    0,
    0,
    1.12,
    1.02
  },
  shadow = {
    250,
    20,
    0.75,
    0.84
  },
  sand = {
    40,
    22,
    0.8,
    1.05
  }
}

local LIZARD_KIN = "Lizard"

-- tribe -> {eye hex, cloth/accent/metal = {hue, saturation, lightness}}
local tribeGear = {
  deep = {
    eye = "7ff8f0",
    cloth = {
      222,
      0.5,
      0.85
    },
    accent = {
      182,
      0.5,
      1
    },
    metal = {
      200,
      0.2,
      0.85
    }
  },
  blood = {
    eye = "ff6a50",
    cloth = {
      0,
      0.3,
      0.55
    },
    accent = {
      352,
      0.72,
      1
    },
    metal = {
      15,
      0.1,
      0.75
    }
  },
  frost = {
    eye = "b8fbff",
    cloth = {
      205,
      0.12,
      1.9
    },
    accent = {
      196,
      0.5,
      1.3
    },
    metal = {
      205,
      0.1,
      1.12
    }
  },
  ash = {
    eye = "ffb43a",
    cloth = {
      25,
      0.1,
      0.6
    },
    accent = {
      22,
      0.78,
      1.2
    },
    metal = {
      20,
      0.06,
      0.7
    }
  },
  venom = {
    eye = "d2f04a",
    cloth = {
      292,
      0.38,
      0.85
    },
    accent = {
      72,
      0.62,
      1.3
    },
    metal = {
      40,
      0.5,
      1
    }
  },
  royal = {
    eye = "fff07a",
    cloth = {
      268,
      0.58,
      1
    },
    accent = {
      44,
      0.72,
      1.5
    },
    metal = {
      45,
      0.75,
      1.15
    }
  },
  shadow = {
    eye = "cf9bff",
    cloth = {
      260,
      0.14,
      0.5
    },
    accent = {
      276,
      0.45,
      1
    },
    metal = {
      245,
      0.12,
      0.8
    }
  },
  sand = {
    eye = "ffc04a",
    cloth = {
      40,
      0.2,
      1.9
    },
    accent = {
      176,
      0.5,
      1.1
    },
    metal = {
      32,
      0.55,
      1
    }
  }
}

local function tribeSetExcept(...)
  local set = {
    blood = true,
    deep = true,
    sand = true,
    shadow = true,
    royal = true,
    venom = true,
    ash = true,
    frost = true
  }

  for _, excluded in ipairs({ ... }) do
    set[excluded] = nil
  end

  return set
end

local kinFits = {
  Orcs = tribeSetExcept(),
  Lizard = tribeSetExcept(),
  Eyes = tribeSetExcept("sand"),
  Demon = tribeSetExcept("sand"),
  Star = tribeSetExcept("sand"),
  Gnolls = tribeSetExcept("venom"),
  Bone = tribeSetExcept("sand", "venom")
}

-- tribe -> ordered fallback tribes used by fit()
local tribeFallbacks = {
  sand = {
    "ash",
    "deep"
  },
  venom = {
    "shadow",
    "deep"
  },
  blood = {
    "deep"
  },
  frost = {
    "ash",
    "deep"
  },
  ash = {
    "shadow",
    "deep"
  },
  royal = {
    "deep"
  },
  shadow = {
    "ash",
    "deep"
  },
  deep = {}
}

local METAL_MIN_DEPTH = 5

local frostMetal = {
  45,
  0.75,
  1.15
}

local plainMetal = {
  205,
  0.08,
  1.2
}

-- tribe -> {hue, saturation, lightness} for cloth on armored parts
local tribeCloth = {
  deep = {
    215,
    0.45,
    0.9
  },
  blood = {
    355,
    0.6,
    0.88
  },
  frost = {
    205,
    0.25,
    1.1
  },
  ash = {
    20,
    0.1,
    0.75
  },
  venom = {
    100,
    0.45,
    0.85
  },
  royal = {
    268,
    0.55,
    1
  },
  shadow = {
    262,
    0.3,
    0.78
  },
  sand = {
    35,
    0.45,
    1
  }
}

-- per-shade-index saturation multipliers used by shadeFor
local shadeMuls = {
  1.1,
  1.05,
  1,
  0.88,
  0.7
}

local function hexToRgb(hex)
  return tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
end

local function hexToRgbNorm(hex)
  local r, g, b = hexToRgb(hex)

  return (r + 0.25) / 255, (g + 0.25) / 255, (b + 0.25) / 255
end

local function rgbToHex(r, g, b)
  return string.format("%02x%02x%02x", r, g, b)
end

local function rgbToHsv(r, g, b)
  r = r / 255
  g = g / 255
  b = b / 255

  local mx = max(r, g, b)
  local delta = mx - min(r, g, b)
  local h = 0

  if delta > 1e-06 then
    h = (mx == r and (g - b) / delta % 6 or mx == g and (b - r) / delta + 2 or (r - g) / delta + 4) * 60
  end

  return h, mx > 0 and delta / mx or 0, mx
end

local function hsvToRgb(h, s, v)
  h = h % 360 / 60

  local sector = floor(h)
  local f = h - sector
  local p = v * (1 - s)
  local q = v * (1 - s * f)
  local t = v * (1 - s * (1 - f))
  local r, g, b = nil

  if sector == 0 then
    b = p
    g = t
    r = v
  elseif sector == 1 then
    b = p
    g = v
    r = q
  elseif sector == 2 then
    b = t
    g = v
    r = p
  elseif sector == 3 then
    b = v
    g = q
    r = p
  elseif sector == 4 then
    b = v
    g = p
    r = t
  else
    b = q
    g = p
    r = v
  end

  return floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5)
end

local function shadeIndex(r, g, b)
  local v = max(r, g, b) / 255

  if v < 0.3 then
    return 0
  elseif v < 0.5 then
    return 1
  elseif v < 0.7 then
    return 2
  elseif v < 0.88 then
    return 3
  end

  return 4
end

-- folder name (kin) -> canonical kin name
local kinAliases = {
  Gnolls = "Gnolls",
  Eyes = "Eyes",
  Orcs = "Orcs",
  ["Star Wanderers"] = "Star",
  Demon = "Demon",
  Lizard = "Lizard"
}

-- kin -> ordered body-cluster candidates for analyzeImage
local bodyCandidates = {
  Orcs = {
    "GREEN",
    "BROWN",
    "SLATE"
  },
  Eyes = {
    "SLATE",
    "BRICK",
    "PURPLE",
    "GREEN",
    "BROWN",
    "BLUE"
  },
  Gnolls = {
    "BROWN",
    "GREY"
  },
  Lizard = {
    "GREEN",
    "BROWN",
    "BRICK",
    "BLUE",
    "SLATE"
  },
  Demon = {
    "BRICK",
    "RED",
    "SLATE",
    "PURPLE"
  },
  Star = {
    "BLUE",
    "PURPLE",
    "SLATE"
  }
}

local eyeColors = {
  d01000 = true,
  ["27fff8"] = true,
  f0d50a = true,
  f7f757 = true
}

-- Builds a part description ({kin, roles, eyes}) by sampling an image.
local function analyzeImage(imageData, kin)
  local w, h = imageData:getDimensions()
  local clusterCount = {}
  local colourCount = {}
  local total = 0

  for y = 0, min(h, 32) - 1 do
    for x = 0, w - 1 do
      local r, g, b, a = imageData:getPixel(x, y)

      if a > 0 then
        local hex = rgbToHex(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))

        colourCount[hex] = (colourCount[hex] or 0) + 1

        local entry = colorClusters[hex]

        if entry then
          clusterCount[entry[1]] = (clusterCount[entry[1]] or 0) + 1
        end

        total = total + 1
      end
    end
  end

  local part = {
    kin = kin,
    roles = {},
    eyes = {}
  }

  if total == 0 then
    return part
  end

  for hex, count in pairs(colourCount) do
    if eyeColors[hex] and count / total < 0.025 then
      part.eyes[hex] = true
    end
  end

  local body = nil

  for _, cluster in ipairs(bodyCandidates[kin] or {}) do
    if (clusterCount[cluster] or 0) / total >= 0.08 then
      body = cluster

      break
    end
  end

  if body then
    part.roles[body] = "body"
  end

  part.roles.STEEL = part.roles.STEEL or "metal"
  part.roles.GOLD = part.roles.GOLD or "metal"
  part.roles.GREY = part.roles.GREY or "keep"

  if body ~= "BROWN" then
    part.roles.BROWN = "leather"
  end

  local rest = {}

  for _, cluster in ipairs({
    "GREEN",
    "BRICK",
    "RED",
    "SLATE",
    "BLUE",
    "PURPLE"
  }) do
    if not part.roles[cluster] and (clusterCount[cluster] or 0) > 0 then
      rest[#rest + 1] = cluster
    end
  end

  table.sort(rest, function(a, b)
    return (clusterCount[a] or 0) > (clusterCount[b] or 0)
  end)

  for i, cluster in ipairs(rest) do
    part.roles[cluster] = i == 1 and "cloth" or "accent"
  end

  return part
end

local function kinFromPath(path)
  return path and path:match("enemy/([^/]+)/") or nil
end

local function fileName(path)
  return path and path:match("([^/]+)$") or nil
end

local partCache = {}

local function luminance(r, g, b)
  return 0.299 * r + 0.587 * g + 0.114 * b
end

local function clampHueToward(h, target, maxDelta)
  local delta = (target - h + 540) % 360 - 180

  if math.abs(delta) <= maxDelta then
    return target
  end

  return h + (delta > 0 and maxDelta or -maxDelta)
end

-- Maps an rgb colour onto a target {hue, saturation, lightness} triple,
-- keeping the colour's own shade class: hue is pulled toward the warm/cool
-- pole for extreme shades, saturation is stepped down until the target
-- luminance is reachable, then lightness is binary-searched to match it.
local function shadeFor(r, g, b, shadeIdx, target, valueMul, satMul)
  local h = target[1]
  local idx = max(0, min(4, shadeIdx or 2))

  if idx < 2 then
    h = clampHueToward(h, 250, 8 * (2 - idx))
  elseif idx > 2 then
    h = clampHueToward(h, 55, 7 * (idx - 2))
  end

  local s = min(1, target[2] * shadeMuls[idx + 1] * (satMul or 1))
  local v = max(0, min(255, luminance(r, g, b) * target[3] * (valueMul or 1)))

  for _ = 1, 20 do
    if v <= luminance(hsvToRgb(h, s, 1)) or s <= 0 then
      break
    end

    s = max(0, s - 0.05)
  end

  local lo = 0
  local hi = 1

  for _ = 1, 24 do
    local mid = (lo + hi) / 2

    if luminance(hsvToRgb(h, s, mid)) >= v then
      hi = mid
    else
      lo = mid
    end
  end

  return hsvToRgb(h, s, (lo + hi) / 2)
end

-- The mapper behind a named look (elite "shade", "wraith", ...): retints a
-- colour toward the look's HSL triple, leaving dark colours (luminance < 41)
-- and unknown looks untouched.
local function lookTint(look, r, g, b)
  local target = LOOK[look]

  if not target or luminance(r, g, b) < 41 then
    return nil
  end

  return shadeFor(r, g, b, shadeIndex(r, g, b), target, 1, 1)
end

-- colour ladder name -> {light, mid, dark} hex colours
local colorLadders = {
  gold = {
    "f0d50a",
    "e09128",
    "9f5f00"
  },
  mint = {
    "39efad",
    "10bd94",
    "0b896b"
  },
  steel = {
    "d8f8f8",
    "8cadc6",
    "5a7b94"
  },
  green = {
    "99e550",
    "48d060",
    "209830"
  },
  ember = {
    "f8a050",
    "e0540d",
    "901000"
  },
  purple = {
    "dfbdfc",
    "c68df7",
    "9343d9"
  },
  ice = {
    "eefcff",
    "b8e0f4",
    "4a7aa0"
  },
  blue = {
    "7faef0",
    "4275bd",
    "2754a0"
  },
  ash = {
    "d0ccc2",
    "a8a49c",
    "5a5754"
  }
}

local function tribesAt(depth)
  local n = #ORDER
  local idx = max(0, (depth or 1) - 1)
  local cycle = floor(idx / n)

  return ORDER[idx % n + 1], ORDER[(idx + cycle * 3) % n + 1], cycle > 0 and -1 or 0
end

local function fit(part, tribe)
  local fits = part.fits or kinFits[part.kin] or kinFits.Orcs

  if fits[tribe] then
    return tribe
  end

  for _, fallback in ipairs(tribeFallbacks[tribe] or {}) do
    if fits[fallback] then
      return fallback
    end
  end

  return "deep"
end

local function partFor(unitId)
  if partCache[unitId] ~= nil then
    return partCache[unitId] or nil
  end

  local assets = require("src.data.assets")
  local meta = assets.unitsMeta and assets.unitsMeta[unitId]
  local unit = assets.units and assets.units[unitId]
  local used = meta and meta.used
  local part = PARTS[fileName(used) or ""]

  if not part and unit and unit.imageData then
    local kin = kinAliases[kinFromPath(used) or ""]

    if kin then
      part = analyzeImage(unit.imageData, kin)
    end
  end

  if part and part.lean == nil then
    part.lean = kinFromPath(used) == LIZARD_KIN
  end

  if part and part.extra and not part._extra then
    part._extra = {}

    for role, hexes in pairs(part.extra) do
      for hex in hexes:gmatch("%x%x%x%x%x%x") do
        part._extra[hex:lower()] = role
      end
    end
  end

  partCache[unitId] = part or false

  return part
end

-- The colour mapper behind image(): maps one rgb colour of a part onto the
-- tribe palettes for the given depth. Returns r, g, b or nil (keep colour).
local function swap(r, g, b, part, depth, tribes)
  local hex = rgbToHex(r, g, b)
  local tribeA, tribeB, flip = module.tribesAt(depth)

  if tribes and tribes[1] then
    tribeA = tribes[1]
    tribeB = tribes[2] or tribes[1]
    flip = (depth or 0) > #ORDER and -1 or 0
  end

  tribeA = fit(part, tribeA)
  tribeB = fit(part, tribeB)

  local gear = tribeGear[tribeB]

  if part.eyes and part.eyes[hex] then
    return hexToRgb(gear.eye)
  end

  local role, shadeIdx = nil

  if part._extra and part._extra[hex] then
    role = part._extra[hex]
    shadeIdx = shadeIndex(r, g, b)
  else
    local entry = colorClusters[hex]

    if not entry then
      return nil
    end

    shadeIdx = entry[2]
    role = part.roles[entry[1]]
  end

  if not role or role == "keep" then
    return nil
  end

  local factor = (flip < 0 and 0.88 or 1) * (part.boss ~= nil and 0.92 or 1)
  local target = nil

  if role == "body" or role == "fur" then
    if part.lean then
      local adj = tribeAdjust[tribeA]
      local h, s = rgbToHsv(r, g, b)

      if adj[2] > 0 then
        h = clampHueToward(h, adj[1], adj[2])
      end

      target = {
        h,
        min(1, s * adj[3]),
        adj[4]
      }
    else
      target = part.bodyMap and part.bodyMap[tribeA] or (kinPalettes[role == "fur" and "Gnolls" or part.kin] or kinPalettes.Orcs)[tribeA]
    end
  elseif role == "cloth" or role == "accent" or role == "metal" then
    if part.gearMap and part.gearMap[tribeB] and part.gearMap[tribeB][role] then
      target = part.gearMap[tribeB][role]
    end

    if not target and role == "metal" and part.boss ~= nil and METAL_MIN_DEPTH <= depth then
      target = tribeB == "frost" and frostMetal or plainMetal
    end

    if not target and role == "cloth" and part.armored then
      target = tribeCloth[tribeB]
    end

    if not target then
      target = gear[role]
    end
  elseif role == "leather" then
    if factor >= 1 then
      return nil
    end

    local h, s = rgbToHsv(r, g, b)

    target = {
      h,
      s,
      1
    }
  end

  if not target then
    return nil
  end

  return shadeFor(r, g, b, shadeIdx, target, factor, part.boss ~= nil and 1.08 or 1)
end

module.tribesAt = tribesAt
module.fit = fit
module.partFor = partFor
module.swap = swap

local runsCache = setmetatable({}, {
  __mode = "k"
})

-- Run-length scan of an FFI pixel buffer: returns flat {start, last, key}
-- runs (byte offsets) plus the list of unique colour keys.
local function analyzeRuns(imageData, bytes, count)
  if runsCache[imageData] then
    return runsCache[imageData]
  end

  local runs = {}
  local colours = {}
  local seen = {}
  local n = 0
  local curKey, curStart, curLast = nil

  for off = 0, count * 4 - 4, 4 do
    if bytes[off + 3] > 0 then
      local key = bytes[off] * 65536 + bytes[off + 1] * 256 + bytes[off + 2]

      if not seen[key] then
        seen[key] = true
        colours[#colours + 1] = key
      end

      if curKey ~= nil and key == curKey and off == curLast + 4 then
        curLast = off
      else
        if curKey ~= nil then
          runs[n + 1] = curStart
          runs[n + 2] = curLast
          runs[n + 3] = curKey
          n = n + 3
        end

        curKey = key
        curLast = off
        curStart = off
      end
    end
  end

  if curKey ~= nil then
    runs[n + 1] = curStart
    runs[n + 2] = curLast
    runs[n + 3] = curKey
  end

  local result = {
    runs = runs,
    colours = colours
  }

  runsCache[imageData] = result

  return result
end

-- Recolours a clone of imageData through mapper(r, g, b) -> r, g, b | nil.
-- Uses the FFI run fast path when possible, FFI direct writes when
-- `direct` is set, and mapPixel otherwise.
local function recolor(imageData, mapper, direct)
  local clone = imageData:clone()
  local w, h = clone:getDimensions()
  local mapped = {}

  local function mapColour(r, g, b)
    local key = r * 65536 + g * 256 + b
    local cached = mapped[key]

    if cached == nil then
      local nr, ng, nb = mapper(r, g, b)

      if nr then
        cached = {
          nr,
          ng,
          nb
        }
      else
        cached = false
      end

      mapped[key] = cached
    end

    return cached
  end

  local okFfi, ffi = pcall(require, "ffi")

  if okFfi and direct ~= true and clone.getFFIPointer and clone:getFormat() == "rgba8" then
    local bytes = ffi.cast("uint8_t*", clone:getFFIPointer())
    local analysis = analyzeRuns(clone, bytes, w * h)

    for _, key in ipairs(analysis.colours) do
      mapColour(floor(key / 65536), floor(key / 256) % 256, key % 256)
    end

    local runs = analysis.runs

    for i = 1, #runs, 3 do
      local entry = mapped[runs[i + 2]]

      if entry then
        for off = runs[i], runs[i + 1], 4 do
          bytes[off] = entry[1]
          bytes[off + 1] = entry[2]
          bytes[off + 2] = entry[3]
        end
      end
    end
  elseif okFfi and clone.getFFIPointer and clone:getFormat() == "rgba8" then
    local bytes = ffi.cast("uint8_t*", clone:getFFIPointer())

    for off = 0, w * h * 4 - 4, 4 do
      if bytes[off + 3] > 0 then
        local res = mapColour(bytes[off], bytes[off + 1], bytes[off + 2])

        if res then
          bytes[off] = res[1]
          bytes[off + 1] = res[2]
          bytes[off + 2] = res[3]
        end
      end
    end
  else
    clone:mapPixel(function(x, y, r, g, b, a)
      if a <= 0 then
        return r, g, b, a
      end

      local res = mapColour(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))

      if not res then
        return r, g, b, a
      end

      return res[1] / 255, res[2] / 255, res[3] / 255, a
    end)
  end

  return clone
end

if jit then
  jit.on(recolor, true)
end

module.recolor = recolor

local imageCache = {}

local function cacheKey(unitId, depth, look, tribes)
  return tostring(unitId) .. "|" .. tostring(depth or 0) .. "|" .. tostring(look or "") .. (tribes and "|" .. tribes[1] .. "|" .. (tribes[2] or tribes[1]) or "")
end

function module.image(unitId, depth, look, tribes)
  if not unitId then
    return nil
  end

  if tribes and not tribes[1] then
    tribes = nil
  end

  local key = cacheKey(unitId, depth, look, tribes)

  if imageCache[key] == nil then
    local result = false
    local assets = require("src.data.assets")
    local unit = assets.units and assets.units[unitId]
    local data = unit and unit.imageData
    local part = partFor(unitId)

    if unit and unit.imageData and (look or (part and (depth or 0) > 0)) then
      local ok, newData = pcall(recolor, data, function(r, g, b)
        if look then
          return lookTint(look, r, g, b)
        end

        return swap(r, g, b, part, depth, tribes)
      end, true)

      if ok and newData then
        local okImg, img = pcall(love.graphics.newImage, newData)

        if okImg and img then
          img:setFilter("nearest", "nearest")

          result = img
        end
      end
    end

    imageCache[key] = result
  end

  return imageCache[key] or nil
end

local metRegistry = {}

function module.met(stage, unit)
  if type(unit) ~= "table" or not (unit.skin or unit.kind) or not stage or unit.isBoss or unit.isFinalBoss then
    return
  end

  local reg = metRegistry[stage]

  if not reg then
    reg = {
      list = {},
      has = {}
    }
    metRegistry[stage] = reg
  end

  local key = unit.skin or unit.kind

  if not reg.has[key] then
    reg.has[key] = true
    reg.list[#reg.list + 1] = key
  end
end

function module.apply(unit)
  if type(unit) ~= "table" then
    return nil
  end

  local skin = unit.skin or unit.kind

  module.met(unit.endlessStage, unit)

  local look = nil
  local elite = unit.endlessElite

  if elite and not elite.boss then
    for _, kindName in ipairs(elite.kinds or {}) do
      if KIND[kindName] and KIND[kindName].look then
        look = KIND[kindName].look
        elite.lookKind = kindName
      end
    end

    if elite.set and elite.set.wraith then
      unit.color = {
        1,
        1,
        1,
        KIND.wraith.alpha
      }
    end
  end

  local img = module.image(skin, unit.endlessDepth or 0, look, unit.endlessTribes)

  if img then
    unit.customImage = img
  end

  return img
end

function module.prepare(state)
  local endless = package.loaded["src.game.endless"]

  if type(endless) ~= "table" or type(state) ~= "table" or not endless.isActive(state) or state.mode == "battle" then
    return false
  end

  if state.endless.doorDepth ~= nil then
    return false
  end

  local depth = endless.depthOf((tonumber(state.wave and state.wave.id) or 0) + 1)

  if depth < 1 then
    return false
  end

  local stageIdx = max(1, min(endless.STAGES or 6, floor(tonumber(state.stage or state.currentStage) or 1)))

  if not metRegistry[stageIdx] then
    return false
  end

  local tribeA, tribeB = endless.depthTribes(state, depth)

  if not tribeA then
    return false
  end

  local tribes = {
    tribeA,
    tribeB
  }

  for _, unitId in ipairs(metRegistry[stageIdx].list) do
    if imageCache[cacheKey(unitId, depth, nil, tribes)] == nil then
      module.image(unitId, depth, nil, tribes)

      return true
    end
  end

  return false
end

local frameCache = {}
local frameHexCache = {}

-- Analyses one quad frame of a unit's image: solid body pixels, enclosed
-- inner holes, the outer outline ring, eye/gem points, per-column tops and
-- the bounding box, all in quad-local coordinates.
function module.frameOf(unitId, quad)
  if not unitId or not quad then
    return nil
  end

  local vx, vy, vw, vh = quad:getViewport()
  local key = tostring(unitId) .. "|" .. vx .. "|" .. vy

  if frameCache[key] ~= nil then
    return frameCache[key] or nil
  end

  local assets = require("src.data.assets")
  local unit = assets.units and assets.units[unitId]
  local data = unit and unit.imageData

  if not data then
    frameCache[key] = false

    return nil
  end

  local w, h = data:getDimensions()
  local part = partFor(unitId) or {}
  local stride = vw + 6
  local grid = {}
  local body = {}
  local solid = {}
  local inner = {}
  local outer = {}
  local eyes = {}
  local gems = {}
  local top, bottom, left, right = 1000000000, -1, 1000000000, -1
  local bytes = nil
  local okFfi, ffi = pcall(require, "ffi")

  if okFfi and data.getFFIPointer and data.getFormat and data:getFormat() == "rgba8" then
    bytes = ffi.cast("const uint8_t*", data:getFFIPointer())
  end

  for dy = 0, vh - 1 do
    if h > vy + dy then
      local rowBase = (dy + 3) * stride + 4

      for dx = 0, vw - 1 do
        if w > vx + dx then
          local r, g, b, a = nil

          if bytes then
            local off = ((vy + dy) * w + vx + dx) * 4

            r = bytes[off]
            g = bytes[off + 1]
            b = bytes[off + 2]
            a = bytes[off + 3]
          else
            r, g, b, a = data:getPixel(vx + dx, vy + dy)

            if a > 0 then
              r = floor(r * 255 + 0.5)
              g = floor(g * 255 + 0.5)
              b = floor(b * 255 + 0.5)
            end
          end

          if a > 0 then
            local cell = rowBase + dx

            grid[cell] = true
            top = min(top, dy)
            bottom = max(bottom, dy)
            left = min(left, dx)
            right = max(right, dx)
            body[#body + 1] = {
              dx,
              dy
            }
            solid[dx .. "," .. dy] = true

            local colourKey = r * 65536 + g * 256 + b
            local hex = frameHexCache[colourKey]

            if not hex then
              hex = rgbToHex(r, g, b)
              frameHexCache[colourKey] = hex
            end

            local isEye = part.eyes and part.eyes[hex]

            if isEye then
              eyes[#eyes + 1] = {
                dx,
                dy
              }
            end

            local role = nil

            if part._extra and part._extra[hex] then
              role = part._extra[hex]
            elseif colorClusters[hex] and part.roles then
              role = part.roles[colorClusters[hex][1]]
            end

            if isEye or (part.glints and part.glints[hex]) or (role == "metal" and max(r, g, b) >= 204) then
              gems[#gems + 1] = {
                dx,
                dy
              }
            end
          end
        end
      end
    end
  end

  local innerGrid = {}

  for dy = -1, vh do
    for dx = -1, vw do
      local cell = (dy + 3) * stride + 4 + dx

      if not grid[cell] and (grid[cell - 1] or grid[cell + 1] or grid[cell - stride] or grid[cell + stride]) then
        inner[#inner + 1] = {
          dx,
          dy
        }
        innerGrid[cell] = true
      end
    end
  end

  for dy = -2, vh + 1 do
    for dx = -2, vw + 1 do
      local cell = (dy + 3) * stride + 4 + dx

      if not grid[cell] and not innerGrid[cell] and (grid[cell - 1] or innerGrid[cell - 1] or grid[cell + 1] or innerGrid[cell + 1] or grid[cell - stride] or innerGrid[cell - stride] or grid[cell + stride] or innerGrid[cell + stride]) then
        outer[#outer + 1] = {
          dx,
          dy
        }
      end
    end
  end

  local tops = {}

  for _, pt in ipairs(inner) do
    if not tops[pt[1]] or pt[2] < tops[pt[1]] then
      tops[pt[1]] = pt[2]
    end
  end

  if bottom < 0 then
    frameCache[key] = false

    return nil
  end

  local frame = {
    body = body,
    solid = solid,
    inner = inner,
    outer = outer,
    eyes = eyes,
    gems = gems,
    tops = tops,
    top = top,
    bottom = bottom,
    left = left,
    right = right,
    w = vw,
    h = vh
  }

  frameCache[key] = frame

  return frame
end

local function setColorHex(hex, alpha)
  local r, g, b = hexToRgbNorm(hex)

  love.graphics.setColor(r, g, b, alpha or 1)
end

local function drawPixels(points, hex, alpha)
  if alpha and alpha <= 0 then
    return
  end

  setColorHex(hex, alpha)

  local rect = love.graphics.rectangle

  for _, pt in ipairs(points) do
    rect("fill", pt[1], pt[2], 1, 1)
  end
end

local function drawPixel(x, y, hex, alpha)
  if alpha <= 0 then
    return
  end

  setColorHex(hex, alpha)
  love.graphics.rectangle("fill", x, y, 1, 1)
end

local function smoothstep(t)
  t = max(0, min(1, t))

  return t * t * (3 - 2 * t)
end

local function hash2(x, y)
  local v = sin(x * 12.9898 + (y or 0) * 78.233) * 43758.5453

  return v - floor(v)
end

local glowImg = nil

local function glowImage()
  if glowImg then
    return glowImg
  end

  local size = 64
  local data = love.image.newImageData(size, size)

  data:mapPixel(function(x, y)
    local nx = (x + 0.5) / size * 2 - 1
    local ny = (y + 0.5) / size * 2 - 1
    local f = max(0, 1 - math.sqrt(nx * nx + ny * ny))

    return 1, 1, 1, f * f * (3 - 2 * f)
  end)

  glowImg = love.graphics.newImage(data)
  glowImg:setFilter("linear", "linear")

  return glowImg
end

local function drawShimmer(frame, t)
  local pos = t / 2.6 % 1 * (frame.w + frame.h + 32) - 16

  for _, pt in ipairs(frame.body) do
    local d = math.abs(pt[1] + pt[2] - pos)

    if d < 2.5 then
      love.graphics.setColor(1, 1, 0.86, 0.42 * (1 - d / 2.5))
      love.graphics.rectangle("fill", pt[1], pt[2], 1, 1)
    end
  end
end

local AURA = {
  deep = {
    "1a1428",
    "3a2c5a",
    "8a74c0",
    "smoke"
  },
  blood = {
    "3a0610",
    "9b1d2d",
    "f08890",
    "drip"
  },
  frost = {
    "1e3448",
    "6c9cc0",
    "f0fcff",
    "fall"
  },
  ash = {
    "2e0e06",
    "c8642a",
    "f8c070",
    "rise"
  },
  venom = {
    "0c1f10",
    "3f8a3a",
    "b8f070",
    "bubble"
  },
  royal = {
    "6a4500",
    "e09128",
    "fff688",
    "shaft"
  },
  shadow = {
    "14101e",
    "58457a",
    "b0a0d8",
    "smoke"
  },
  sand = {
    "3a240e",
    "d0a050",
    "f4dc98",
    "drift"
  }
}

local LADDERS = {
  armored = {
    {},
    {
      sweep = true
    },
    {
      gems = 4
    },
    {
      filter = true
    },
    {
      motes = true
    },
    {
      big = true
    },
    {
      gold = true,
      gems = 6
    }
  },
  caster = {
    {},
    {
      gems = 3,
      gemGlow = true
    },
    {
      motes = true
    },
    {
      sweep = true
    },
    {
      filter = true
    },
    {
      big = true
    },
    {
      gold = true,
      gems = 5
    }
  },
  beast = {
    {},
    {
      eyes = true
    },
    {
      filter = true
    },
    {
      sweep = true
    },
    {
      big = true
    },
    {
      phantom = true
    },
    {
      gold = true
    }
  },
  aberration = {
    {},
    {
      filter = true
    },
    {
      gems = 4,
      eyes = true
    },
    {
      motes = true
    },
    {
      sweep = true
    },
    {
      big = true
    },
    {
      gold = true,
      gems = 6
    }
  },
  dragon = {
    {},
    {
      filter = true
    },
    {
      motes = true
    },
    {
      eyes = true
    },
    {
      phantom = true
    },
    {
      sweep = true
    },
    {
      gold = true,
      big = true
    }
  }
}

-- Merges the first `step` entries of a boss ladder into one flag set.
local function mergeLadder(ladder, step)
  local merged = {}

  for i = 1, min(#ladder, step) do
    for k, v in pairs(ladder[i]) do
      merged[k] = v
    end
  end

  return merged
end

-- One aura particle: returns x, y, alpha for mode/seed/phase in a frame.
local function auraParticle(mode, seed, phase, frame, scale)
  local speed = mode == "drift" and 2.4 or mode == "shaft" and 1.6 or 2
  local frac = (phase / speed + hash2(seed, 3)) % 1
  local cycle = floor(phase / speed + hash2(seed, 3))
  local rand = hash2(seed, cycle + 1)
  local w = frame.right - frame.left + 1
  local h = frame.bottom - frame.top + 1
  local envelope = sin(frac * pi)

  if mode == "rise" or mode == "smoke" then
    return frame.left + w * (0.15 + 0.7 * rand) + sin(frac * 4 + seed) * 1.5, frame.top + h * 0.55 - frac * (h * 0.5 + 5 * scale), envelope * 0.9
  elseif mode == "fall" then
    return frame.left - 3 + (w + 6) * rand + sin(frac * 5 + seed) * 2, frame.top - 7 + frac * (h + 7), envelope * 0.95
  elseif mode == "drip" then
    return frame.left + w * (0.2 + 0.6 * rand), frame.top + h * 0.45 + smoothstep(frac) * h * 0.55, envelope * 0.85
  elseif mode == "bubble" then
    return frame.left + w * (0.1 + 0.8 * rand) + sin(frac * 6 + seed), frame.bottom - 2 - frac * h * 0.6, envelope * 0.85
  elseif mode == "shaft" then
    return frame.left + w * (0.1 + 0.8 * rand), frame.top + h * 0.6 - frac * h * 0.7, envelope * 0.8
  end

  return frame.right + 6 - frac * (w + 12), frame.bottom - 3 - h * 0.5 * rand + sin(frac * 6 + seed), envelope * 0.8
end

local function drawAuraParticles(frame, tribe, t, scale, count)
  local aura = AURA[tribe]

  for i = 1, count do
    local x, y, alpha = auraParticle(aura[4], i, t, frame, scale)

    y = floor(y)
    x = floor(x)
    setColorHex(aura[3], alpha)

    if aura[4] ~= "shaft" then
      love.graphics.rectangle("fill", x, y, 1, 1)
    else
      love.graphics.rectangle("fill", x, y, 1, 3)
    end
  end
end

-- Rising light motes over the frame's inner columns, plus the aura
-- particle layer at higher boss steps.
local function drawAuraLayer(frame, tribe, t, step)
  local aura = AURA[tribe]

  if step >= 3 then
    drawPixels(frame.outer, aura[1], 0.9)
  end

  drawPixels(frame.inner, aura[2], 1)

  local count = step >= 3 and 6 or 3
  local width = frame.right - frame.left

  for i = 1, count do
    local colX = floor(frame.left + width * (i - 0.5) / count + 0.5)
    local topY = frame.tops[colX]

    if topY then
      local len = step >= 3 and 4 or 2
      local total = len + floor((0.5 + 0.5 * sin(t * 2.6 + i * 1.9)) * (step >= 3 and 4 or 3) + 0.5)

      for j = 1, total do
        local frac = j / total
        local px = colX + floor(sin(t * 1.8 + i + j * 0.5) * frac * 1.4 + 0.5)
        local py = topY - j

        drawPixel(px, py, frac < 0.45 and aura[2] or frac < 0.8 and aura[3] or aura[2], frac > 0.8 and 0.7 or 1)
      end
    end
  end

  if step >= 3 then
    drawAuraParticles(frame, tribe, t, step, 8)
  end
end

local function pulse(t)
  if t < 0.35 then
    return smoothstep(t / 0.35)
  end

  if t < 0.6 then
    return 1
  end

  if t < 1.2 then
    return 1 - smoothstep((t - 0.6) / 0.6)
  end

  return 0
end

local function drawSparkles(frame, points, tribe, t, count)
  if #points == 0 then
    return
  end

  local aura = AURA[tribe]

  for i = 1, count do
    local phase = t + i * 1.9 / count
    local cyc = floor(phase / 1.9)
    local env = pulse(phase % 1.9)

    if env > 0 then
      local pt = points[floor(hash2(i * 7 + cyc, 13) * #points) + 1]
      local size = env > 0.85 and 3 or env > 0.5 and 2 or 1

      for _, off in ipairs({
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
        for d = 1, size do
          drawPixel(pt[1] + off[1] * d, pt[2] + off[2] * d, aura[3], (d == 1 and 0.95 or d == 2 and 0.6 or 0.35) * env)
        end
      end

      drawPixel(pt[1], pt[2], "ffffff", 0.55 * env)
    end
  end
end

local function drawGlowPoints(frame, points, tribe, t)
  if #points == 0 then
    return
  end

  local colour = tribeGear[tribe].eye or AURA[tribe][3]
  local glow = glowImage()

  setColorHex(colour, 0.45 * (0.8 + 0.2 * sin(t * pi * 2 / 2.4)))

  for _, pt in ipairs(points) do
    love.graphics.draw(glow, pt[1] + 0.5, pt[2] + 0.5, 0, 0.09375, 0.09375, 32, 32)
  end

  drawPixels(points, colour, 1)
end

-- Generates (and caches on the frame) wandering vein/crack polylines
-- over the upper body of the frame.
local function veinsOrCracks(frame, isVeins, count, seed)
  local cacheKeyName = isVeins and "_veins" or "_cracks"

  if frame[cacheKeyName] then
    return frame[cacheKeyName]
  end

  local upper = {}

  for _, pt in ipairs(frame.body) do
    if pt[2] < frame.top + (frame.bottom - frame.top) * 0.6 then
      upper[#upper + 1] = pt
    end
  end

  local lines = {}

  for i = 1, count do
    if #upper == 0 then
      break
    end

    local start = upper[floor(hash2(i, seed) * #upper) + 1]
    local line = {
      {
        start[1],
        start[2]
      }
    }
    local cx, cy = start[1], start[2]

    for stepI = 1, 9 do
      local dx = floor(hash2(i * 31 + stepI, seed + 1) * 3) - 1
      local dy = (isVeins and 1 or hash2(i * 17 + stepI, seed + 2) < 0.6 and 1 or 0)

      if dy == 0 and dx == 0 then
        dx = 1
      end

      if not frame.solid[(cx + dx) .. "," .. (cy + dy)] then
        break
      end

      cx, cy = cx + dx, cy + dy
      line[#line + 1] = {
        cx,
        cy
      }
    end

    lines[#lines + 1] = line
  end

  frame[cacheKeyName] = lines

  return lines
end

local goldHexes = {
  "fff688",
  "e09128",
  "9f5f00"
}

local function drawGoldTrim(frame, t)
  local range = max(1, frame.bottom - frame.top + 2)

  for _, pt in ipairs(frame.outer) do
    local frac = (pt[2] - frame.top + 1) / range

    drawPixel(pt[1], pt[2], goldHexes[frac < 0.34 and 1 or frac < 0.7 and 2 or 3], 1)
  end

  local pos = t / 2.4 % 1 * (frame.right + frame.bottom + 30) - 12

  for _, pt in ipairs(frame.outer) do
    local d = math.abs(pt[1] + pt[2] - pos)

    if d < 2 then
      drawPixel(pt[1], pt[2], "ffffff", 0.55 * (1 - d / 2))
    end
  end
end

-- Light-sweep band configuration for the boss sweep effect.
local sweepCfg = {
  nx = 0.8776,
  width = 0.4,
  peak = 0.45,
  dur = 0.6,
  period = 3.4,
  ny = -0.4794,
  tint = {
    1,
    0.97,
    0.86
  }
}

local bandShaderCache = nil

local function bandShader()
  if bandShaderCache == nil then
    local ok, shader = pcall(love.graphics.newShader, [[
      extern vec4 u_frameUV;
      extern vec2 u_size;
      extern vec4 u_band;
      extern vec2 u_normal;
      extern vec3 u_tint;
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        vec4 base = Texel(tex, tc);
        if (base.a <= 0.001) return vec4(0.0);
        vec2 tcL = clamp((tc - u_frameUV.xy) / u_frameUV.zw, 0.0, 0.9999);
        vec2 p = floor(tcL * u_size) + 0.5;
        float d = dot(p - u_band.xy, u_normal);
        if (abs(d) > u_band.z) return vec4(0.0);
        if (max(base.r, max(base.g, base.b)) < 0.2) return vec4(0.0);
        return vec4(u_tint, u_band.w * base.a * color.a);
      }
    ]])

    bandShaderCache = ok and shader or false
  end

  return bandShaderCache or nil
end

local alphaShaderCache = nil

local function alphaShader()
  if alphaShaderCache == nil then
    local ok, shader = pcall(love.graphics.newShader, [[
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        return vec4(color.rgb, color.a * Texel(tex, tc).a);
      }
    ]])

    alphaShaderCache = ok and shader or false
  end

  return alphaShaderCache or nil
end

local function bossKind(skinOrKind)
  local part = partFor(skinOrKind)

  return part and part.boss or "beast"
end

local function tribeOfUnit(unit)
  if type(unit.endlessTribes) == "table" and unit.endlessTribes[1] then
    return unit.endlessTribes[1]
  end

  return module.tribesAt(unit.endlessDepth or 1) or "deep"
end

module.AURA = AURA
module.LADDERS = LADDERS

-- Assigned at the end of this file; drawPost captures them as upvalues.
local RING = nil
local FILTER = nil

function module.drawPre(unit, image, quad, tx, ty, rot, sx, sy, ox, oy)
  if not unit or not unit.endlessBoss or not unit.endlessBoss.step or unit.endlessBoss.step < 1 or not image or not quad then
    return
  end

  local boss = unit.endlessBoss

  if not mergeLadder(LADDERS[bossKind(unit.skin or unit.kind)] or LADDERS.beast, boss.step).phantom then
    return
  end

  local frame = module.frameOf(unit.skin or unit.kind, quad)
  local shader = alphaShader()

  if not frame or not shader then
    return
  end

  local phase = (love.timer.getTime() + (tonumber(unit.x) or 0) * 0.01) % 6
  local env = phase < 0.8 and pulse(phase / 0.8) or phase < 2.4 and 1 or phase < 3.4 and 1 - pulse((phase - 2.4) / 1) or 0

  if env <= 0 then
    return
  end

  local aura = AURA[tribeOfUnit(unit)]
  local g = love.graphics

  g.push("all")
  g.translate(tx, ty)
  g.rotate(rot or 0)
  g.scale(sx or 1, sy or 1)
  g.translate(-(ox or 0), -(oy or 0))

  local cx = (frame.left + frame.right + 1) / 2
  local cy = frame.bottom + 1

  g.translate(cx, cy)
  g.scale(1.25, 1.25)
  g.translate(-cx, -cy)
  g.setShader(shader)

  local r, gg, b = hexToRgbNorm(aura[3])

  g.setColor(r, gg, b, 0.5 * env)

  local centre = {
    0,
    1
  }

  for _, off in ipairs({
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
    centre
  }) do
    g.draw(image, quad, off[1], off[2])
  end

  local r2, g2, b2 = hexToRgbNorm(aura[1])

  g.setColor(r2, g2, b2, 0.62 * env)
  g.draw(image, quad, 0, 0)
  g.pop()
end

function module.drawPost(unit, image, quad, tx, ty, rot, sx, sy, ox, oy)
  if not unit or (not unit.endlessElite and not unit.endlessBoss) or not image or not quad then
    return
  end

  if unit.dying then
    return
  end

  local frame = module.frameOf(unit.skin or unit.kind, quad)

  if not frame then
    return
  end

  local t = love.timer.getTime() + (tonumber(unit.x) or 0) * 0.01
  local g = love.graphics

  g.push("all")
  g.setShader()
  g.translate(tx, ty)
  g.rotate(rot or 0)
  g.scale(sx or 1, sy or 1)
  g.translate(-(ox or 0), -(oy or 0))

  if not unit.endlessBoss then
    local elite = unit.endlessElite
    local first, second = nil

    for _, kindName in ipairs(elite.kinds or {}) do
      local kd = KIND[kindName]

      if kd and kd.ring then
        if not first then
          first = kd
        else
          second = second or kd
        end
      end
    end

    if first then
      RING[first.ring](frame, colorLadders[first.color], t)
    end

    if second then
      drawPixels(frame.outer, colorLadders[second.color][2], 1)
    end

    if elite.set and elite.set.gilt then
      drawGoldTrim(frame, t)
    end
  elseif (unit.endlessBoss.step or 0) >= 1 then
    local boss = unit.endlessBoss
    local tribe = tribeOfUnit(unit)
    local set = mergeLadder(LADDERS[bossKind(unit.skin or unit.kind)] or LADDERS.beast, boss.step)
    local count = set.big and 3 or 1

    if set.filter and FILTER[tribe] then
      FILTER[tribe](frame, AURA[tribe], t)
    end

    local shader = nil

    if set.sweep and t % sweepCfg.period < sweepCfg.dur then
      shader = bandShader()
    end

    if shader then
      local sign = (sx or 1) < 0 and -1 or 1
      local imgW, imgH = image:getDimensions()
      local vx, vy, vw, vh = quad:getViewport()
      local frac = (t % sweepCfg.period) / sweepCfg.dur
      local half = max(6, floor((frame.right - frame.left + 1) * sweepCfg.width + 0.5))
      local x0 = frame.left - half
      local x1 = frame.right + 1 + half

      if sign < 0 then
        x0, x1 = x1, x0
      end

      shader:send("u_frameUV", {
        vx / imgW,
        vy / imgH,
        vw / imgW,
        vh / imgH
      })
      shader:send("u_size", {
        vw,
        vh
      })
      shader:send("u_band", {
        x0 + (x1 - x0) * frac,
        (frame.top + frame.bottom + 1) / 2,
        half / 2,
        sweepCfg.peak * (1 - math.abs(frac - 0.5) * 2)
      })
      shader:send("u_normal", {
        sweepCfg.nx * sign,
        sweepCfg.ny
      })
      shader:send("u_tint", sweepCfg.tint)
      g.setShader(shader)
      g.setColor(1, 1, 1, 1)
      g.draw(image, quad, 0, 0)
      g.setShader()
    end

    drawAuraLayer(frame, tribe, t, count)

    if set.gold then
      drawGoldTrim(frame, t)
    end

    if set.gemGlow then
      drawGlowPoints(frame, frame.gems, tribe, t)
    end

    if set.eyes then
      drawGlowPoints(frame, frame.eyes, tribe, t)
    end

    if set.gems then
      drawSparkles(frame, frame.gems, tribe, t, set.gems)
    end

    if set.motes and count < 3 then
      drawAuraParticles(frame, tribe, t, 1, 5)
    end
  end

  g.pop()
end

function module.portraitScale(base, scale)
  if math.abs((tonumber(scale) or 1) - 1) < 0.001 then
    return base
  end

  local density = max(1, tonumber(rawget(_G, "__slotGameplayCanvasDensity")) or 1)
  local scaled = floor(base * density * scale + 0.5)

  if scale > 1 then
    scaled = max(scaled, floor(base * density + 0.5) + 1)
  end

  if scale < 1 then
    scaled = min(scaled, floor(base * density + 0.5) - 1)
  end

  return max(1, scaled) / density
end

function module.ringReach(unit)
  local reach = 0

  for _, kindName in ipairs(unit and unit.elite and unit.elite.kinds or {}) do
    local kd = KIND[kindName]

    if kd and kd.ring then
      reach = max(reach, (kd.ring == "double" or kd.ring == "crest") and 2 or 1)
    end
  end

  return reach
end

function module.ringShadowTexels(unit)
  local reach = module.ringReach(unit)

  if reach <= 0 then
    return 0, 0
  end

  return 2 * reach + 2, reach
end

function module.drawRingShadow(unit, size, scale, x, y, alpha, shadowDef)
  if type(unit) ~= "table" or not unit.endlessElite or unit.endlessElite.boss or not size or not scale or scale <= 0 then
    return false
  end

  local elite = unit.endlessElite
  local texW, texH = module.ringShadowTexels({
    elite = elite
  })

  if texW <= 0 then
    return false
  end

  local ok, w, h = pcall(rawget(_G, "__slotUnitShadowSize"), size, shadowDef)

  if not ok or not w or not h then
    return false
  end

  require("src.ui.widgets").shadow.draw(x + (tonumber(size.shadowOffsetXPx) or 0) * scale, y + (shadowDef and shadowDef.yOffsetPx or 0) + (tonumber(size.shadowOffsetYPx) or 0) * scale + texH * scale, w + texW, h, scale, (unit.dying and (shadowDef and shadowDef.dyingStrength or shadowDef and shadowDef.strength) or shadowDef and shadowDef.strength or 0.9) * (alpha or 1), nil, size.shadowPower or shadowDef and shadowDef.powerDefault or 2)

  return true
end

function module.portraitFit(base, scale, frame, box, unit, pad)
  local fitted = module.portraitScale(base, scale)

  if not frame or not box or not frame.h or not frame.w then
    return fitted
  end

  local density = max(1, tonumber(rawget(_G, "__slotGameplayCanvasDensity")) or 1)

  return max(1, floor(min(fitted, (box.h - (pad or 8)) / (frame.h + (unit and unit.boss and 7 or module.ringReach(unit) * 2 + 1)), box.w / frame.w) * density + 1e-06)) / density
end

function module.drawPortrait(look, skin, image, quad, tx, ty, scale)
  if not look or not skin or not image or not quad then
    return
  end

  local unit = {
    x = 0,
    skin = skin,
    kind = skin,
    endlessDepth = look.depth or 1
  }

  if look.boss then
    unit.endlessBoss = {
      step = look.boss.step or 1
    }
  end

  if look.elite then
    unit.endlessElite = look.elite
  end

  module.drawPost(unit, image, quad, tx, ty, 0, scale, scale, 0, 0)
end

function module.warm()
  bandShader()
  alphaShader()
  glowImage()
end

-- ---------------------------------------------------------------------------
-- Heat / overtime effects (damage-number heat gradient and the overtime
-- vignette + multiplier label drawn over the battlefield).

local function hexToRgbArray(hex)
  return {
    tonumber(hex:sub(1, 2), 16) / 255,
    tonumber(hex:sub(3, 4), 16) / 255,
    tonumber(hex:sub(5, 6), 16) / 255
  }
end

local heatShaderCache = nil

local function heatShader()
  if heatShaderCache == nil then
    local ok, shader = pcall(love.graphics.newShader, [[
      extern float top;
      extern float px;
      extern float rows;
      extern float t;
      extern float k;
      extern float lowK;
      extern vec3 hot;
      extern vec3 base;
      vec4 effect(vec4 col, Image tex, vec2 tc, vec2 sc) {
        vec4 g = Texel(tex, tc);
        float r = floor((sc.y - top) / px);
        float c = floor(sc.x / px);
        float v = clamp(r / max(1.0, rows - 1.0), 0.0, 1.0);
        float wave = 0.5 + 0.5 * sin(t * 2.2 + c * 1.7 + r * 0.9);
        vec3 rgb = mix(base, hot, k * (1.0 - v) * (0.35 + 0.45 * wave));
        rgb = mix(rgb, base * lowK, k * v);
        float l = (g.r + g.g + g.b) / 3.0;
        return vec4(mix(g.rgb, rgb, l), g.a * col.a);
      }
    ]])

    heatShaderCache = ok and shader or false
  end

  return heatShaderCache or nil
end

local glyphCache = setmetatable({}, {
  __mode = "k"
})

-- Measures the ink rows of a text string in a font by rendering it once
-- to a canvas; returns (top ink row, ink row count), cached per font/text.
local function glyphBounds(font, text)
  if not glyphCache[font] then
    glyphCache[font] = {}
  end

  local cache = glyphCache[font]

  if cache[text] then
    return cache[text][1], cache[text][2]
  end

  local top = 0
  local rows = max(1, font:getHeight())
  local g = love.graphics

  pcall(function()
    local h = max(1, font:getHeight())
    local w = max(1, font:getWidth(text))
    local canvas = g.newCanvas(w, h)

    g.push("all")
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.setShader()
    g.setFont(font)
    g.setColor(1, 1, 1, 1)
    g.print(text, 0, 0)
    g.pop()

    local data = canvas:newImageData()
    local firstRow, lastRow = nil

    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local r, gg, b, a = data:getPixel(x, y)

        if a > 0.5 and r + gg + b > 1.5 then
          firstRow = firstRow or y
          lastRow = y

          break
        end
      end
    end

    canvas:release()

    if firstRow then
      rows = lastRow - firstRow + 1
      top = firstRow
    end
  end)

  cache[text] = {
    top,
    rows
  }

  return top, rows
end

local function rgbOf255(r, g, b)
  return {
    r / 255,
    g / 255,
    b / 255
  }
end

local PAPER_PATH = "src/sprites/background/mainbackground/mainbackgroundpaperfront.png"

local function clampVal(v, lo, hi)
  if v < lo then
    return lo
  elseif hi < v then
    return hi
  end

  return v
end

local function smooth01(v)
  v = clampVal(v, 0, 1)

  return v * v * (3 - 2 * v)
end

local paperDataCache = nil

local function paperData()
  if paperDataCache == nil then
    local ok, data = pcall(love.image.newImageData, PAPER_PATH)

    paperDataCache = ok and data or false
  end

  return paperDataCache or nil
end

local overtime = nil

-- True when the paper texture has ink at battlefield position (x, y).
local function paperInk(x, y)
  local data = paperData()

  if not data then
    return nil
  end

  local px = floor(x * data:getWidth() / 640)
  local py = floor(y * data:getHeight() / 360)

  if px < 0 or py < 0 or data:getWidth() <= px or data:getHeight() <= py then
    return nil
  end

  local r, g, b, a = data:getPixel(px, py)

  return a > 0.5 and math.abs(r - overtime.INK[1]) < 0.01 and math.abs(g - overtime.INK[2]) < 0.01 and math.abs(b - overtime.INK[3]) < 0.01
end

local heat

heat = {
  STOPS = {
    hexToRgbArray("ffffff"),
    hexToRgbArray("ffe39a"),
    hexToRgbArray("ffb15c"),
    hexToRgbArray("ff7a45"),
    hexToRgbArray("ff5e6c"),
    hexToRgbArray("d65cf0")
  },
  FLOOR = 0.85,
  heat = function(value)
    return max(0, min(5, math.log(max(1, tonumber(value) or 1)) / math.log(2)))
  end,
  colour = function(value)
    local h = heat.heat(value)
    local i = min(#heat.STOPS - 1, floor(h) + 1)
    local f = max(0, min(1, h - (i - 1)))
    local a = heat.STOPS[i]
    local b = heat.STOPS[i + 1]

    return {
      a[1] + (b[1] - a[1]) * f,
      a[2] + (b[2] - a[2]) * f,
      a[3] + (b[3] - a[3]) * f
    }
  end,
  strength = function(value)
    return max(0, min(1, (heat.heat(value) - 0.8) / 3))
  end,
  draw = function(text, x, y, scale, value, t, alpha)
    local g = love.graphics

    scale = scale or 1
    alpha = alpha or 1

    local colour = heat.colour(value)
    local strength = heat.strength(value)
    local shader = strength > 0 and heatShader()

    if not shader then
      g.setColor(colour[1], colour[2], colour[3], alpha)
      g.print(text, x, y, 0, scale, scale)

      return
    end

    local top, rows = glyphBounds(g.getFont(), text)
    local _, topY = g.transformPoint(x, y + top * scale)
    local _, botY = g.transformPoint(x, y + (top + 1) * scale)

    shader:send("top", topY)
    shader:send("px", max(1, botY - topY))
    shader:send("rows", rows)
    shader:send("t", t or 0)
    shader:send("k", strength)
    shader:send("lowK", heat.FLOOR)
    shader:send("hot", {
      min(1, colour[1] * 0.6 + 0.4),
      min(1, colour[2] * 0.6 + 0.37),
      min(1, colour[3] * 0.6 + 0.22)
    })
    shader:send("base", colour)

    local prevShader = g.getShader()

    g.setShader(shader)
    g.setColor(1, 1, 1, alpha)
    g.print(text, x, y, 0, scale, scale)
    g.setShader(prevShader)
  end
}

local maskCache = nil

overtime = {
  RADIUS = 58,
  BREATH = 3.2,
  ONSET = 2.5,
  LABEL_SHRINK = 0.75,
  LABEL_SCALE = 2,
  LABEL_Y = 77,
  RING = {
    {
      0,
      -1
    },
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
      1
    }
  },
  CRIMSON = rgbOf255(163, 42, 68),
  EMBER = rgbOf255(224, 96, 58),
  PALE = rgbOf255(255, 241, 184),
  GOLD = rgbOf255(255, 207, 58),
  INK = rgbOf255(46, 34, 47),
  mix = function(a, b, f)
    return {
      a[1] + (b[1] - a[1]) * f,
      a[2] + (b[2] - a[2]) * f,
      a[3] + (b[3] - a[3]) * f
    }
  end,
  mask = function(rect)
    local fx = floor(rect.x + 0.5)
    local fy = floor(rect.y + 0.5)
    local w = max(1, floor(rect.w + 0.5))
    local h = max(1, floor(rect.h + 0.5))
    local key = fx .. "," .. fy .. "," .. w .. "," .. h

    if maskCache and maskCache.key == key then
      return maskCache.image, maskCache.data
    end

    local radius = overtime.RADIUS
    local data = love.image.newImageData(w, h)
    local paper = paperData()

    data:mapPixel(function(x, y)
      if (paper and paperInk(fx + x, fy + y) == false) or (x < 20 and y < 20) then
        return 1, 1, 1, 0
      end

      local dx = min(x, w - 1 - x)
      local dy = min(y, h - 1 - y)

      return 1, 1, 1, max(clampVal(1 - min(dx, dy) / radius, 0, 1) ^ 1.7, clampVal(1 - math.sqrt(dx * dx + dy * dy) / (radius * 1.6), 0, 1) ^ 1.4)
    end)

    local image = love.graphics.newImage(data)

    image:setFilter("nearest", "nearest")

    maskCache = {
      key = key,
      image = image,
      data = data
    }

    return image, data
  end,
  multiplierText = function(mul, font)
    local mark = font and font.hasGlyphs and font:hasGlyphs("×") and "×" or "x"

    if mul < 10 then
      return mark .. string.format("%.1f", mul)
    end

    if mul < 1000 then
      return mark .. tostring(floor(mul + 0.5))
    end

    return mark .. "999+"
  end,
  density = function()
    local g = love.graphics
    local scale = math.abs(g.transformPoint(0, 0) - g.transformPoint(1, 0))
    local canvas = g.getCanvas()

    return max(0.01, scale * (canvas and canvas.getDPIScale and canvas:getDPIScale() or g.getDPIScale()))
  end,
  labelScale = function(d)
    d = max(0.01, tonumber(d) or 1)

    local snap = require("src.game.unit_abilities").shrink_imprint.snapVisualScale(overtime.LABEL_SHRINK, overtime.LABEL_SCALE, d)
    local scaled = overtime.LABEL_SCALE * d * snap

    if snap < 1 and math.abs(scaled - floor(scaled + 0.5)) <= 0.001 then
      return overtime.LABEL_SCALE * snap
    end

    return overtime.LABEL_SCALE
  end,
  state = function(state)
    local ot = require("src.game.combat").overtime

    if not state or not ot.active(state) then
      if state then
        state._overtimeLookT0 = nil
      end

      return 0, 0, 0, 1
    end

    local now = require("src.game.combat").battle_speed.x1Now(state)

    state._overtimeLookT0 = state._overtimeLookT0 or now

    local mul = ot.damageMul(state)
    local judgement = state.judgement

    return smooth01((now - state._overtimeLookT0) / overtime.ONSET), clampVal(math.log(mul) / math.log(30), 0, 1), judgement and clampVal(tonumber(judgement.strength) or judgement.active and 1 or 0, 0, 1) or 0, mul, now
  end,
  draw = function(view, rect, state)
    if not rect or not state then
      return
    end

    local onset, heat01, judge01, mul, now = overtime.state(state)

    if onset <= 0 then
      return
    end

    local g = love.graphics

    g.push("all")

    local maskImg = overtime.mask(rect)
    local colour = overtime.mix(overtime.mix(overtime.EMBER, overtime.CRIMSON, heat01), overtime.mix(overtime.GOLD, overtime.PALE, heat01 * 0.5), judge01)
    local breath = 1 + 0.12 * sin(2 * pi * now / overtime.BREATH)

    g.setColor(colour[1], colour[2], colour[3], onset * (0.28 + 0.27 * heat01) * (1 - 0.35 * judge01) * breath)
    g.draw(maskImg, floor(rect.x + 0.5), floor(rect.y + 0.5))
    g.setBlendMode("add")
    g.setColor(colour[1], colour[2], colour[3], onset * (0.16 + 0.2 * heat01 + 0.12 * judge01) * breath)
    g.draw(maskImg, floor(rect.x + 0.5), floor(rect.y + 0.5))
    g.setBlendMode("alpha")

    local font = view and view.font or g.getFont()
    local density = overtime.density()
    local lscale = overtime.labelScale(density)

    g.setFont(font)

    local text = require("src.data.language").getText("endless_overtime_label", _G.currentGameLang or "ko") .. " " .. overtime.multiplierText(mul, font)
    local tx = floor((rect.x + (rect.w - font:getWidth(text) * lscale) / 2) * density + 0.5) / density
    local ty = floor((rect.y + overtime.LABEL_Y - font:getHeight() * lscale / 2) * density + 0.5) / density

    g.setColor(overtime.INK[1], overtime.INK[2], overtime.INK[3], onset)

    for _, off in ipairs(overtime.RING) do
      g.print(text, tx + off[1] * lscale, ty + off[2] * lscale, 0, lscale, lscale)
    end

    heat.draw(text, tx, ty, lscale, mul, now, onset)
    g.pop()
  end
}

module.heat = heat
module.overtime = overtime
module.COLOR = colorLadders

RING = {
  solid = function(frame, palette)
    drawPixels(frame.inner, palette[1], 1)
  end,
  double = function(frame, palette)
    local r, g, b = hexToRgbNorm(palette[3])

    love.graphics.setColor(r * 0.6, g * 0.6, b * 0.6, 0.95)

    local rect = love.graphics.rectangle

    for _, pt in ipairs(frame.outer) do
      rect("fill", pt[1], pt[2], 1, 1)
    end

    drawPixels(frame.inner, palette[1], 1)
  end,
  lit = function(frame, palette, t)
    local range = max(1, frame.bottom - frame.top)

    for _, pt in ipairs(frame.inner) do
      local frac = (pt[2] - frame.top) / range

      drawPixel(pt[1], pt[2], palette[frac < 0.34 and 1 or frac < 0.7 and 2 or 3], 1)
    end

    local pos = t / 2.4 % 1 * (frame.w + frame.h + 20) - 10

    for _, pt in ipairs(frame.inner) do
      local d = math.abs(pt[1] + pt[2] - pos)

      if d < 2 then
        drawPixel(pt[1], pt[2], "ffffff", 0.55 * (1 - d / 2))
      end
    end
  end,
  crest = function(frame, palette, t)
    local r, g, b = hexToRgbNorm(palette[3])

    love.graphics.setColor(r * 0.6, g * 0.6, b * 0.6, 0.95)

    for _, pt in ipairs(frame.outer) do
      love.graphics.rectangle("fill", pt[1], pt[2], 1, 1)
    end

    RING.lit(frame, palette, t)
  end,
  wisp = function(frame, palette, t)
    drawPixels(frame.inner, palette[2], 0.95)

    local upper = {}

    for _, pt in ipairs(frame.inner) do
      if pt[2] < frame.top + (frame.bottom - frame.top) * 0.45 then
        upper[#upper + 1] = pt
      end
    end

    if #upper == 0 then
      return
    end

    for i = 1, 6 do
      local cycle = 1.4
      local frac = (t + i * 0.23) % cycle / cycle
      local pt = upper[(i * 7 + floor((t + i * 0.23) / cycle) * 5) % #upper + 1]

      drawPixel(pt[1] + floor(sin(frac * 3.1 + i) * 1.2 + 0.5), pt[2] - floor(frac * 9 + 0.5), palette[1], 0.8 * sin(frac * pi))
    end
  end
}

module.RING = RING

FILTER = {
  frost = function(frame, palette, t)
    for _, pt in ipairs(frame.body) do
      if not frame.solid[pt[1] .. "," .. (pt[2] - 1)] then
        drawPixel(pt[1], pt[2], palette[3], 0.6)
      end
    end

    for _, pt in ipairs(frame.body) do
      local hsh = hash2(pt[1] * 13 + pt[2] * 7, 31)

      if hsh > 0.94 then
        drawPixel(pt[1], pt[2], palette[3], 0.18 + 0.17 * (0.5 + 0.5 * sin(t * 1.1 + hsh * 40)))
      end
    end
  end,
  ash = function(frame, palette, t)
    for i, line in ipairs(veinsOrCracks(frame, false, 4, 5)) do
      for j, pt in ipairs(line) do
        local v = 0.5 + 0.5 * sin(t * 2.2 - j * 0.55 + i)

        drawPixel(pt[1], pt[2], v > 0.6 and palette[3] or palette[2], 0.55 + 0.4 * v)
      end
    end
  end,
  blood = function(frame, palette, t)
    for i, line in ipairs(veinsOrCracks(frame, true, 5, 9)) do
      for j, pt in ipairs(line) do
        local v = 0.5 + 0.5 * sin(t * 1.8 - j * 0.6 + i * 1.3)

        drawPixel(pt[1], pt[2], v > 0.65 and palette[3] or palette[2], 0.5 + 0.35 * v)
      end
    end
  end,
  venom = function(frame, palette, t)
    for _, pt in ipairs(frame.body) do
      local hsh = hash2(pt[1] * 13 + pt[2] * 7, 21)

      if hsh > 0.93 then
        drawPixel(pt[1], pt[2], palette[3], 0.75 * (0.5 + 0.5 * sin(t * 1.4 + hsh * 40)))
      end
    end
  end,
  royal = function(frame, palette, t)
    for _, pt in ipairs(frame.body) do
      if not frame.solid[pt[1] .. "," .. (pt[2] - 1)] then
        drawPixel(pt[1], pt[2], palette[3], 0.45)
      end
    end

    for _, pt in ipairs(frame.body) do
      local hsh = hash2(pt[1] * 13 + pt[2] * 7, 37)

      if hsh > 0.95 then
        drawPixel(pt[1], pt[2], palette[3], 0.55 * (0.5 + 0.5 * sin(t * 1.3 + hsh * 40)))
      end
    end
  end,
  shadow = function(frame, palette, t)
    for _, pt in ipairs(frame.body) do
      local v = sin(pt[1] * 0.35 + t * 0.9) * sin(pt[2] * 0.3 - t * 0.6) + sin((pt[1] + pt[2]) * 0.2 + t * 0.5)

      if v > 0.85 then
        drawPixel(pt[1], pt[2], palette[1], 0.5)
      elseif v > 0.7 then
        drawPixel(pt[1], pt[2], palette[2], 0.3)
      end
    end
  end,
  sand = function(frame, palette, t)
    for _, pt in ipairs(frame.body) do
      if sin(pt[2] * 0.9 + t * 2.4 + sin(pt[1] * 0.4) * 0.8) > 0.8 then
        drawPixel(pt[1], pt[2], palette[3], 0.42)
      end
    end
  end,
  deep = function(frame, palette, t)
    local wave = frame.bottom - (frame.bottom - frame.top) * (0.28 + 0.06 * sin(t * 1.4))

    for _, pt in ipairs(frame.body) do
      local x, y = pt[1], pt[2]

      if not frame.solid[(x - 1) .. "," .. y] or not frame.solid[(x + 1) .. "," .. y] or not frame.solid[x .. "," .. (y - 1)] or not frame.solid[x .. "," .. (y + 1)] then
        drawPixel(x, y, palette[1], 0.5)
      elseif wave <= y then
        drawPixel(x, y, palette[1], 0.22)
      end
    end
  end
}

module.FILTER = FILTER

return module
