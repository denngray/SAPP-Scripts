api_version = "1.12.0.0"
-- By: Ro@dhog (C) Dec-2026 Works with Halo Combat Evolved or Custom Edition
-- Discord = roadhog11  Github = github.com/denngray
-- Headshot & Body Shot Damage Modifiers
-- 1.00 = normal damage
-- 0.75 = 75% damage
-- 0.50 = 50% damage
-- 0.25 = 25% damage
-- 0.00 = no damage

local HEADSHOT_MULTIPLIER = 0.00
local BODYSHOT_MULTIPLIER = 0.50

-- Enable console debugging
local DEBUG_MODE = false

function OnScriptLoad()
    register_callback(cb['EVENT_DAMAGE_APPLICATION'], "OnDamageApplication")
end

function OnScriptUnload()
end

function OnDamageApplication(VictimIndex, CauserIndex, MetaID, Damage, HitString, Backtap)

    if CauserIndex <= 0 then
        return true
    end

    local hit = HitString and string.lower(HitString) or ""

    if DEBUG_MODE then
        cprint(string.format(
            "Hit: %s | Damage: %.2f",
            hit,
            Damage
        ))
    end

    local multiplier = nil

    if hit == "head" then
        multiplier = HEADSHOT_MULTIPLIER
    elseif hit == "body" then
        multiplier = BODYSHOT_MULTIPLIER
    end

    if multiplier ~= nil then
        local new_damage = Damage * multiplier

        if DEBUG_MODE then
            cprint(string.format(
                "%s damage modified: %.2f -> %.2f",
                hit,
                Damage,
                new_damage
            ))
        end

        return true, new_damage
    end

    return true
end
