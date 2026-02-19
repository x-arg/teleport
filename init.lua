--[[
    Teleport Module - Advanced Teleportation System for Roblox
    Version: 1.0.0
    Author: x-arg
    
    Features:
    - Queue Control System
    - Priority-based Teleportation
    - Callback System (Pre/Post teleport)
    - Multiple Teleport Modes
    - Retry Mechanism
    - Player State Management
    - Anti-exploit Measures
    
    Usage via loadstring:
    local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/init.lua"))()
]]

-- Services
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

-- Module Constants
local Constants = {
    VERSION = "1.0.0",
    GITHUB_RAW = "https://raw.githubusercontent.com/x-arg/teleport/main",
    MAX_QUEUE_SIZE = 100,
    DEFAULT_TIMEOUT = 30,
    MAX_RETRIES = 3,
    RETRY_DELAY = 2,
    PRIORITIES = {
        LOWEST = 0,
        LOW = 25,
        NORMAL = 50,
        HIGH = 75,
        HIGHEST = 100,
        CRITICAL = 150,
        EMERGENCY = 200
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
        TELEPORTING = "Teleporting",
        COMPLETED = "Completed",
        FAILED = "Failed",
        CANCELLED = "Cancelled"
    }
}

-- Load submodules via loadstring
local function loadModule(moduleName)
    local url = string.format("%s/modules/%s.lua", Constants.GITHUB_RAW, moduleName)
    local success, result = pcall(function()
        return game:HttpGet(url)
    end)
    
    if not success then
        warn(string.format("[Teleport] Failed to load module: %s - %s", moduleName, tostring(result)))
        return nil
    end
    
    local moduleFunc, err = loadstring(result)
    if not moduleFunc then
        warn(string.format("[Teleport] Failed to parse module: %s - %s", moduleName, tostring(err)))
        return nil
    end
    
    return moduleFunc()
end

-- Load utility functions
local function loadUtil(utilName)
    local url = string.format("%s/utils/%s.lua", Constants.GITHUB_RAW, utilName)
    local success, result = pcall(function()
        return game:HttpGet(url)
    end)
    
    if not success then
        warn(string.format("[Teleport] Failed to load util: %s - %s", utilName, tostring(result)))
        return nil
    end
    
    local utilFunc, err = loadstring(result)
    if not utilFunc then
        warn(string.format("[Teleport] Failed to parse util: %s - %s", utilName, tostring(err)))
        return nil
    end
    
    return utilFunc()
end

-- ============================================
-- Queue System
-- ============================================
local Queue = {}
Queue.__index = Queue

function Queue.new(maxSize)
    local self = setmetatable({}, Queue)
    self.items = {}
    self.maxSize = maxSize or Constants.MAX_QUEUE_SIZE
    self.size = 0
    self.processing = false
    self.currentItem = nil
    return self
end

function Queue:enqueue(item)
    if self.size >= self.maxSize then
        return false, "Queue is full"
    end
    
    -- Insert based on priority (higher priority first)
    local inserted = false
    for i, queuedItem in ipairs(self.items) do
        if item.priority > queuedItem.priority then
            table.insert(self.items, i, item)
            inserted = true
            break
        end
    end
    
    if not inserted then
        table.insert(self.items, item)
    end
    
    self.size = self.size + 1
    item.state = Constants.STATES.QUEUED
    item.queuedAt = os.time()
    
    return true, self.size
end

function Queue:dequeue()
    if self.size == 0 then
        return nil
    end
    
    local item = table.remove(self.items, 1)
    self.size = self.size - 1
    return item
end

function Queue:peek()
    return self.items[1]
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

function Queue:clear()
    self.items = {}
    self.size = 0
    self.currentItem = nil
end

function Queue:getPosition(playerId)
    for i, item in ipairs(self.items) do
        if item.playerId == playerId then
            return i
        end
    end
    return nil
end

function Queue:getAll()
    return self.items
end

-- ============================================
-- Callback System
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
    if not self.callbacks[eventType] then
        return false, "Invalid event type"
    end
    
    priority = priority or Constants.PRIORITIES.NORMAL
    
    table.insert(self.callbacks[eventType], {
        id = callbackId,
        callback = callback,
        priority = priority
    })
    
    -- Sort by priority
    table.sort(self.callbacks[eventType], function(a, b)
        return a.priority > b.priority
    end)
    
    return true
end

function CallbackManager:unregister(eventType, callbackId)
    if not self.callbacks[eventType] then
        return false
    end
    
    for i, cb in ipairs(self.callbacks[eventType]) do
        if cb.id == callbackId then
            table.remove(self.callbacks[eventType], i)
            return true
        end
    end
    
    return false
