--[[
    Utils Module - Utility Functions for Teleport Module
    Part of the Teleport Module by x-arg
    
    Features:
    - Validation helpers
    - Data manipulation
    - Player utilities
    - Time formatting
    - Error handling
]]

local Utils = {}

-- ============================================
-- Validation Functions
-- ============================================

function Utils.isValidPlayer(player)
    if typeof(player) == "Instance" and player:IsA("Player") then
        return player.Parent ~= nil
    end
    return false
end

function Utils.isValidPlaceId(placeId)
    return type(placeId) == "number" and placeId > 0
end

function Utils.isValidUserId(userId)
    return type(userId) == "number" and userId > 0
end

function Utils.isValidPriority(priority)
    return type(priority) == "number" and priority >= 0 and priority <= 255
end

function Utils.validateTeleportOptions(options)
    if type(options) ~= "table" then
        return false, "Options must be a table"
    end
    
    -- Validate specific options
    if options.priority and not Utils.isValidPriority(options.priority) then
        return false, "Invalid priority value"
    end
    
    if options.maxRetries and (type(options.maxRetries) ~= "number" or options.maxRetries < 0) then
        return false, "Invalid maxRetries value"
    end
    
    if options.timeout and (type(options.timeout) ~= "number" or options.timeout < 0) then
        return false, "Invalid timeout value"
    end
    
    return true
end

-- ============================================
-- Player Utilities
-- ============================================

function Utils.getPlayer(playerOrId)
    local Players = game:GetService("Players")
    
    if typeof(playerOrId) == "Instance" and playerOrId:IsA("Player") then
        if playerOrId.Parent then
            return playerOrId
        end
        return nil
    end
    
    if type(playerOrId) == "number" then
        return Players:GetPlayerByUserId(playerOrId)
    end
    
    return nil
end

function Utils.getPlayerId(playerOrId)
    if typeof(playerOrId) == "Instance" and playerOrId:IsA("Player") then
        return playerOrId.UserId
    end
    
    if type(playerOrId) == "number" then
        return playerOrId
    end
    
    return nil
end

function Utils.getPlayersFromList(playerList)
    local validPlayers = {}
    
    for _, playerOrId in ipairs(playerList) do
        local player = Utils.getPlayer(playerOrId)
        if player then
            table.insert(validPlayers, player)
        end
    end
    
    return validPlayers
end

function Utils.isPlayerInGame(userId)
    local Players = game:GetService("Players")
    return Players:GetPlayerByUserId(userId) ~= nil
end

-- ============================================
-- Table Utilities
-- ============================================

function Utils.clone(original)
    if type(original) ~= "table" then
        return original
    end
    
    local copy = {}
    for key, value in pairs(original) do
        copy[Utils.clone(key)] = Utils.clone(value)
    end
    
    return copy
end

function Utils.merge(base, override)
    local result = Utils.clone(base)
    
    if type(override) == "table" then
        for key, value in pairs(override) do
            if type(value) == "table" and type(result[key]) == "table" then
                result[key] = Utils.merge(result[key], value)
            else
                result[key] = Utils.clone(value)
            end
        end
    end
    
    return result
end

function Utils.contains(table, value)
    for _, v in pairs(table) do
        if v == value then
            return true
        end
    end
    return false
end

function Utils.containsKey(table, key)
    return table[key] ~= nil
end

function Utils.find(table, predicate)
    for key, value in pairs(table) do
        if predicate(value, key) then
            return value, key
        end
    end
    return nil
end

function Utils.filter(table, predicate)
    local result = {}
    for key, value in pairs(table) do
        if predicate(value, key) then
            if type(key) == "number" then
                table.insert(result, value)
            else
                result[key] = value
            end
        end
    end
    return result
end

function Utils.map(table, mapper)
    local result = {}
    for key, value in pairs(table) do
        local newValue, newKey = mapper(value, key)
        result[newKey or key] = newValue
    end
    return result
end

function Utils.reduce(table, reducer, initialValue)
    local accumulator = initialValue
    for key, value in pairs(table) do
        accumulator = reducer(accumulator, value, key)
    end
    return accumulator
end

function Utils.keys(table)
    local result = {}
    for key in pairs(table) do
        table.insert(result, key)
    end
    return result
end

function Utils.values(table)
    local result = {}
    for _, value in pairs(table) do
        table.insert(result, value)
    end
    return result
end

function Utils.size(table)
    local count = 0
    for _ in pairs(table) do
        count = count + 1
    end
    return count
end

function Utils.isEmpty(table)
    return next(table) == nil
end

-- ============================================
-- String Utilities
-- ============================================

function Utils.formatTime(seconds)
    if seconds < 60 then
        return string.format("%ds", math.floor(seconds))
    elseif seconds < 3600 then
        local minutes = math.floor(seconds / 60)
        local secs = math.floor(seconds % 60)
        return string.format("%dm %ds", minutes, secs)
    else
        local hours = math.floor(seconds / 3600)
        local minutes = math.floor((seconds % 3600) / 60)
        return string.format("%dh %dm", hours, minutes)
    end
end

function Utils.formatTimestamp(timestamp)
    return os.date("%Y-%m-%d %H:%M:%S", timestamp)
end

