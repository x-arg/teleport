--[[
    Callback Module - Event Callback System for Teleportation
    Part of the Teleport Module by x-arg
    
    Features:
    - Pre/Post teleport callbacks
    - Priority-ordered callback execution
    - Async callback support
    - Callback chains and pipelines
    - Error handling and recovery
]]

local Callback = {}
Callback.__index = Callback

-- Event types
local EVENTS = {
    -- Teleport lifecycle events
    PRE_TELEPORT = "preTeleport",
    POST_TELEPORT = "postTeleport",
    ON_SUCCESS = "onSuccess",
    ON_FAILURE = "onFailure",
    
    -- Queue events
    ON_QUEUE = "onQueue",
    ON_DEQUEUE = "onDequeue",
    ON_REQUEUE = "onRequeue",
    
    -- State events
    ON_RETRY = "onRetry",
    ON_CANCEL = "onCancel",
    ON_TIMEOUT = "onTimeout",
    
    -- Player events
    ON_PLAYER_JOIN = "onPlayerJoin",
    ON_PLAYER_LEAVE = "onPlayerLeave",
    
    -- System events
    ON_INIT = "onInit",
    ON_DESTROY = "onDestroy",
    ON_ERROR = "onError",
    
    -- Custom events
    CUSTOM = "custom"
}

-- Default configuration
local DEFAULT_CONFIG = {
    maxCallbacksPerEvent = 50,
    enableLogging = false,
    stopOnError = false,
    timeoutDuration = 5,
    retryFailedCallbacks = false,
    maxRetries = 3
}

function Callback.new(config)
    config = config or {}
    
    local self = setmetatable({}, Callback)
    
    -- Merge config with defaults
    self.config = {}
    for key, value in pairs(DEFAULT_CONFIG) do
        self.config[key] = config[key] or value
    end
    
    -- Callback storage
    self.callbacks = {}
    for eventName in pairs(EVENTS) do
        self.callbacks[EVENTS[eventName]] = {}
    end
    
    -- Callback metadata
    self.metadata = {}
    
    -- Execution history
    self.history = {}
    self.maxHistorySize = 500
    
    -- Statistics
    self.stats = {
        totalCalls = 0,
        successfulCalls = 0,
        failedCalls = 0,
        averageExecutionTime = 0
    }
    
    return self
end

-- ============================================
-- Callback Registration
-- ============================================

function Callback:register(eventName, callbackId, callback, options)
    options = options or {}
    
    -- Validate event
    if not self.callbacks[eventName] then
        return false, "Invalid event name"
    end
    
    -- Validate callback
    if type(callback) ~= "function" then
        return false, "Callback must be a function"
    end
    
    -- Validate ID
    if not callbackId or type(callbackId) ~= "string" then
        return false, "Invalid callback ID"
    end
    
    -- Check if already registered
    if self:get(eventName, callbackId) then
        return false, "Callback ID already registered"
    end
    
    -- Check max callbacks
    if #self.callbacks[eventName] >= self.config.maxCallbacksPerEvent then
        return false, "Maximum callbacks reached for this event"
    end
    
    -- Create callback entry
    local entry = {
        id = callbackId,
        callback = callback,
        priority = options.priority or 50,
        once = options.once or false,
        async = options.async or false,
        timeout = options.timeout or self.config.timeoutDuration,
        retryCount = 0,
        maxRetries = options.maxRetries or self.config.maxRetries,
        enabled = true,
        createdAt = os.time(),
        description = options.description or "",
        tags = options.tags or {}
    }
    
    -- Insert and sort by priority
    table.insert(self.callbacks[eventName], entry)
    table.sort(self.callbacks[eventName], function(a, b)
        return a.priority > b.priority
    end)
    
    -- Store metadata
    self.metadata[callbackId] = {
        event = eventName,
        registeredAt = os.time(),
        callCount = 0,
        lastCallTime = nil
    }
    
    self:log("Registered callback: " .. callbackId .. " for event: " .. eventName)
    
    return true, callbackId
end

function Callback:unregister(eventName, callbackId)
    if not self.callbacks[eventName] then
        return false, "Invalid event name"
    end
    
    for i, entry in ipairs(self.callbacks[eventName]) do
        if entry.id == callbackId then
            table.remove(self.callbacks[eventName], i)
            self.metadata[callbackId] = nil
            self:log("Unregistered callback: " .. callbackId)
            return true
        end
    end
    
    return false, "Callback not found"
end

function Callback:get(eventName, callbackId)
    if not self.callbacks[eventName] then
        return nil
    end
    
    for _, entry in ipairs(self.callbacks[eventName]) do
        if entry.id == callbackId then
            return entry
        end
    end
    
    return nil
end

