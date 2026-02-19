--[[
    Modes Module - Teleportation Modes for Roblox
    Part of the Teleport Module by x-arg
    
    Features:
    - Direct teleportation
    - Queue-based teleportation
    - Batch teleportation
    - Scheduled teleportation
    - Conditional teleportation
    - Reserved server teleportation
    - Cross-server teleportation
]]

-- Services
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Modes = {}
Modes.__index = Modes

-- Mode definitions
local MODE_TYPES = {
    DIRECT = "Direct",
    QUEUE = "Queue",
    BATCH = "Batch",
    SCHEDULED = "Scheduled",
    CONDITIONAL = "Conditional",
    RESERVABLE = "Reservable",
    CROSS_SERVER = "CrossServer",
    MATCHMAKING = "Matchmaking"
}

-- Default configurations
local MODE_DEFAULTS = {
    Direct = {
        timeout = 30,
        retryOnFailure = true,
        maxRetries = 3
    },
    Queue = {
        maxQueueSize = 100,
        processInterval = 1,
        priority = 50
    },
    Batch = {
        maxBatchSize = 50,
        preserveGroup = true
    },
    Scheduled = {
        checkInterval = 1,
        maxScheduled = 1000
    },
    Conditional = {
        checkInterval = 1,
        timeout = 300
    },
    Reservable = {
        maxPlayers = 100,
        autoStart = false
    },
    CrossServer = {
        targetJobId = nil,
        serverType = "Public"
    },
    Matchmaking = {
        minPlayers = 2,
        maxPlayers = 16,
        timeout = 60
    }
}

function Modes.new(manager)
    local self = setmetatable({}, Modes)
    
    -- Reference to the main teleport manager
    self.manager = manager
    
    -- Mode configurations
    self.configs = table.clone(MODE_DEFAULTS)
    
    -- Active mode instances
    self.activeModes = {}
    
    -- Mode statistics
    self.stats = {}
    for modeName in pairs(MODE_TYPES) do
        self.stats[modeName] = {
            total = 0,
            successful = 0,
            failed = 0,
            averageTime = 0
        }
    end
    
    return self
end

-- ============================================
-- Direct Mode
-- ============================================

function Modes:Direct(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Direct", options)
    
    local startTime = os.clock()
    local success, result
    
    -- Create teleport options
    local teleportOptions = Instance.new("TeleportOptions")
    
    -- Set server instance if specified
    if options.serverInstanceId or options.jobId then
        teleportOptions.ServerInstanceId = options.serverInstanceId or options.jobId
    end
    
    -- Set teleport data
    local teleportData = options.teleportData or {}
    if options.loadingScreenUrl then
        teleportOptions.LoadingScreenUrl = options.loadingScreenUrl
    end
    
    teleportOptions:SetTeleportData(teleportData)
    
    -- Execute teleport with retry
    local attempts = 0
    local maxAttempts = config.retryOnFailure and config.maxRetries or 1
    
    repeat
        attempts = attempts + 1
        success, result = pcall(function()
            return TeleportService:TeleportAsync(placeId, { player }, teleportOptions)
        end)
        
        if not success and attempts < maxAttempts then
            task.wait(config.retryDelay or 2)
        end
    until success or attempts >= maxAttempts
    
    -- Update stats
    self:updateStats("Direct", success, os.clock() - startTime)
    
    return success, result
end

-- ============================================
-- Queue Mode
-- ============================================

function Modes:Queue(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Queue", options)
    
    -- Create queue item
    local item = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or config.priority,
        options = options,
        state = "Queued",
        createdAt = os.time(),
        attempts = 0
    }
    
    -- Add to queue through manager
    if self.manager and self.manager.queue then
        local success, position = self.manager.queue:enqueue(item)
        
        if success then
            -- Trigger queue callback
            if self.manager.callbackManager then
                self.manager.callbackManager:trigger("onQueue", player, item)
            end
            
            return true, {
                id = item.id,
                position = position,
                estimatedWait = self:estimateWaitTime(position)
            }
        end
        
        return false, "Failed to add to queue"
    end
    
    return false, "Queue not available"
end

function Modes:estimateWaitTime(position)
    if not self.manager or not self.manager.queue then
        return 0
    end
    
    local stats = self.manager.queue:getStats()
    if stats.averageWaitTime then
        return position * stats.averageWaitTime
    end
    
    return position * 3 -- Default 3 seconds per position
end

-- ============================================
-- Batch Mode
-- ============================================

function Modes:Batch(players, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Batch", options)
    
    -- Validate player count
    if #players > config.maxBatchSize then
        return false, "Batch size exceeds maximum"
    end
    
    -- Filter out invalid players
    local validPlayers = {}
    for _, player in ipairs(players) do
        if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
            table.insert(validPlayers, player)
        end
    end
    
    if #validPlayers == 0 then
        return false, "No valid players to teleport"
    end
    
    local startTime = os.clock()
    
    -- Create teleport options
    local teleportOptions = Instance.new("TeleportOptions")
    
    -- Reserve server if needed
    if options.reserveServer then
        teleportOptions.ShouldReserveServer = true
    end
    
    -- Set teleport data
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    -- Execute batch teleport
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, validPlayers, teleportOptions)
    end)
    
    -- Update stats
    self:updateStats("Batch", success, os.clock() - startTime)
    
    return success, result
