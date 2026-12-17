-- SAPP Sprint Script (Double-Tap 'W' + Live Stamina Meter)
api_version = "1.12.0.0"
-- By: Ro@dhog (C) Dec-2026 Works with Halo Combat Evolved or Custom Edition
-- Discord = roadhog11  Github = github.com/denngray
-- Configuration
local SPRINT_SPEED = 1.5       -- Normal movement speed is 1.0
local NORMAL_SPEED = 1.0
local DOUBLE_TAP_WINDOW = 0.35  -- Max seconds between 'W' presses to sprint
local STAMINA_MAX = 200         -- Max stamina points
local STAMINA_DRAIN = 0.85      -- Stamina drained per tick (30 ticks = 1 sec)
local STAMINA_REGEN = 0.20      -- Stamina regenerated per tick
local MIN_STAMINA_TO_SPRINT = 15 -- Minimum stamina required to start sprinting
local METER_LENGTH = 15         -- Number of bars in the HUD meter

local players = {}

function OnScriptLoad()
    register_callback(cb['EVENT_TICK'], "OnTick")
    register_callback(cb['EVENT_JOIN'], "OnPlayerJoin")
    register_callback(cb['EVENT_SPAWN'], "OnPlayerSpawn")
end

function OnScriptUnload() end

function OnPlayerJoin(PlayerIndex)
    players[PlayerIndex] = {
        sprinting = false,
        was_moving_forward = false,
        last_tap_time = 0,
        stamina = STAMINA_MAX,
        hud_timer = 0
    }
end

function OnPlayerSpawn(PlayerIndex)
    if players[PlayerIndex] then
        players[PlayerIndex].sprinting = false
        players[PlayerIndex].stamina = STAMINA_MAX
        execute_command("s " .. PlayerIndex .. " " .. NORMAL_SPEED)
    end
end

-- Helper function to clear chat/console clutter and draw the stamina bar
local function DrawStaminaMeter(PlayerIndex, stamina, is_sprinting)
    -- Push previous rprint lines up so the meter stays clean in one spot
    for _ = 1, 25 do
        rprint(PlayerIndex, " ")
    end

    local ratio = stamina / STAMINA_MAX
    local filled_bars = math.floor(ratio * METER_LENGTH + 0.5)
    local empty_bars = METER_LENGTH - filled_bars

    local bar = string.rep("|", filled_bars) .. string.rep(".", empty_bars)
    local status = is_sprinting and "SPRINTING" or "ENERGY"
    local percent = math.floor(ratio * 100)

    rprint(PlayerIndex, string.format("%s: [%s] %d%%", status, bar, percent))
end

function OnTick()
    for i = 1, 16 do
        if player_present(i) and player_alive(i) then
            local dyn = get_dynamic_player(i)
            if dyn ~= 0 then
                -- Read forward movement float (> 0.5 means 'W' / Forward is pressed)
                local forward_input = read_float(dyn + 0x278)
                local is_moving_forward = (forward_input > 0.5)
                local p = players[i]

                if not p then
                    OnPlayerJoin(i)
                    p = players[i]
                end

                -- Detect rising edge ('W' just pressed)
                if is_moving_forward and not p.was_moving_forward then
                    local now = os.clock()
                    if (now - p.last_tap_time) <= DOUBLE_TAP_WINDOW and p.stamina >= MIN_STAMINA_TO_SPRINT then
                        p.sprinting = true
                        execute_command("s " .. i .. " " .. SPRINT_SPEED)
                    end
                    p.last_tap_time = now
                end

                -- Handle active sprint & stamina drain/regen
                if p.sprinting then
                    if not is_moving_forward or p.stamina <= 0 then
                        p.sprinting = false
                        execute_command("s " .. i .. " " .. NORMAL_SPEED)
                    else
                        p.stamina = math.max(0, p.stamina - STAMINA_DRAIN)
                    end
                else
                    if p.stamina < STAMINA_MAX then
                        p.stamina = math.min(STAMINA_MAX, p.stamina + STAMINA_REGEN)
                    end
                end

                -- Update the HUD meter every 3 ticks (10 times/sec) while sprinting or recharging
                if p.sprinting or p.stamina < STAMINA_MAX then
                    p.hud_timer = p.hud_timer + 1
                    if p.hud_timer >= 3 then
                        DrawStaminaMeter(i, p.stamina, p.sprinting)
                        p.hud_timer = 0
                    end
                elseif p.hud_timer > 0 then
                    -- Clear the meter once stamina reaches 100%
                    for _ = 1, 25 do
                        rprint(i, " ")
                    end
                    p.hud_timer = 0
                end

                p.was_moving_forward = is_moving_forward
            end
        end
    end
end