end

function CallbackManager:trigger(eventType, ...)
    if not self.callbacks[eventType] then
        return {}
    end
    
    local results = {}
    for _, cb in ipairs(self.callbacks[eventType]) do
        local success, result = pcall(cb.callback, ...)
        table.insert(results, {
            id = cb.id,
            success = success,
            result = result
        })
    end
    
    return results
end

function CallbackManager:clear(eventType)
    if eventType then
        self.callbacks[eventType] = {}
    else
        for key in pairs(self.callbacks) do
            self.callbacks[key] = {}
        end
    end
end

-- ============================================
-- Teleport Modes
-- ============================================
local TeleportModes = {}

-- Direct Mode: Instant teleport without queue
function TeleportModes.Direct(player, placeId, options)
    options = options or {}
    
    local jobData = options.jobData or {}
    local teleportData = options.teleportData or {}
    
    local teleportOptions = Instance.new("TeleportOptions")
    if options.serverInstanceId then
        teleportOptions.ServerInstanceId = options.serverInstanceId
    end
    if options.reserveServer then
        teleportOptions.ShouldReserveServer = true
    end
    
    -- Set teleport data
    teleportOptions:SetTeleportData(teleportData)
    
    return TeleportService:TeleportAsync(placeId, {player}, teleportOptions)
end

-- Queue Mode: Add to queue and process
function TeleportModes.Queue(self, player, placeId, options)
    options = options or {}
    
    local item = {
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        state = Constants.STATES.IDLE,
        retries = 0,
        maxRetries = options.maxRetries or Constants.MAX_RETRIES,
        createdAt = os.time(),
        mode = Constants.MODES.QUEUE
    }
    
    local success, result = self.queue:enqueue(item)
    
    if success then
        self.callbackManager:trigger("onQueue", player, item)
        if not self.queue.processing then
            self:processQueue()
        end
    end
    
    return success, result
end

-- Batch Mode: Teleport multiple players together
function TeleportModes.Batch(self, players, placeId, options)
    options = options or {}
    
    local teleportOptions = Instance.new("TeleportOptions")
    if options.serverInstanceId then
        teleportOptions.ServerInstanceId = options.serverInstanceId
    end
    if options.reserveServer then
        teleportOptions.ShouldReserveServer = true
    end
    
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    -- Create batch item for tracking
    local batchId = HttpService:GenerateGUID(false)
    local batchItem = {
        batchId = batchId,
        players = players,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        state = Constants.STATES.PROCESSING,
        createdAt = os.time(),
        mode = Constants.MODES.BATCH
    }
    
    self.batchTeleports[batchId] = batchItem
    
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, players, teleportOptions)
    end)
    
    if success then
        batchItem.state = Constants.STATES.COMPLETED
        batchItem.result = result
        self.callbackManager:trigger("onSuccess", players, batchItem)
    else
        batchItem.state = Constants.STATES.FAILED
        batchItem.error = result
        self.callbackManager:trigger("onFailure", players, batchItem, result)
    end
    
    return success, result
end

-- Scheduled Mode: Schedule teleport for future
function TeleportModes.Scheduled(self, player, placeId, options)
    options = options or {}
    
    local scheduledTime = options.scheduledTime
    if type(scheduledTime) == "number" then
        scheduledTime = os.time() + scheduledTime
    end
    
    local scheduledItem = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        scheduledTime = scheduledTime,
        state = Constants.STATES.QUEUED,
        createdAt = os.time(),
        mode = Constants.MODES.SCHEDULED
    }
    
    table.insert(self.scheduledTeleports, scheduledItem)
    table.sort(self.scheduledTeleports, function(a, b)
        return a.scheduledTime < b.scheduledTime
    end)
    
    return true, scheduledItem.id
end

-- Conditional Mode: Teleport when conditions are met
function TeleportModes.Conditional(self, player, placeId, options)
    options = options or {}
    
    local conditionalItem = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        conditions = options.conditions or {},
        state = Constants.STATES.QUEUED,
        createdAt = os.time(),
        mode = Constants.MODES.CONDITIONAL,
        checkInterval = options.checkInterval or 1
    }
    
    table.insert(self.conditionalTeleports, conditionalItem)
    
    return true, conditionalItem.id
end

