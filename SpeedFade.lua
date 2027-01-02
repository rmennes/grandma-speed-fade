local pluginName = select(1, ...)

local STEP_SECONDS = 0.05
local MAX_SECONDS = 3600
local USAGE = 'Usage: Plugin "SpeedFade" "<master>,<toBpm>,<seconds>[,<lin|square|log|s>[,<fromBpm>]]" | "stop[,<master>]"'
local SPEED_MASTER_GROUP = 3

local LOG_CURVE_STEEPNESS = 9

local CURVES = {
    lin = function(progress) return progress end,
    square = function(progress) return progress ^ 2 end,
    log = function(progress) return math.log(1 + LOG_CURVE_STEEPNESS * progress) / math.log(1 + LOG_CURVE_STEEPNESS) end,
    s = function(progress) return (1 - math.cos(math.pi * progress)) / 2 end,
}

-- Empirical fit from the MAResolumeSpeedBPMSync plugin, not an official formula: accurate to about 1-2 BPM.
local NORMED_VALUE_SCALE = 0.17118
local NORMED_VALUE_EXPONENT = 1.917

local activeFades = {}

local function splitArguments(arguments)
    local fields = {}
    for field in string.gmatch(arguments or "", "[^,]+") do
        fields[#fields + 1] = field:match("^%s*(.-)%s*$")
    end
    return fields
end

local function parseFade(fields)
    local master, toBpm, seconds, fromBpm =
        tonumber(fields[1]), tonumber(fields[2]), tonumber(fields[3]), tonumber(fields[5])
    if not (master and toBpm and seconds) then
        return nil, "expected master, toBpm and seconds as numbers"
    end
    if fields[5] ~= nil and fromBpm == nil then
        return nil, "fromBpm must be a number"
    end
    local curveName = string.lower(fields[4] or "lin")
    local curve = CURVES[curveName]
    if curve == nil then
        return nil, "unknown curve '" .. curveName .. "'"
    end
    if master < 1 or master ~= math.floor(master) then
        return nil, "master must be a whole number of 1 or more"
    end
    if toBpm < 0 or (fromBpm ~= nil and fromBpm < 0) then
        return nil, "BPM values must be 0 or above"
    end
    if seconds <= 0 or seconds > MAX_SECONDS then
        return nil, "seconds must be between 0 and " .. MAX_SECONDS
    end
    return { master = master, fromBpm = fromBpm, toBpm = toBpm, seconds = seconds, curve = curve }
end

local function readCurrentBpm(master)
    local speedMaster = ShowData().Masters[SPEED_MASTER_GROUP][master]
    if speedMaster == nil then
        return nil, string.format("Master %d.%d does not exist", SPEED_MASTER_GROUP, master)
    end
    return (speedMaster.Normedvalue * NORMED_VALUE_SCALE) ^ NORMED_VALUE_EXPONENT
end

local function setSpeedMasterBpm(master, bpm)
    local command = string.format("Master 3.%d At BPM %.1f", master, bpm)
    local result = Cmd(command)
    if result ~= "OK" then
        return false, string.format("'%s' returned %s", command, result)
    end
    return true
end

local function runFade(fade)
    local fadeToken = {}
    activeFades[fade.master] = fadeToken

    local startTime = Time()
    local lastSentBpm = nil
    while activeFades[fade.master] == fadeToken do
        local progress = math.min((Time() - startTime) / fade.seconds, 1)
        local bpm = fade.fromBpm + (fade.toBpm - fade.fromBpm) * fade.curve(progress)
        local roundedBpm = tonumber(string.format("%.1f", bpm))

        if roundedBpm ~= lastSentBpm then
            local isOk, errorMessage = setSpeedMasterBpm(fade.master, roundedBpm)
            if not isOk then
                activeFades[fade.master] = nil
                ErrPrintf("%s: fade on Master 3.%d aborted: %s", pluginName, fade.master, errorMessage)
                return
            end
            lastSentBpm = roundedBpm
        end

        if progress >= 1 then
            activeFades[fade.master] = nil
            return
        end
        coroutine.yield(STEP_SECONDS)
    end
end

local function stopFades(fields)
    if fields[2] == nil then
        activeFades = {}
        return
    end
    local master = tonumber(fields[2])
    if not master then
        ErrPrintf("%s: stop expects a master number. %s", pluginName, USAGE)
        return
    end
    activeFades[master] = nil
end

function Main(displayHandle, arguments)
    local fields = splitArguments(arguments)
    if string.lower(fields[1] or "") == "stop" then
        stopFades(fields)
        return
    end

    local fade, parseError = parseFade(fields)
    if not fade then
        ErrPrintf("%s: %s. %s", pluginName, parseError, USAGE)
        return
    end

    if fade.fromBpm == nil then
        local currentBpm, readError = readCurrentBpm(fade.master)
        if not currentBpm then
            ErrPrintf("%s: %s", pluginName, readError)
            return
        end
        fade.fromBpm = currentBpm
        Printf("%s: Master 3.%d starts from about %.1f BPM", pluginName, fade.master, currentBpm)
    end
    runFade(fade)
end

return Main
