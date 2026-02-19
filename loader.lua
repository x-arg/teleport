--[[
    Teleport Module Loader
    Version: 1.0.0
    Author: x-arg
    
    This is the main loader script that initializes the Teleport Module
    using loadstring with game:HttpGet from a GitHub raw URL.
    
    USAGE:
    =======
    
    Method 1 - Direct loadstring:
    local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))()
    
    Method 2 - With custom configuration:
    local loader = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))
    local Teleport = loader({
        enableLogging = true,
        maxQueueSize = 200
    })
    
    EXAMPLES:
    =========
    
    -- Basic teleport
    Teleport:teleport(player, 1234567890)
    
    -- With priority
    Teleport:teleport(player, 1234567890, {
        priority = Teleport.PRIORITIES.HIGH
    })
    
    -- Queue mode
    Teleport:teleport(player, 1234567890, {
        mode = Teleport.MODES.QUEUE
    })
    
    -- With callbacks
    Teleport:onSuccess("myCallback", function(player, placeId)
        print(player.Name .. " teleported successfully!")
    end)
]]

-- Configuration
local GITHUB_RAW = "https://raw.githubusercontent.com/x-arg/teleport/main"
local USE_TOKEN = false  -- Set to true if using private repo with token
local TOKEN = ""         -- Your GitHub token if needed

-- Build URL with optional token
local function buildUrl(path)
    if USE_TOKEN and TOKEN ~= "" then
        return GITHUB_RAW .. "/" .. path .. "?token=" .. TOKEN
    end
    return GITHUB_RAW .. "/" .. path
end

-- Load and execute a module from GitHub
local function loadModule(path)
    local url = buildUrl(path)
    local success, result = pcall(function()
        return game:HttpGet(url, true)
    end)
    
    if not success then
        warn("[TeleportLoader] Failed to fetch module: " .. path)
        warn("[TeleportLoader] Error: " .. tostring(result))
        return nil
    end
    
    local moduleFunc, err = loadstring(result)
    if not moduleFunc then
        warn("[TeleportLoader] Failed to parse module: " .. path)
        warn("[TeleportLoader] Error: " .. tostring(err))
        return nil
    end
    
    return moduleFunc()
end

-- ============================================
-- Main Module (Self-contained for reliability)
-- ============================================

-- Services
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

-- Constants
local Constants = {
    VERSION = "1.0.0",
    PRIORITIES = {
        EMERGENCY = 255,
        ADMIN = 200,
        VIP = 150,
        HIGH = 100,
        ELEVATED = 75,
        NORMAL = 50,
        LOW = 25,
        LOWEST = 0
    },
    MODES = {
        DIRECT = "Direct",
        QUEUE = "Queue",
        BATCH = "Batch",
        SCHEDULED = "Scheduled",
        CONDITIONAL = "Conditional",
        RESERVABLE = "Reservable"
    },
    STATES = {
        IDLE = "Idle",
        QUEUED = "Queued",
        PROCESSING = "Processing",
        COMPLETED = "Completed",
        FAILED = "Failed",
        CANCELLED = "Cancelled"
    }
}

-- ============================================
-- Queue Class
-- ============================================

local Queue = {}
Queue.__index = Queue

function Queue.new(maxSize)
    local self = setmetatable({}, Queue)
    self.items = {}
    self.maxSize = maxSize or 100
    self.size = 0
    self.processing = false
    return self
end

function Queue:enqueue(item)
    if self.size >= self.maxSize then return false, "Queue full" end
    
    for i, queuedItem in ipairs(self.items) do
        if item.priority > queuedItem.priority then
            table.insert(self.items, i, item)
            self.size = self.size + 1
            return true, i
        end
    end
    
    table.insert(self.items, item)
    self.size = self.size + 1
    return true, self.size
end

function Queue:dequeue()
    if self.size == 0 then return nil end
    local item = table.remove(self.items, 1)
    self.size = self.size - 1
    return item
end

function Queue:remove(playerId)
    for i, item in ipairs(self.items) do
        if item.playerId == playerId then
            table.remove(self.items, i)
            self.size = self.size - 1
            return true
        end
    end
    return false
end

function Queue:getPosition(playerId)
    for i, item in ipairs(self.items) do
        if item.playerId == playerId then
            return i
        end
    end
    return nil
end

function Queue:clear()
    self.items = {}
    self.size = 0
end

-- ============================================
-- Callback Manager
-- ============================================

local CallbackManager = {}
CallbackManager.__index = CallbackManager

function CallbackManager.new()
    local self = setmetatable({}, CallbackManager)
    self.callbacks = {
        preTeleport = {},
        postTeleport = {},
        onQueue = {},
        onDequeue = {},
        onSuccess = {},
        onFailure = {},
        onRetry = {},
        onCancel = {},
        onTimeout = {}
    }
    return self
