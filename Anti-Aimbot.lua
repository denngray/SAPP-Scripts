-- SAPP Anti-Aimbot Heuristic & Score Monitor
-- Place in: sapp\lua\anti_aimbot.lua
-- Add to sapp\init.txt: lua_load anti_aimbot
-- By: Ro@dhog (C) Dec-2026 Works with Halo Combat Evolved or Custom Edition
-- Discord = roadhog11  Github = github.com/denngray 
api_version = "1.12.0.0"

-- Configuration
local AIMBOT_SCORE_THRESHOLD = 15  -- SAPP internal aimbot suspicion threshold (lower = stricter)
local BAN_TIME = 1440                 -- 0 = permanent, or set minutes (e.g., 1440 for 24h)
local SNAP_ANGLE_THRESHOLD = 2.6   -- Radians (~150 degrees) snapped in a single tick before a kill
local CHECK_INTERVAL_MS = 1000     -- How often to poll SAPP's internal aimbot score

local last_look = {}
local snap_strikes = {}

function OnScriptLoad()
    register_callback(cb['EVENT_JOIN'], "OnPlayerJoin")
    register_callback(cb['EVENT_LEAVE'], "OnPlayerLeave")
    register_callback(cb['EVENT_TICK'], "OnTick")
    register_callback(cb['EVENT_KILL'], "OnPlayerKill")
    timer(CHECK_INTERVAL_MS, "CheckAimbotScores")
end

function OnScriptUnload()
    -- Cleanup
end

function OnPlayerJoin(PlayerIndex)
    last_look[PlayerIndex] = { x = 0, y = 0, snapped = false }
    snap_strikes[PlayerIndex] = 0
end

function OnPlayerLeave(PlayerIndex)
    last_look[PlayerIndex] = nil
    snap_strikes[PlayerIndex] = nil
end

-- Monitor for inhuman single-tick camera snaps (classic hard-lock aimbot behavior)
function OnTick()
    for i = 1, 16 do
        if player_present(i) and player_alive(i) then
            local dyn = get_dynamic_player(i)
            if dyn ~= 0 then
                local look_x = read_float(dyn + 0x224)
                local look_y = read_float(dyn + 0x228)

                if last_look[i] then
                    local dx = math.abs(look_x - last_look[i].x)
                    -- Handle 2*PI wrap-around on horizontal yaw
                    if dx > math.pi then
                        dx = (2 * math.pi) - dx
                    end
                    local dy = math.abs(look_y - last_look[i].y)

                    if dx > SNAP_ANGLE_THRESHOLD or dy > 1.2 then
                        last_look[i].snapped = true
                    else
                        last_look[i].snapped = false
                    end
                else
                    last_look[i] = { snapped = false }
                end

                last_look[i].x = look_x
                last_look[i].y = look_y
            end
        end
    end
end

-- Flag if a kill occurs immediately on the same tick as an inhuman camera snap
function OnPlayerKill(KillerIndex, VictimIndex)
    if KillerIndex > 0 and KillerIndex ~= VictimIndex and player_present(KillerIndex) then
        if last_look[KillerIndex] and last_look[KillerIndex].snapped then
            snap_strikes[KillerIndex] = (snap_strikes[KillerIndex] or 0) + 1
            if snap_strikes[KillerIndex] >= 3 then
                BanCheater(KillerIndex, "Aimbot Snap Detection")
            end
        end
    end
end

-- Poll SAPP's native $aimbot suspicion counter before it hits SAPP's default ban ceiling
function CheckAimbotScores()
    for i = 1, 16 do
        if player_present(i) then
            local score = tonumber(get_var(i, "$aimbot")) or 0
            if score >= AIMBOT_SCORE_THRESHOLD then
                BanCheater(i, "Aimbot Heuristic Score (" .. score .. ")")
            end
        end
    end
    return true -- Keep timer running
end

function BanCheater(PlayerIndex, Reason)
    local name = get_var(PlayerIndex, "$name")
    say_all("[Anti-Cheat] Banning " .. name .. " (" .. Reason .. ")")
    cprint("[Anti-Cheat] Auto-banned " .. name .. " | " .. Reason, 12)
    -- Executes both CD-hash ban and IP ban
    execute_command("b " .. PlayerIndex .. " " .. BAN_TIME .. " \"" .. Reason .. "\"")
    execute_command("ipban " .. PlayerIndex .. " " .. BAN_TIME .. " \"" .. Reason .. "\"")
end
