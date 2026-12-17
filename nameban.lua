-- SAPP Name Ban Script for Halo PC / Custom Edition
-- API Version: 1.10.0.0
-- By: Ro@dhog (C) Dec-2026 Works with Halo Combat Evolved or Custom Edition
-- Discord = roadhog11  Github = github.com/denngray

api_version = "1.10.0.0"

-- Configuration
local BAN_FILE = "sapp\\banned_names.txt"
local MIN_ADMIN_LEVEL = 3       -- Minimum SAPP admin level required to use commands
local PARTIAL_MATCH = false      -- true = blocks names containing the banned word; false = exact match only
local ACTION = "kick"           -- "kick" = kick player only; "ipban" = IP ban player; "ban" = CD-hash ban player
local BAN_TIME = 0              -- Duration in minutes if ACTION is "ipban" or "ban" (0 = permanent)
local KICK_REASON = "Your player name is banned on this server."

-- Internal list
local banned_names = {}

-- Helpers
local function trim(s)
    return s:match("^%s*(.-)%s*$")
end

local function load_bans()
    banned_names = {}
    local file = io.open(BAN_FILE, "r")
    if file then
        for line in file:lines() do
            local clean = trim(line):lower()
            if clean ~= "" and not clean:match("^#") then
                table.insert(banned_names, clean)
            end
        end
        file:close()
    else
        -- Create empty file if it does not exist
        local new_file = io.open(BAN_FILE, "w")
        if new_file then
            new_file:write("# Add one banned name per line (case-insensitive)\n")
            new_file:close()
        end
    end
end

local function save_bans()
    local file = io.open(BAN_FILE, "w")
    if file then
        file:write("# Add one banned name per line (case-insensitive)\n")
        for _, name in ipairs(banned_names) do
            file:write(name .. "\n")
        end
        file:close()
    end
end

local function is_name_banned(player_name)
    local lower_name = player_name:lower()
    for _, banned in ipairs(banned_names) do
        if PARTIAL_MATCH then
            if lower_name:find(banned, 1, true) then
                return true, banned
            end
        else
            if lower_name == banned then
                return true, banned
            end
        end
    end
    return false, nil
end

local function enforce_ban(PlayerIndex)
    local name = get_var(PlayerIndex, "$name")
    local banned, matched = is_name_banned(name)
    if banned then
        cprint("[NameBan] Blocked '" .. name .. "' (matched: '" .. matched .. "')", 12)
        if ACTION == "ipban" then
            execute_command("ipban " .. PlayerIndex .. " " .. BAN_TIME .. " \"" .. KICK_REASON .. "\"")
        elseif ACTION == "ban" then
            execute_command("b " .. PlayerIndex .. " " .. BAN_TIME .. " \"" .. KICK_REASON .. "\"")
        else
            execute_command("k " .. PlayerIndex .. " \"" .. KICK_REASON .. "\"")
        end
    end
end

-- SAPP Callbacks
function OnScriptLoad()
    load_bans()
    register_callback(cb["EVENT_JOIN"], "OnPlayerJoin")
    register_callback(cb["EVENT_COMMAND"], "OnCommand")
end

function OnScriptUnload()
    -- Cleanup handled automatically by SAPP
end

function OnPlayerJoin(PlayerIndex)
    -- Small delay ensures player slot and variables are fully initialized
    timer(100, "DelayedCheck", PlayerIndex)
end

function DelayedCheck(PlayerIndex)
    if player_present(PlayerIndex) then
        enforce_ban(PlayerIndex)
    end
    return false
end

function OnCommand(PlayerIndex, Command, Environment, Password)
    local args = {}
    for word in Command:gmatch("%S+") do
        table.insert(args, word)
    end

    if #args == 0 then return true end
    local cmd = args[1]:lower()

    -- Check permissions (PlayerIndex == 0 is server console)
    local admin_lvl = tonumber(get_var(PlayerIndex, "$lvl")) or -1
    if PlayerIndex ~= 0 and admin_lvl < MIN_ADMIN_LEVEL then
        return true
    end

    -- /nameban <name>
    if cmd == "nameban" then
        if #args < 2 then
            rprint(PlayerIndex, "Usage: /nameban <name>")
            return false
        end
        local target = trim(Command:sub(#args[1] + 2)):lower()
        for _, existing in ipairs(banned_names) do
            if existing == target then
                rprint(PlayerIndex, "'" .. target .. "' is already in the name ban list.")
                return false
            end
        end
        table.insert(banned_names, target)
        save_bans()
        rprint(PlayerIndex, "Added '" .. target .. "' to the name ban list.")

        -- Immediately check online players
        for i = 1, 16 do
            if player_present(i) then
                enforce_ban(i)
            end
        end
        return false

    -- /nameunban <name>
    elseif cmd == "nameunban" then
        if #args < 2 then
            rprint(PlayerIndex, "Usage: /nameunban <name>")
            return false
        end
        local target = trim(Command:sub(#args[1] + 2)):lower()
        for i, existing in ipairs(banned_names) do
            if existing == target then
                table.remove(banned_names, i)
                save_bans()
                rprint(PlayerIndex, "Removed '" .. target .. "' from the name ban list.")
                return false
            end
        end
        rprint(PlayerIndex, "'" .. target .. "' was not found in the name ban list.")
        return false

    -- /namebans
    elseif cmd == "namebans" then
        if #banned_names == 0 then
            rprint(PlayerIndex, "The name ban list is currently empty.")
        else
            rprint(PlayerIndex, "Banned Names (" .. #banned_names .. "): " .. table.concat(banned_names, ", "))
        end
        return false
    end

    return true
end