end

function CallbackManager:register(eventType, callbackId, callback, priority)
    if not self.callbacks[eventType] then return false end
    
    priority = priority or Constants.PRIORITIES.NORMAL
    
    table.insert(self.callbacks[eventType], {
        id = callbackId,
        callback = callback,
        priority = priority
    })
    
    table.sort(self.callbacks[eventType], function(a, b)
        return a.priority > b.priority
    end)
    
    return true
end

function CallbackManager:unregister(eventType, callbackId)
    if not self.callbacks[eventType] then return false end
    
    for i, cb in ipairs(self.callbacks[eventType]) do
        if cb.id == callbackId then
            table.remove(self.callbacks[eventType], i)
            return true
        end
    end
    return false
end

function CallbackManager:trigger(eventType, ...)
    if not self.callbacks[eventType] then return {} end
    
    local results = {}
    for _, cb in ipairs(self.callbacks[eventType]) do
        local success, result = pcall(cb.callback, ...)
        table.insert(results, { id = cb.id, success = success, result = result })
    end
    return results
end

-- ============================================
-- Main Teleport Module
-- ============================================

local TeleportModule = {}
TeleportModule.__index = TeleportModule

function TeleportModule.new(config)
    config = config or {}
    
    local self = setmetatable({}, TeleportModule)
    
    self.config = {
        maxQueueSize = config.maxQueueSize or 100,
        defaultTimeout = config.defaultTimeout or 30,
        maxRetries = config.maxRetries or 3,
        retryDelay = config.retryDelay or 2,
        enableLogging = config.enableLogging or false,
        processInterval = config.processInterval or 0.5
    }
    
    self.queue = Queue.new(self.config.maxQueueSize)
    self.callbackManager = CallbackManager.new()
    self.scheduledTeleports = {}
    self.conditionalTeleports = {}
    self.teleportHistory = {}
    self.stats = {
        totalTeleports = 0,
        successfulTeleports = 0,
        failedTeleports = 0
    }
    
    self:initialize()
    
    return self
end

function TeleportModule:initialize()
    self:startQueueProcessor()
    self:startScheduledProcessor()
    self:setupEventConnections()
    self:log("Teleport Module v" .. Constants.VERSION .. " initialized")
end

function TeleportModule:log(message, level)
    if not self.config.enableLogging then return end
    level = level or "INFO"
    print("[TeleportModule][" .. level .. "] " .. message)
end

-- ============================================
-- Core Teleport Methods
-- ============================================

function TeleportModule:teleport(player, placeId, options)
    options = options or {}
    local mode = options.mode or Constants.MODES.DIRECT
    
    -- Get player instance
    if typeof(player) == "number" then
        player = Players:GetPlayerByUserId(player)
    end
    
    if not player or not player.Parent then
        return false, "Player not found"
    end
    
    -- Pre-teleport callbacks
    local preResults = self.callbackManager:trigger("preTeleport", player, placeId, options)
    for _, result in ipairs(preResults) do
        if result.success and result.result == false then
            return false, "Cancelled by callback"
        end
    end
    
    local success, result
    
    if mode == Constants.MODES.DIRECT then
        success, result = self:directTeleport(player, placeId, options)
    elseif mode == Constants.MODES.QUEUE then
        success, result = self:queueTeleport(player, placeId, options)
    elseif mode == Constants.MODES.SCHEDULED then
        success, result = self:scheduledTeleport(player, placeId, options)
    elseif mode == Constants.MODES.CONDITIONAL then
        success, result = self:conditionalTeleport(player, placeId, options)
    elseif mode == Constants.MODES.RESERVABLE then
        success, result = self:reservableTeleport(player, placeId, options)
    else
        return false, "Invalid mode"
    end
    
    -- Update stats
    self.stats.totalTeleports = self.stats.totalTeleports + 1
    if success then
        self.stats.successfulTeleports = self.stats.successfulTeleports + 1
        self.callbackManager:trigger("onSuccess", player, placeId, options)
    else
        self.stats.failedTeleports = self.stats.failedTeleports + 1
        self.callbackManager:trigger("onFailure", player, placeId, options, result)
    end
    
    -- Post-teleport callbacks
    self.callbackManager:trigger("postTeleport", player, placeId, options, success, result)
    
    -- Add to history
    table.insert(self.teleportHistory, {
        playerId = player.UserId,
        placeId = placeId,
        mode = mode,
        success = success,
        timestamp = os.time(),
        error = success and nil or result
    })
    
    return success, result
end