end

-- ============================================
-- Scheduled Mode
-- ============================================

function Modes:Scheduled(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Scheduled", options)
    
    -- Parse scheduled time
    local scheduledTime = options.scheduledTime or options.executeAt
    if type(scheduledTime) == "number" then
        if scheduledTime < os.time() then
            scheduledTime = os.time() + scheduledTime
        end
    elseif type(scheduledTime) == "string" then
        -- Parse ISO date string
        scheduledTime = DateTime.fromIsoDate(scheduledTime).UnixTimestamp
    else
        return false, "Invalid scheduled time"
    end
    
    -- Create scheduled item
    local item = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        scheduledTime = scheduledTime,
        options = options,
        state = "Scheduled",
        createdAt = os.time()
    }
    
    -- Add to scheduled teleports
    if self.manager then
        table.insert(self.manager.scheduledTeleports, item)
        
        -- Sort by scheduled time
        table.sort(self.manager.scheduledTeleports, function(a, b)
            return a.scheduledTime < b.scheduledTime
        end)
        
        return true, item.id
    end
    
    return false, "Manager not available"
end

-- ============================================
-- Conditional Mode
-- ============================================

function Modes:Conditional(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Conditional", options)
    
    -- Get conditions
    local conditions = options.conditions or {}
    
    if type(conditions) ~= "table" or next(conditions) == nil then
        return false, "No conditions provided"
    end
    
    -- Create conditional item
    local item = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        conditions = conditions,
        options = options,
        state = "Waiting",
        createdAt = os.time(),
        timeout = options.timeout or config.timeout,
        checkInterval = options.checkInterval or config.checkInterval
    }
    
    -- Add to conditional teleports
    if self.manager then
        table.insert(self.manager.conditionalTeleports, item)
        return true, item.id
    end
    
    return false, "Manager not available"
end

function Modes:checkConditions(item)
    for conditionName, conditionValue in pairs(item.conditions) do
        if type(conditionValue) == "function" then
            local success, result = pcall(conditionValue, item)
            if not success or not result then
                return false, conditionName
            end
        elseif type(conditionValue) == "boolean" then
            if not conditionValue then
                return false, conditionName
            end
        elseif type(conditionValue) == "table" then
            -- Complex condition
            if conditionValue.check and type(conditionValue.check) == "function" then
                local success, result = pcall(conditionValue.check, item)
                if not success or not result then
                    return false, conditionName
                end
            end
        end
    end
    
    return true
end

-- ============================================
-- Reservable Mode
-- ============================================