function Callback:getAll(eventName)
    if not eventName then
        local all = {}
        for event, callbacks in pairs(self.callbacks) do
            all[event] = table.clone(callbacks)
        end
        return all
    end
    
    if not self.callbacks[eventName] then
        return {}
    end
    
    return table.clone(self.callbacks[eventName])
end

-- ============================================
-- Callback Execution
-- ============================================

function Callback:trigger(eventName, ...)
    if not self.callbacks[eventName] then
        return {}
    end
    
    local args = { ... }
    local results = {}
    local callbacksToRemove = {}
    
    for i, entry in ipairs(self.callbacks[eventName]) do
        if entry.enabled then
            local startTime = os.clock()
            local success, result
            
            if entry.async then
                -- Async execution
                task.spawn(function()
                    self:executeCallback(entry, args)
                end)
                success = true
                result = nil
            else
                -- Sync execution
                success, result = self:executeCallback(entry, args)
            end
            
            local executionTime = os.clock() - startTime
            
            -- Update stats
            self:updateStats(success, executionTime)
            
            -- Record result
            table.insert(results, {
                id = entry.id,
                success = success,
                result = result,
                executionTime = executionTime
            })
            
            -- Record in history
            self:recordHistory(eventName, entry.id, success, result, executionTime)
            
            -- Update metadata
            if self.metadata[entry.id] then
                self.metadata[entry.id].callCount = self.metadata[entry.id].callCount + 1
                self.metadata[entry.id].lastCallTime = os.time()
            end
            
            -- Handle once callbacks
            if entry.once then
                table.insert(callbacksToRemove, { event = eventName, id = entry.id })
            end
            
            -- Handle errors with stopOnError
            if not success and self.config.stopOnError then
                break
            end
        end
    end
    
    -- Remove once callbacks
    for _, toRemove in ipairs(callbacksToRemove) do
        self:unregister(toRemove.event, toRemove.id)
    end
    
    return results
end

function Callback:triggerAsync(eventName, ...)
    local args = { ... }
    
    task.spawn(function()
        self:trigger(eventName, unpack(args))
    end)
end

function Callback:executeCallback(entry, args)
    local success, result
    
    if entry.timeout and entry.timeout > 0 then
        -- Execute with timeout
        local thread = coroutine.create(function()
            return entry.callback(unpack(args))
        end)
        
        local startTime = os.clock()
        
        while coroutine.status(thread) ~= "dead" do
            if os.clock() - startTime > entry.timeout then
                return false, "Callback timeout"
            end
            
            local ok, returnValue = coroutine.resume(thread)
            if not ok then
                return false, returnValue
            end
            
            task.wait()
        end
        
        success = true
        result = nil
    else
        -- Execute normally
        success, result = pcall(entry.callback, unpack(args))
    end
    
    -- Handle retries on failure
    if not success and self.config.retryFailedCallbacks then
        if entry.retryCount < entry.maxRetries then
            entry.retryCount = entry.retryCount + 1
            self:log("Retrying callback: " .. entry.id .. " (attempt " .. entry.retryCount .. ")")
            task.wait(0.5)
            return self:executeCallback(entry, args)
        end
    end
    
    -- Reset retry count on success
    if success then
        entry.retryCount = 0
    end
    
    return success, result
end

-- ============================================
-- Callback Control
-- ============================================

function Callback:enable(eventName, callbackId)
    local entry = self:get(eventName, callbackId)
    if entry then
        entry.enabled = true
        return true
    end
    return false
end

function Callback:disable(eventName, callbackId)
    local entry = self:get(eventName, callbackId)
    if entry then
        entry.enabled = false
        return true
    end
    return false
end

function Callback:toggle(eventName, callbackId)
    local entry = self:get(eventName, callbackId)
    if entry then
        entry.enabled = not entry.enabled
        return true, entry.enabled
    end
    return false
end

function Callback:isEnabled(eventName, callbackId)
    local entry = self:get(eventName, callbackId)
    return entry and entry.enabled
end

function Callback:setPriority(eventName, callbackId, priority)
    local entry = self:get(eventName, callbackId)
    if entry then
        entry.priority = priority
        
        -- Re-sort
        table.sort(self.callbacks[eventName], function(a, b)
            return a.priority > b.priority
        end)
        
        return true
    end
    return false
end

-- ============================================
-- Batch Operations
-- ============================================

function Callback:registerMultiple(eventName, callbacks)
    local registered = {}
    local failed = {}
    
    for callbackId, data in pairs(callbacks) do
        local success, result = self:register(
            eventName,
            callbackId,
            data.callback,
            data.options
        )
        
        if success then
            registered[callbackId] = true
        else
            failed[callbackId] = result
        end
    end
    
    return registered, failed