function TeleportModule:teleportBatch(players, placeId, options)
    options = options or {}
    
    local teleportOptions = Instance.new("TeleportOptions")
    if options.reserveServer then
        teleportOptions.ShouldReserveServer = true
    end
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, players, teleportOptions)
    end)
    
    return success, result
end

-- ============================================
-- Mode Implementations
-- ============================================

function TeleportModule:directTeleport(player, placeId, options)
    options = options or {}
    
    local teleportOptions = Instance.new("TeleportOptions")
    if options.serverInstanceId then
        teleportOptions.ServerInstanceId = options.serverInstanceId
    end
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    local attempts = 0
    local maxAttempts = options.maxRetries or self.config.maxRetries
    
    repeat
        attempts = attempts + 1
        local success, result = pcall(function()
            return TeleportService:TeleportAsync(placeId, { player }, teleportOptions)
        end)
        
        if success then return true, result end
        if attempts < maxAttempts then
            task.wait(self.config.retryDelay)
        end
    until attempts >= maxAttempts
    
    return false, "Teleport failed after " .. attempts .. " attempts"
end

function TeleportModule:queueTeleport(player, placeId, options)
    options = options or {}
    
    local item = {
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        state = Constants.STATES.QUEUED,
        createdAt = os.time(),
        retries = 0
    }
    
    local success, position = self.queue:enqueue(item)
    
    if success then
        self.callbackManager:trigger("onQueue", player, item)
        if not self.queue.processing then
            self:processQueue()
        end
        return true, { position = position, estimatedWait = position * 3 }
    end
    
    return false, position
end

function TeleportModule:scheduledTeleport(player, placeId, options)
    options = options or {}
    
    local scheduledTime = options.scheduledTime
    if type(scheduledTime) == "number" and scheduledTime < 100000000 then
        scheduledTime = os.time() + scheduledTime
    end
    
    local item = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        scheduledTime = scheduledTime,
        options = options,
        state = Constants.STATES.QUEUED,
        createdAt = os.time()
    }
    
    table.insert(self.scheduledTeleports, item)
    table.sort(self.scheduledTeleports, function(a, b)
        return a.scheduledTime < b.scheduledTime
    end)
    
    return true, item.id
end

function TeleportModule:conditionalTeleport(player, placeId, options)
    options = options or {}
    
    local item = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        conditions = options.conditions or {},
        options = options,
        state = Constants.STATES.QUEUED,
        createdAt = os.time(),
        timeout = options.timeout or 300
    }
    
    table.insert(self.conditionalTeleports, item)
    return true, item.id
end

function TeleportModule:reservableTeleport(player, placeId, options)
    options = options or {}
    
    local accessCode = options.accessCode
    
    if not accessCode then
        local success, result = pcall(function()
            return TeleportService:ReserveServer(placeId)
        end)
        
        if not success then
            return false, "Failed to reserve server"
        end
        
        accessCode = result[1]
    end
    
    local teleportOptions = Instance.new("TeleportOptions")
    teleportOptions.PrivateServerTicket = accessCode
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, { player }, teleportOptions)
    end)
    
    if success then
        return true, { accessCode = accessCode }
    end
    
    return false, result
end

-- ============================================
-- Queue Processing
-- ============================================

function TeleportModule:startQueueProcessor()
    if self.queueProcessConnection then
        self.queueProcessConnection:Disconnect()
    end
    
    self.queueProcessConnection = RunService.Heartbeat:Connect(function()
        if not self.queue.processing and self.queue.size > 0 then
            self:processQueue()
        end
    end)
end

function TeleportModule:processQueue()
    if self.queue.processing then return end
    self.queue.processing = true
    
    while self.queue.size > 0 do
        local item = self.queue:dequeue()
        if not item then break end
        
        item.state = Constants.STATES.PROCESSING
        
        local player = item.player or Players:GetPlayerByUserId(item.playerId)
        
        if player and player.Parent then
            local success, result = self:directTeleport(player, item.placeId, item.options)
            
            if success then
                item.state = Constants.STATES.COMPLETED
                self.callbackManager:trigger("onSuccess", player, item)
            else
                if item.retries < (item.maxRetries or self.config.maxRetries) then
                    item.retries = item.retries + 1
                    item.state = Constants.STATES.QUEUED
                    self.queue:enqueue(item)
                    self.callbackManager:trigger("onRetry", player, item, item.retries)
                else
                    item.state = Constants.STATES.FAILED
                    self.callbackManager:trigger("onFailure", player, item, result)
                end
            end
        else
            item.state = Constants.STATES.FAILED
        end
        
        task.wait(self.config.processInterval)
    end
    
    self.queue.processing = false
end

-- ============================================
-- Scheduled Processing
-- ============================================