function Modes:Reservable(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Reservable", options)
    
    local accessCode = options.accessCode or options.privateServerCode
    local serverInstance
    
    -- Create new reserved server if no code provided
    if not accessCode then
        local success, result = pcall(function()
            return TeleportService:ReserveServer(placeId)
        end)
        
        if not success then
            return false, "Failed to reserve server: " .. tostring(result)
        end
        
        accessCode = result[1]
        serverInstance = result[2]
    end
    
    -- Create teleport options
    local teleportOptions = Instance.new("TeleportOptions")
    teleportOptions.PrivateServerTicket = accessCode
    
    if serverInstance then
        teleportOptions.ServerInstanceId = serverInstance
    end
    
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    -- Execute teleport
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, { player }, teleportOptions)
    end)
    
    if success then
        return true, {
            teleportResult = result,
            accessCode = accessCode,
            serverInstance = serverInstance
        }
    end
    
    return false, result
end

-- ============================================
-- Cross-Server Mode
-- ============================================

function Modes:CrossServer(player, placeId, options)
    options = options or {}
    
    local teleportOptions = Instance.new("TeleportOptions")
    
    -- Target specific server
    if options.jobId or options.serverInstanceId then
        teleportOptions.ServerInstanceId = options.jobId or options.serverInstanceId
    end
    
    -- Set teleport data
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    -- Execute teleport
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, { player }, teleportOptions)
    end)
    
    return success, result
end

-- ============================================
-- Matchmaking Mode
-- ============================================

function Modes:Matchmaking(player, placeId, options)
    options = options or {}
    local config = self:mergeConfig("Matchmaking", options)
    
    -- Create matchmaking entry
    local entry = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        options = options,
        state = "Searching",
        createdAt = os.time(),
        minPlayers = options.minPlayers or config.minPlayers,
        maxPlayers = options.maxPlayers or config.maxPlayers,
        timeout = options.timeout or config.timeout
    }
    
    -- This would integrate with a matchmaking system
    -- For now, we'll queue the player
    
    if self.manager then
        -- Add to matchmaking queue
        if not self.manager.matchmakingQueue then
            self.manager.matchmakingQueue = {}
        end
        
        table.insert(self.manager.matchmakingQueue, entry)
        
        return true, {
            id = entry.id,
            status = "Searching",
            playersNeeded = entry.minPlayers
        }
    end
    
    return false, "Matchmaking not available"
end

-- ============================================
-- Configuration Management
-- ============================================

function Modes:mergeConfig(modeName, options)
    local baseConfig = self.configs[modeName] or {}
    local merged = table.clone(baseConfig)
    
    for key, value in pairs(options) do
        merged[key] = value
    end
    
    return merged
end

function Modes:setConfig(modeName, config)
    if not self.configs[modeName] then
        return false, "Invalid mode name"
    end
    
    for key, value in pairs(config) do
        self.configs[modeName][key] = value
    end
    
    return true
end

function Modes:getConfig(modeName)
    if modeName then
        return table.clone(self.configs[modeName] or {})
    end
    return table.clone(self.configs)
end

-- ============================================
-- Statistics
-- ============================================

function Modes:updateStats(modeName, success, executionTime)
    local stats = self.stats[modeName]
    if not stats then return end
    
    stats.total = stats.total + 1
    
    if success then
        stats.successful = stats.successful + 1
    else
        stats.failed = stats.failed + 1
    end
    
    -- Update average time
    if stats.total == 1 then
        stats.averageTime = executionTime
    else
        stats.averageTime = (stats.averageTime * (stats.total - 1) + executionTime) / stats.total
    end
end

function Modes:getStats(modeName)
    if modeName then
        return table.clone(self.stats[modeName] or {})
    end
    return table.clone(self.stats)
end

function Modes:getModeNames()
    local names = {}
    for _, name in pairs(MODE_TYPES) do
        table.insert(names, name)
    end
    return names
end

-- ============================================
-- Export
-- ============================================

Modes.MODE_TYPES = MODE_TYPES
Modes.DEFAULTS = MODE_DEFAULTS

return function(manager)
    return Modes.new(manager)
end