end

function Callback:unregisterAll(eventName)
    if eventName then
        if self.callbacks[eventName] then
            for _, entry in ipairs(self.callbacks[eventName]) do
                self.metadata[entry.id] = nil
            end
            self.callbacks[eventName] = {}
        end
    else
        for event in pairs(self.callbacks) do
            self:unregisterAll(event)
        end
    end
    
    return true
end

function Callback:disableAll(eventName)
    if not self.callbacks[eventName] then
        return false
    end
    
    for _, entry in ipairs(self.callbacks[eventName]) do
        entry.enabled = false
    end
    
    return true
end

function Callback:enableAll(eventName)
    if not self.callbacks[eventName] then
        return false
    end
    
    for _, entry in ipairs(self.callbacks[eventName]) do
        entry.enabled = true
    end
    
    return true
end

-- ============================================
-- Callback Chains
-- ============================================

function Callback:createChain(eventName, chainId, callbacks, options)
    options = options or {}
    
    -- Store chain configuration
    local chainConfig = {
        id = chainId,
        event = eventName,
        callbacks = callbacks,
        stopOnFailure = options.stopOnFailure or false,
        parallel = options.parallel or false,
        timeout = options.timeout or 30
    }
    
    -- Register as a single callback
    return self:register(eventName, chainId, function(...)
        local args = { ... }
        local results = {}
        
        if chainConfig.parallel then
            -- Execute in parallel
            local threads = {}
            for i, cbData in ipairs(chainConfig.callbacks) do
                table.insert(threads, task.spawn(function()
                    local success, result = pcall(cbData.callback, unpack(args))
                    results[i] = { success = success, result = result }
                end))
            end
            
            -- Wait for all to complete
            for _, thread in ipairs(threads) do
                task.wait()
            end
        else
            -- Execute sequentially
            for i, cbData in ipairs(chainConfig.callbacks) do
                local success, result = pcall(cbData.callback, unpack(args))
                results[i] = { success = success, result = result }
                
                if not success and chainConfig.stopOnFailure then
                    break
                end
            end
        end
        
        return results
    end, options)
end

-- ============================================
-- Statistics and History
-- ============================================

function Callback:updateStats(success, executionTime)
    self.stats.totalCalls = self.stats.totalCalls + 1
    
    if success then
        self.stats.successfulCalls = self.stats.successfulCalls + 1
    else
        self.stats.failedCalls = self.stats.failedCalls + 1
    end
    
    -- Update average execution time
    if self.stats.totalCalls == 1 then
        self.stats.averageExecutionTime = executionTime
    else
        self.stats.averageExecutionTime = (
            self.stats.averageExecutionTime * (self.stats.totalCalls - 1) + executionTime
        ) / self.stats.totalCalls
    end
end

function Callback:recordHistory(eventName, callbackId, success, result, executionTime)
    table.insert(self.history, {
        event = eventName,
        callbackId = callbackId,
        success = success,
        result = type(result) == "string" and result or type(result),
        executionTime = executionTime,
        timestamp = os.time()
    })
    
    -- Limit history size
    if #self.history > self.maxHistorySize then
        table.remove(self.history, 1)
    end
end

function Callback:getHistory(limit)
    limit = limit or 100
    
    local history = {}
    local startIdx = math.max(1, #self.history - limit + 1)
    
    for i = startIdx, #self.history do
        table.insert(history, self.history[i])
    end
    
    return history
end

function Callback:getStats()
    return table.clone(self.stats)
end

function Callback:getMetadata(callbackId)
    if callbackId then
        return self.metadata[callbackId]
    end
    return table.clone(self.metadata)
end

function Callback:getCallbackCount(eventName)
    if eventName then
        return self.callbacks[eventName] and #self.callbacks[eventName] or 0
    end
    
    local total = 0
    for _, callbacks in pairs(self.callbacks) do
        total = total + #callbacks
    end
    return total
end

-- ============================================
-- Utility Methods
-- ============================================

function Callback:log(message)
    if self.config.enableLogging then
        print("[CallbackModule] " .. message)
    end
end

function Callback:has(eventName, callbackId)
    return self:get(eventName, callbackId) ~= nil
end

function Callback:getEvents()
    local events = {}
    for eventName in pairs(self.callbacks) do
        table.insert(events, eventName)
    end
    return events
end

function Callback:clearHistory()
    self.history = {}
    return true
end

function Callback:resetStats()
    self.stats = {
        totalCalls = 0,
        successfulCalls = 0,
        failedCalls = 0,
        averageExecutionTime = 0
    }
    return true
end

-- ============================================
-- Export
-- ============================================

-- Static access to events
Callback.EVENTS = EVENTS

return function(config)
    return Callback.new(config)
end