function TeleportModule:startScheduledProcessor()
    if self.scheduledProcessConnection then
        self.scheduledProcessConnection:Disconnect()
    end
    
    self.scheduledProcessConnection = RunService.Heartbeat:Connect(function()
        local currentTime = os.time()
        
        for i = #self.scheduledTeleports, 1, -1 do
            local item = self.scheduledTeleports[i]
            if item.scheduledTime <= currentTime then
                table.remove(self.scheduledTeleports, i)
                local player = item.player or Players:GetPlayerByUserId(item.playerId)
                if player and player.Parent then
                    self:teleport(player, item.placeId, item.options)
                end
            end
        end
        
        -- Process conditional teleports
        for i = #self.conditionalTeleports, 1, -1 do
            local item = self.conditionalTeleports[i]
            
            if os.time() - item.createdAt > item.timeout then
                table.remove(self.conditionalTeleports, i)
                self.callbackManager:trigger("onTimeout", item)
            else
                local allMet = true
                for _, condition in pairs(item.conditions) do
                    if type(condition) == "function" then
                        local success, result = pcall(condition, item)
                        if not success or not result then
                            allMet = false
                            break
                        end
                    elseif type(condition) == "boolean" and not condition then
                        allMet = false
                        break
                    end
                end
                
                if allMet then
                    table.remove(self.conditionalTeleports, i)
                    local player = item.player or Players:GetPlayerByUserId(item.playerId)
                    if player and player.Parent then
                        self:teleport(player, item.placeId, item.options)
                    end
                end
            end
        end
    end)
end

-- ============================================
-- Event Connections
-- ============================================

function TeleportModule:setupEventConnections()
    Players.PlayerRemoving:Connect(function(player)
        self.queue:remove(player.UserId)
    end)
    
    TeleportService.TeleportInitFailed:Connect(function(player, result, message)
        self:log("Teleport failed for " .. player.Name .. ": " .. message, "ERROR")
        self.callbackManager:trigger("onFailure", player, nil, message)
    end)
end

-- ============================================
-- Queue Management
-- ============================================

function TeleportModule:getQueuePosition(playerId)
    return self.queue:getPosition(playerId)
end

function TeleportModule:getQueueSize()
    return self.queue.size
end

function TeleportModule:cancelTeleport(playerId)
    if self.queue:remove(playerId) then
        local player = Players:GetPlayerByUserId(playerId)
        self.callbackManager:trigger("onCancel", player, playerId)
        return true
    end
    return false
end

function TeleportModule:clearQueue()
    self.queue:clear()
    self.scheduledTeleports = {}
    self.conditionalTeleports = {}
end

-- ============================================
-- Callback Registration
-- ============================================

function TeleportModule:onPreTeleport(id, callback, priority)
    return self.callbackManager:register("preTeleport", id, callback, priority)
end

function TeleportModule:onPostTeleport(id, callback, priority)
    return self.callbackManager:register("postTeleport", id, callback, priority)
end

function TeleportModule:onSuccess(id, callback, priority)
    return self.callbackManager:register("onSuccess", id, callback, priority)
end

function TeleportModule:onFailure(id, callback, priority)
    return self.callbackManager:register("onFailure", id, callback, priority)
end

function TeleportModule:onQueue(id, callback, priority)
    return self.callbackManager:register("onQueue", id, callback, priority)
end

function TeleportModule:onRetry(id, callback, priority)
    return self.callbackManager:register("onRetry", id, callback, priority)
end

function TeleportModule:onCancel(id, callback, priority)
    return self.callbackManager:register("onCancel", id, callback, priority)
end

function TeleportModule:onTimeout(id, callback, priority)
    return self.callbackManager:register("onTimeout", id, callback, priority)
end

-- ============================================
-- Utility Methods
-- ============================================

function TeleportModule:getStats()
    return table.clone(self.stats)
end

function TeleportModule:getHistory(limit)
    limit = limit or 100
    local history = {}
    local startIdx = math.max(1, #self.teleportHistory - limit + 1)
    for i = startIdx, #self.teleportHistory do
        table.insert(history, self.teleportHistory[i])
    end
    return history
end

function TeleportModule:destroy()
    if self.queueProcessConnection then
        self.queueProcessConnection:Disconnect()
    end
    if self.scheduledProcessConnection then
        self.scheduledProcessConnection:Disconnect()
    end
    self.queue:clear()
    self:log("Teleport Module destroyed")
end

-- ============================================
-- Static Constants Access
-- ============================================

TeleportModule.Constants = Constants
TeleportModule.PRIORITIES = Constants.PRIORITIES
TeleportModule.MODES = Constants.MODES
TeleportModule.STATES = Constants.STATES
TeleportModule.VERSION = Constants.VERSION

-- ============================================
-- Return Loader Function
-- ============================================

return function(config)
    return TeleportModule.new(config)
end
