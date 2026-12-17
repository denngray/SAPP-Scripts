api_version = "1.12.0.0"
-- By: Ro@dhog (C) Dec-2026 Works with Halo Combat Evolved or Custom Edition
-- Discord = roadhog11  Github = github.com/denngray
-- Configuration
local CONFIG = {
    max_strikes = 5,            -- Number of friendly-fire hits before kicking
    hit_cooldown = 1.5,         -- Seconds between strikes (prevents 1 shotgun blast/grenade from counting as 8 hits)
    decay_time = 60,            -- Seconds without team shooting before 1 strike is forgiven (set to 0 to disable)
    block_team_damage = false,  -- Set to true if you also want to nullify friendly fire damage
    ignore_admins = true,       -- Exempt admins from being kicked
    min_admin_level = 1,        -- Minimum admin level to be exempt
    kick_reason = "Repeated team shooting"
}

local players = {}

function OnScriptLoad()
    register_callback(cb["EVENT_JOIN"], "OnPlayerJoin")
    register_callback(cb["EVENT_LEAVE"], "OnPlayerLeave")
    register_callback(cb["EVENT_GAME_START"], "OnGameStart")
    register_callback(cb["EVENT_DAMAGE_APPLICATION"], "OnDamageApplication")
end

function OnScriptUnload()
    -- Cleanup handled automatically on unload
end

local function initPlayer(id)
    players[id] = {
        strikes = 0,
        last_hit_time = 0
    }
end

function OnGameStart()
    for i = 1, 16 do
        if player_present(i) then
            initPlayer(i)
        end
    end
end

function OnPlayerJoin(id)
    initPlayer(id)
end

function OnPlayerLeave(id)
    players[id] = nil
end

function OnDamageApplication(victim_id, attacker_id, meta_id, damage, hit_string, backtap)
    -- Ignore environment/fall damage, self-damage, or invalid indices
    if not attacker_id or attacker_id < 1 or attacker_id > 16 then return end
    if victim_id == attacker_id then return end
    if not player_present(victim_id) or not player_present(attacker_id) then return end

    -- Ensure this is a team-based gametype (FFA sets $ffa to "1")
    if get_var(0, "$ffa") == "1" then return end

    -- Check if both players are on the same team
    local victim_team = get_var(victim_id, "$team")
    local attacker_team = get_var(attacker_id, "$team")
    if victim_team ~= attacker_team then return end

    -- Check admin exemption
    if CONFIG.ignore_admins then
        local admin_lvl = tonumber(get_var(attacker_id, "$lvl")) or 0
        if admin_lvl >= CONFIG.min_admin_level then
            return
        end
    end

    if not players[attacker_id] then
        initPlayer(attacker_id)
    end

    local p = players[attacker_id]
    local now = os.clock()

    -- Decay old strikes if enough time has passed since the last offense
    if CONFIG.decay_time > 0 and p.strikes > 0 and (now - p.last_hit_time) >= CONFIG.decay_time then
        local decayed = math.floor((now - p.last_hit_time) / CONFIG.decay_time)
        p.strikes = math.max(0, p.strikes - decayed)
    end

    -- Enforce cooldown so automatic weapons or splash damage don't cause an instant kick
    if (now - p.last_hit_time) >= CONFIG.hit_cooldown then
        p.strikes = p.strikes + 1
        p.last_hit_time = now

        if p.strikes >= CONFIG.max_strikes then
            local name = get_var(attacker_id, "$name")
            say_all(name .. " was kicked for repeated team shooting.")
            execute_command('k ' .. attacker_id .. ' "' .. CONFIG.kick_reason .. '"')
            players[attacker_id] = nil
        else
            local remaining = CONFIG.max_strikes - p.strikes
            say(attacker_id, "[Warning] Stop shooting teammates! (" .. p.strikes .. "/" .. CONFIG.max_strikes .. " warnings)")
        end
    end

    if CONFIG.block_team_damage then
        return false
    end
end