function Utils.formatDuration(startTime, endTime)
    local duration = (endTime or os.time()) - startTime
    return Utils.formatTime(duration)
end

function Utils.truncate(str, maxLength, suffix)
    suffix = suffix or "..."
    if #str <= maxLength then
        return str
    end
    return string.sub(str, 1, maxLength - #suffix) .. suffix
end

function Utils.split(str, separator)
    local result = {}
    local pattern = string.format("([^%s]+)", separator)
    for part in string.gmatch(str, pattern) do
        table.insert(result, part)
    end
    return result
end

-- ============================================
-- Time Utilities
-- ============================================

function Utils.getTime()
    return os.time()
end

function Utils.getClock()
    return os.clock()
end

function Utils.isExpired(timestamp, ttl)
    return os.time() > timestamp + ttl
end

function Utils.getRemainingTime(timestamp, ttl)
    local remaining = (timestamp + ttl) - os.time()
    return math.max(0, remaining)
end

function Utils.waitForCondition(condition, timeout, checkInterval)
    checkInterval = checkInterval or 0.1
    local startTime = os.clock()
    
    while os.clock() - startTime < timeout do
        if condition() then
            return true
        end
        task.wait(checkInterval)
    end
    
    return false
end

-- ============================================
-- Error Handling
-- ============================================

function Utils.safeCall(func, ...)
    local success, result = pcall(func, ...)
    if success then
        return true, result
    else
        return false, tostring(result)
    end
end

function Utils.safeCallWithRetry(func, maxRetries, delay, ...)
    maxRetries = maxRetries or 3
    delay = delay or 1
    
    local lastError
    for attempt = 1, maxRetries do
        local success, result = pcall(func, ...)
        if success then
            return true, result
        end
        lastError = result
        if attempt < maxRetries then
            task.wait(delay)
        end
    end
    
    return false, lastError
end

function Utils.wrapError(errorType, message, details)
    return {
        type = errorType,
        message = message,
        details = details or {},
        timestamp = os.time()
    }
end

-- ============================================
-- ID Generation
-- ============================================

function Utils.generateId()
    local HttpService = game:GetService("HttpService")
    return HttpService:GenerateGUID(false)
end

function Utils.generateShortId(length)
    length = length or 8
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local result = ""
    for _ = 1, length do
        local rand = math.random(1, #chars)
        result = result .. string.sub(chars, rand, rand)
    end
    return result
end

-- ============================================
-- Teleport Data Utilities
-- ============================================

function Utils.encodeTeleportData(data)
    local HttpService = game:GetService("HttpService")
    
    if type(data) ~= "table" then
        data = { value = data }
    end
    
    local success, encoded = pcall(function()
        return HttpService:JSONEncode(data)
    end)
    
    return success and encoded or nil
end

function Utils.decodeTeleportData(encoded)
    local HttpService = game:GetService("HttpService")
    
    if type(encoded) ~= "string" then
        return nil
    end
    
    local success, decoded = pcall(function()
        return HttpService:JSONDecode(encoded)
    end)
    
    return success and decoded or nil
end

function Utils.createTeleportData(playerId, options)
    return {
        playerId = playerId,
        sourcePlaceId = game.PlaceId,
        sourceJobId = game.JobId,
        timestamp = os.time(),
        data = options.data or {},
        metadata = options.metadata or {}
    }
end

-- ============================================
-- Rate Limiting
-- ============================================

function Utils.createRateLimiter(maxRequests, timeWindow)
    local requests = {}
    
    return function()
        local now = os.time()
        
        -- Remove old requests
        local i = 1
        while i <= #requests do
            if now - requests[i] > timeWindow then
                table.remove(requests, i)
            else
                i = i + 1
            end
        end
        
        -- Check if allowed
        if #requests < maxRequests then
            table.insert(requests, now)
            return true
        end
        
        return false, maxRequests - #requests
    end
end

-- ============================================
-- Debouncing
-- ============================================

function Utils.debounce(func, delay)
    local lastCall = 0
    local scheduledTask = nil
    
    return function(...)
        local args = { ... }
        local now = os.clock()
        
        if now - lastCall < delay then
            if scheduledTask then
                task.cancel(scheduledTask)
            end
            
            scheduledTask = task.delay(delay - (now - lastCall), function()
                func(unpack(args))
                scheduledTask = nil
            end)
        else
            func(unpack(args))
        end
        
        lastCall = now
    end
end

function Utils.throttle(func, delay)
    local lastCall = 0
    
    return function(...)
        local now = os.clock()
        
        if now - lastCall >= delay then
            lastCall = now
            return func(...)
        end
        
        return nil
    end
end

-- ============================================
-- Logging
-- ============================================

function Utils.log(prefix, message, level)
    level = level or "INFO"
    local timestamp = Utils.formatTimestamp(os.time())
    print(string.format("[%s][%s][%s] %s", timestamp, prefix, level, message))
end

function Utils.logError(prefix, message)
    Utils.log(prefix, message, "ERROR")
end

function Utils.logWarning(prefix, message)
    Utils.log(prefix, message, "WARN")
end

function Utils.logDebug(prefix, message)
    Utils.log(prefix, message, "DEBUG")
end

-- ============================================
-- Export
-- ============================================

return function()
    return Utils
end