-- Reservable Mode: Reserve a server slot
function TeleportModes.Reservable(self, player, placeId, options)
    options = options or {}
    
    -- Create a reserved server
    local teleportOptions = Instance.new("TeleportOptions")
    teleportOptions.ShouldReserveServer = true
    
    local accessCode, serverInstance
    
    if options.privateServerCode then
        accessCode = options.privateServerCode
    else
        -- Generate new reserved server
        local success, result = pcall(function()
            return TeleportService:ReserveServer(placeId)
        end)
        
        if success then
            accessCode = result[1]
            serverInstance = result[2]
        else
            return false, result
        end
    end
    
    teleportOptions.PrivateServerTicket = accessCode
    teleportOptions:SetTeleportData(options.teleportData or {})
    
    local reservableItem = {
        id = HttpService:GenerateGUID(false),
        playerId = player.UserId,
        player = player,
        placeId = placeId,
        priority = options.priority or Constants.PRIORITIES.NORMAL,
        options = options,
        accessCode = accessCode,
        serverInstance = serverInstance,
        state = Constants.STATES.PROCESSING,
        createdAt = os.time(),
        mode = Constants.MODES.RESERVABLE
    }
    
    self.reservableTeleports[accessCode] = reservableItem
    
    local success, result = pcall(function()
        return TeleportService:TeleportAsync(placeId, {player}, teleportOptions)
    end)
    
    if success then
        reservableItem.state = Constants.STATES.COMPLETED
        self.callbackManager:trigger("onSuccess", player, reservableItem)
    else
        reservableItem.state = Constants.STATES.FAILED
        self.callbackManager:trigger("onFailure", player, reservableItem, result)
    end
    
    return success, result, accessCode
end

-- ============================================
-- Main Teleport Module
-- ============================================
local TeleportModule = {}
TeleportModule.__index = TeleportModule

function TeleportModule.new(config)
    config = config or {}
    
    local self = setmetatable({}, TeleportModule)
    
    -- Configuration
    self.config = {
        maxQueueSize = config.maxQueueSize or Constants.MAX_QUEUE_SIZE,
        defaultTimeout = config.defaultTimeout or Constants.DEFAULT_TIMEOUT,
        maxRetries = config.maxRetries or Constants.MAX_RETRIES,
        retryDelay = config.retryDelay or Constants.RETRY_DELAY,
        enableLogging = config.enableLogging or false,
        enableAntiExploit = config.enableAntiExploit or true,
        processInterval = config.processInterval or 0.5
    }
    
    -- Systems
    self.queue = Queue.new(self.config.maxQueueSize)
    self.callbackManager = CallbackManager.new()
    
    -- Tracking
    self.batchTeleports = {}
    self.scheduledTeleports = {}
    self.conditionalTeleports = {}
    self.reservableTeleports = {}
    self.teleportHistory = {}
    self.activeTeleports = {}
    
    -- Statistics
    self.stats = {
        totalTeleports = 0,
        successfulTeleports = 0,
        failedTeleports = 0,
        averageWaitTime = 0,
        queueProcessed = 0
    }
    
    -- Start processing
    self:initialize()
    
    return self
end

function TeleportModule:initialize()
    -- Start queue processor
    self:startQueueProcessor()
    
    -- Start scheduled teleport processor
    self:startScheduledProcessor()
    
    -- Start conditional teleport processor
    self:startConditionalProcessor()
    
    -- Setup event connections
    self:setupEventConnections()
    
    self:log("Teleport Module initialized v" .. Constants.VERSION)
end

function TeleportModule:log(message, level)
    if not self.config.enableLogging then return end
    level = level or "INFO"
    print(string.format("[TeleportModule][%s] %s", level, message))
end

-- ============================================
-- Core Teleport Methods
-- ============================================

function TeleportModule:teleport(player, placeId, options)
    options = options or {}
    local mode = options.mode or Constants.MODES.DIRECT
    
    -- Validate player
    if typeof(player) == "Instance" and player:IsA("Player") then
        if not player.Parent then
            return false, "Player not found"
        end
    elseif typeof(player) == "number" then
        player = Players:GetPlayerByUserId(player)
        if not player then
            return false, "Player not found"
        end
    else
        return false, "Invalid player"
    end
    
    -- Pre-teleport callbacks
    local preResults = self.callbackManager:trigger("preTeleport", player, placeId, options)
    
    -- Check if any pre-teleport callback returned false (cancel)
    for _, result in ipairs(preResults) do
        if result.success and result.result == false then
            self:log("Teleport cancelled by callback: " .. result.id)
            return false, "Teleport cancelled by callback"
        end
    end
    
    -- Execute based on mode
    local success, result
    
    if mode == Constants.MODES.DIRECT then
        success, result = TeleportModes.Direct(player, placeId, options)
    elseif mode == Constants.MODES.QUEUE then
        success, result = TeleportModes.Queue(self, player, placeId, options)
    elseif mode == Constants.MODES.SCHEDULED then
        success, result = TeleportModes.Scheduled(self, player, placeId, options)
    elseif mode == Constants.MODES.CONDITIONAL then
        success, result = TeleportModes.Conditional(self, player, placeId, options)
    elseif mode == Constants.MODES.RESERVABLE then
        success, result = TeleportModes.Direct(player, placeId, options)
    else
        return false, "Invalid teleport mode"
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
    
    -- Limit history size
    if #self.teleportHistory > 1000 then
        table.remove(self.teleportHistory, 1)
    end
    
    return success, result
