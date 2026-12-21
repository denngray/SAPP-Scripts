-- ============================================================
-- team_colors_plus.lua
-- Halo: Combat Evolved - SAPP Lua script
-- Original script by: Chalwk, Custom add ons by: Ro@dhog
-- Discord = roadhog11  Github = github.com/denngray
-- Based on the sig-scan / player-struct color method from
-- Chalwks customteamcolors.lua. Adds:
--   * Custom default colors for the red and blue teams
--   * Per-player color choice in team games (/color)
--   * Admin override (/setcolor)
--
-- IMPORTANT: Do NOT run this together with customteamcolors.lua.
-- Both patch the same instruction. Load only one of them.
--
-- Player commands:
--   /color <name or 0-17>   e.g. /color purple
--   /color list             show color names
--   /color reset            go back to your team's color
--
-- Admin commands (SAPP admin level >= ADMIN_LEVEL):
--   /setcolor <player#> <name or 0-17>
--   /setcolor <player#> reset
--
-- Install: put in <server>/sapp/lua/ and add
--   lua_load team_colors_plus
-- to init.txt (or run it in the server console).
-- ============================================================

api_version = "1.12.0.0"

-- ---------------- CONFIG ----------------
-- Default color for each team (see color list below)
local RED_COLOR  = 2    -- red
local BLUE_COLOR = 3    -- blue

-- Let regular players pick their own color in team games?
local ALLOW_PLAYER_COLORS = true

-- Minimum SAPP admin level for /setcolor
local ADMIN_LEVEL = 1

-- Allow players to pick the same color as the opposing team's default?
-- (If false, players can't choose the *other* team's default color,
-- which helps avoid confusing teammates with enemies.)
local BLOCK_ENEMY_TEAM_COLOR = true
-- ----------------------------------------

-- 0 = white,  1 = black,  2 = red,    3 = blue,   4 = gray,   5 = yellow
-- 6 = green,  7 = pink,   8 = purple, 9 = cyan,  10 = cobalt, 11 = orange
-- 12 = teal, 13 = sage,  14 = brown, 15 = tan,   16 = maroon, 17 = salmon
local COLORS = {
    white = 0, black = 1, red = 2, blue = 3, gray = 4, yellow = 5,
    green = 6, pink = 7, purple = 8, cyan = 9, cobalt = 10, orange = 11,
    teal = 12, sage = 13, brown = 14, tan = 15, maroon = 16, salmon = 17,
}
local COLOR_NAMES = {}
for name, idx in pairs(COLORS) do COLOR_NAMES[idx] = name end

local PLAYER_COLOR_OFFSET = 0x60  -- color index in the player struct

local location_store = 0
local player_colors = {}  -- playerIndex -> color index (0-17)

-- ---------------- load / unload ----------------

function OnScriptLoad()
    location_store = sig_scan("741F8B482085C9750C")
    if location_store == 0 then
        location_store = sig_scan("EB1F8B482085C9750C")
    end
    if location_store == 0 then
        cprint("[team_colors_plus] Failed to find color assignment signature. Script disabled.")
        return
    end

    -- Stop the server from forcing red/blue colors (jz -> jmp)
    safe_write(true)
    write_char(location_store, 235)
    safe_write(false)

    register_callback(cb["EVENT_JOIN"],        "OnJoin")
    register_callback(cb["EVENT_LEAVE"],       "OnLeave")
    register_callback(cb["EVENT_TEAM_SWITCH"], "OnTeamSwitch")
    register_callback(cb["EVENT_PRESPAWN"],    "OnPreSpawn")
    register_callback(cb["EVENT_GAME_START"],  "OnGameStart")
    register_callback(cb["EVENT_COMMAND"],     "OnCommand")

    for i = 1, 16 do ApplyColor(i) end
    cprint("[team_colors_plus] Loaded.")
end

function OnScriptUnload()
    if location_store == 0 then return end
    -- Restore the original instruction (jmp -> jz)
    safe_write(true)
    write_char(location_store, 116)
    safe_write(false)
end

-- ---------------- helpers ----------------

local function is_ffa()
    return get_var(0, "$ffa") == "1"
end

local function team_color(id)
    if get_var(id, "$team") == "red" then
        return RED_COLOR
    end
    return BLUE_COLOR
end

local function enemy_default(id)
    if get_var(id, "$team") == "red" then
        return BLUE_COLOR
    end
    return RED_COLOR
end

