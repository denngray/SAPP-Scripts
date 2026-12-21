api_version = "1.12.0.0"

-- By: Ro@dhog (C) Dec 2026 for Halo Combat Evolved and Custom Edition
-- Discord = roadhog11  Github = github.com/denngray

local PROTECTED_IPS = {
    ["192.168.0.1"] = true
}

local PROTECTED_MAX_SLOTS = {
    ["192.168.0.1"] = 6
}

local KICK_MESSAGE = "Duplicate logins are not allowed on this server."
local LOG_TO_CONSOLE = true

local function normalize_ip(raw)
    if raw == nil then
        return ""
    end
    local s = tostring(raw)
    local ip = s:match("^(%d+%.%d+%.%d+%.%d+)")
    return ip or s
end

local function get_player_ip(player_index)
    local ip = get_var(player_index, "$ip")
    if ip ~= nil and ip ~= "" then
        return normalize_ip(ip)
    end
    return ""
end

local function count_active_ip(target_ip, ignore_player)
    local count = 0
    for i = 1, 16 do
        if i ~= ignore_player and player_present(i) then
            if get_player_ip(i) == target_ip then
                count = count + 1
            end
        end
    end
    return count
end

function KickDuplicate(player_index)
    local idx = tonumber(player_index)
    if idx == nil or not player_present(idx) then
        return false
    end

    local ip = get_player_ip(idx)
    if ip == "" then
        return false
    end

    local active_count = count_active_ip(ip, idx)
    if active_count == 0 then
        return false
    end

    if PROTECTED_IPS[ip] then
        local cap = PROTECTED_MAX_SLOTS[ip]
        if cap == nil or active_count < cap then
            return false
        end
    end

    if LOG_TO_CONSOLE then
        cprint(string.format("[DupIP] Kicked player #%d (%s) - duplicate IP", idx, ip), 12)
    end
    execute_command("k " .. idx)
    return false
end

function OnScriptLoad()
    register_callback(cb["EVENT_JOIN"], "OnPlayerJoin")
end

function OnScriptUnload()
    unregister_callback(cb["EVENT_JOIN"], "OnPlayerJoin")
end

function OnPlayerJoin(player_index)
    timer(150, "KickDuplicate", tostring(player_index))
    return true
end