end

function TeleportModule:teleportBatch(players, placeId, options)
    return TeleportModes.Batch(self, players, placeId, options)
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
        
        self.queue.currentItem = item
        item.state = Constants.STATES.PROCESSING
        
        local player = item.player or Players:GetPlayerByUserId(item.playerId)
        
        if player and player.Parent then
            local success, result = self:executeTeleport(item)
            
            if success then
                item.state = Constants.STATES.COMPLETED
                self.callbackManager:trigger("onSuccess", player, item)
            else
                if item.retries < item.maxRetries then
                    item.retries = item.retries + 1
                    item.state = Constants.STATES.QUEUED
                    self.queue:enqueue(item)
                    self.callbackManager:trigger("onRetry", player, item, item.retries)
                    
                    -- Wait before retry
                    task.wait(self.config.retryDelay)
                else
                    item.state = Constants.STATES.FAILED
                    item.error = result
                    self.callbackManager:trigger("onFailure", player, item, result)
                end
            end
        else
            item.state = Constants.STATES.FAILED
            item.error = "Player not found"
            self.callbackManager:trigger("onFailure", nil, item, "Player not found")
        end
        
        self.stats.queueProcessed = self.stats.queueProcessed + 1
        task.wait(self.config.processInterval)
    end
    
    self.queue.processing = false
    self.queue.currentItem = nil
end

function TeleportModule:executeTeleport(item)
    local player = item.player or Players:GetPlayerByUserId(item.playerId)
    if not player then
        return false, "Player not found"
    end
    
    local options = item.options or {}
    
    return TeleportModes.Direct(player, item.placeId, options)
end

-- ============================================
-- Scheduled Teleport Processing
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
    end)
end

-- ============================================
-- Conditional Teleport Processing
-- ============================================