function ApplyColor(id)
    id = tonumber(id)
    if not id or not player_present(id) then return end
    if is_ffa() then return end -- FFA uses each player's own color setting

    local player = get_player(id)
    if player == 0 then return end

    local color = player_colors[id] or team_color(id)
    write_word(player + PLAYER_COLOR_OFFSET, color)
end

local function is_admin(id)
    if id == 0 then return true end
    local lvl = tonumber(get_var(id, "$lvl")) or -1
    return lvl >= ADMIN_LEVEL
end

local function msg(id, text)
    if id == 0 then cprint(text) else say(id, text) end
end

local function split(str)
    local t = {}
    for word in string.gmatch(str, "%S+") do t[#t + 1] = word end
    return t
end

local function parse_color(text)
    if not text then return nil end
    local n = tonumber(text)
    if n then
        n = math.floor(n)
        if n >= 0 and n <= 17 then return n end
        return nil
    end
    return COLORS[string.lower(text)]
end

local function color_list()
    local names = {}
    for name in pairs(COLORS) do names[#names + 1] = name end
    table.sort(names)
    return table.concat(names, ", ")
end

local function describe(c)
    return (COLOR_NAMES[c] or tostring(c))
end

-- ---------------- events ----------------

function OnJoin(id)
    id = tonumber(id)
    player_colors[id] = nil
    ApplyColor(id)
end

function OnLeave(id)
    player_colors[tonumber(id)] = nil
end

function OnTeamSwitch(id)
    id = tonumber(id)
    -- A custom color matching the new enemy team's default would now be confusing
    if BLOCK_ENEMY_TEAM_COLOR and player_colors[id] and player_colors[id] == enemy_default(id) then
        player_colors[id] = nil
        msg(id, "Your custom color was reset because of the team switch.")
    end
    ApplyColor(id)
end

function OnPreSpawn(id)
    ApplyColor(id) -- set before the biped is created
end

function OnGameStart()
    for i = 1, 16 do ApplyColor(i) end
end

-- ---------------- commands ----------------

function OnCommand(id, command, environment, password)
    id = tonumber(id)
    local args = split(command)
    local cmd = args[1] and string.lower(args[1]) or ""

    -- ---------- /color ----------
    if cmd == "color" then
        if id == 0 then
            msg(id, "From the console, use: setcolor <player#> <color>")
            return false
        end
        if is_ffa() then
            msg(id, "In free-for-all, set your color in your game's player profile.")
            return false
        end
        if not ALLOW_PLAYER_COLORS and not is_admin(id) then
            msg(id, "Players can't choose colors on this server.")
            return false
        end

        local sub = args[2] and string.lower(args[2]) or ""

        if sub == "" then
            msg(id, "Usage: /color <name or 0-17> | /color list | /color reset")
        elseif sub == "list" then
            msg(id, "Colors: " .. color_list())
        elseif sub == "reset" then
            player_colors[id] = nil
            ApplyColor(id)
            msg(id, "Color reset to your team color. It applies on your next spawn.")
        else
            local c = parse_color(args[2])
            if not c then
                msg(id, "Unknown color. Try /color list")
            elseif BLOCK_ENEMY_TEAM_COLOR and c == enemy_default(id) then
                msg(id, "You can't use the other team's color (" .. describe(c) .. ").")
            else
                player_colors[id] = c
                ApplyColor(id)
                msg(id, "Color set to " .. describe(c) .. ". It applies on your next spawn.")
            end
        end
        return false
    end

    -- ---------- /setcolor (admin) ----------
    if cmd == "setcolor" then
        if not is_admin(id) then
            msg(id, "Admin only.")
            return false
        end

        local target = tonumber(args[2])
        if not target or not player_present(target) then
            msg(id, "Usage: /setcolor <player#> <name or 0-17 | reset>")
            return false
        end

        if args[3] and string.lower(args[3]) == "reset" then
            player_colors[target] = nil
            ApplyColor(target)
            msg(id, get_var(target, "$name") .. "'s color was reset.")
            return false
        end

        local c = parse_color(args[3])
        if not c then
            msg(id, "Invalid color. Presets: " .. color_list())
            return false
        end

        player_colors[target] = c
        ApplyColor(target)
        msg(id, "Set " .. get_var(target, "$name") .. " to " .. describe(c) .. ".")
        if target ~= id then
            msg(target, "An admin changed your color. It applies on your next spawn.")
        end
        return false
    end

    return true
end