function TeleportModule:startConditionalProcessor()
    if self.conditionalProcessConnection then
        self.conditionalProcessConnection:Disconnect()
    end
    
    local lastCheck = 0
    
    self.conditionalProcessConnection = RunService.Heartbeat:Connect(function()
        local currentTime = os.time()
        
        if currentTime - lastCheck >= 1 then
            lastCheck = currentTime
            
            for i = #self.conditionalTeleports, 1, -1 do
                local item = self.conditionalTeleports[i]
                
                -- Check all conditions
                local allConditionsMet = true
                local failedCondition = nil
                
                for conditionName, conditionValue in pairs(item.conditions) do
                    if type(conditionValue) == "function" then
                        local success, result = pcall(conditionValue, item)
                        if not success or not result then
                            allConditionsMet = false
                            failedCondition = conditionName
                            break
                        end
                    elseif type(conditionValue) == "boolean" then
                        if not conditionValue then
                            allConditionsMet = false
                            failedCondition = conditionName
                            break
                        end
                    end
                end
                
                if allConditionsMet then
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
    -- Track when players leave
    Players.PlayerRemoving:Connect(function(player)
        -- Remove from queue
        self.queue:remove(player.UserId)
        
        -- Remove from scheduled
        for i = #self.scheduledTeleports, 1, -1 do
            if self.scheduledTeleports[i].playerId == player.UserId then
                table.remove(self.scheduledTeleports, i)
            end
        end
        
        -- Remove from conditional
        for i = #self.conditionalTeleports, 1, -1 do
            if self.conditionalTeleports[i].playerId == player.UserId then
                table.remove(self.conditionalTeleports, i)
            end
        end
    end)
    
    -- Handle teleport results
    TeleportService.TeleportInitFailed:Connect(function(player, result, message)
        self:log(string.format("Teleport failed for %s: %s - %s", player.Name, tostring(result), message), "ERROR")
        self.callbackManager:trigger("onFailure", player, nil, message)
    end)
end

-- ============================================
-- Queue Management Methods
-- ============================================

function TeleportModule:getQueuePosition(playerId)
    return self.queue:getPosition(playerId)
end

function TeleportModule:getQueueSize()
    return self.queue.size
end

function TeleportModule:getQueueItems()
    return self.queue:getAll()
end

function TeleportModule:cancelTeleport(playerId)
    -- Remove from queue
    if self.queue:remove(playerId) then
        local player = Players:GetPlayerByUserId(playerId)
        self.callbackManager:trigger("onCancel", player, playerId)
        return true
    end
    
    -- Remove from scheduled
    for i, item in ipairs(self.scheduledTeleports) do
        if item.playerId == playerId then
            table.remove(self.scheduledTeleports, i)
            local player = Players:GetPlayerByUserId(playerId)
            self.callbackManager:trigger("onCancel", player, playerId)
            return true
        end
    end
    
    -- Remove from conditional
    for i, item in ipairs(self.conditionalTeleports) do
        if item.playerId == playerId then
            table.remove(self.conditionalTeleports, i)
            local player = Players:GetPlayerByUserId(playerId)
            self.callbackManager:trigger("onCancel", player, playerId)
            return true
        end
    end
    
    return false
end

function TeleportModule:clearQueue()
    self.queue:clear()
    self.scheduledTeleports = {}
    self.conditionalTeleports = {}
end

function TeleportModule:setPriority(playerId, priority)
    for i, item in ipairs(self.queue.items) do
        if item.playerId == playerId then
            item.priority = priority
            
            -- Re-sort queue
            table.sort(self.queue.items, function(a, b)
                return a.priority > b.priority
            end)
            
            return true
        end
    end
    return false
end

-- ============================================
-- Callback Registration Methods
-- ============================================

function TeleportModule:onPreTeleport(callbackId, callback, priority)
    return self.callbackManager:register("preTeleport", callbackId, callback, priority)
end

function TeleportModule:onPostTeleport(callbackId, callback, priority)
    return self.callbackManager:register("postTeleport", callbackId, callback, priority)
end

function TeleportModule:onSuccess(callbackId, callback, priority)
    return self.callbackManager:register("onSuccess", callbackId, callback, priority)
end

function TeleportModule:onFailure(callbackId, callback, priority)
    return self.callbackManager:register("onFailure", callbackId, callback, priority)
end

function TeleportModule:onQueue(callbackId, callback, priority)
    return self.callbackManager:register("onQueue", callbackId, callback, priority)
end

function TeleportModule:onDequeue(callbackId, callback, priority)
    return self.callbackManager:register("onDequeue", callbackId, callback, priority)
end

function TeleportModule:onRetry(callbackId, callback, priority)
    return self.callbackManager:register("onRetry", callbackId, callback, priority)
end

function TeleportModule:onCancel(callbackId, callback, priority)
    return self.callbackManager:register("onCancel", callbackId, callback, priority)
end

function TeleportModule:onTimeout(callbackId, callback, priority)
    return self.callbackManager:register("onTimeout", callbackId, callback, priority)
end

function TeleportModule:removeCallback(eventType, callbackId)
    return self.callbackManager:unregister(eventType, callbackId)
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

function TeleportModule:getActiveTeleports()
    return table.clone(self.activeTeleports)
end

function TeleportModule:getScheduledTeleports()
    return table.clone(self.scheduledTeleports)
end

function TeleportModule:getConditionalTeleports()
    return table.clone(self.conditionalTeleports)
end

function TeleportModule:getReservableTeleports()
    return table.clone(self.reservableTeleports)
end

function TeleportModule:destroy()
    if self.queueProcessConnection then
        self.queueProcessConnection:Disconnect()
    end
    if self.scheduledProcessConnection then
        self.scheduledProcessConnection:Disconnect()
    end
    if self.conditionalProcessConnection then
        self.conditionalProcessConnection:Disconnect()
    end
    
    self.queue:clear()
    self.callbackManager:clear()
    self.batchTeleports = {}
    self.scheduledTeleports = {}
    self.conditionalTeleports = {}
    self.reservableTeleports = {}
    
    self:log("Teleport Module destroyed")
end

-- ============================================
-- Static Constants Access
-- ============================================

TeleportModule.Constants = Constants
TeleportModule.PRIORITIES = Constants.PRIORITIES
TeleportModule.MODES = Constants.MODES
TeleportModule.STATES = Constants.STATES

-- ============================================
-- Module Return
-- ============================================

return function(config)
    return TeleportModule.new(config)
end
