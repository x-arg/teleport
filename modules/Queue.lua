--[[
    Queue Module - Priority Queue System for Teleportation
    Part of the Teleport Module by x-arg
    
    Features:
    - Priority-based queue ordering
    - Max size control
    - Player position tracking
    - Queue statistics
]]

local Queue = {}
Queue.__index = Queue

-- Queue item states
local STATES = {
    IDLE = "Idle",
    QUEUED = "Queued",
    PROCESSING = "Processing",
    COMPLETED = "Completed",
    FAILED = "Failed",
    CANCELLED = "Cancelled"
}

-- Default configuration
local DEFAULT_CONFIG = {
    maxSize = 100,
    enableStats = true,
    onEnqueue = nil,
    onDequeue = nil,
    onRemove = nil,
    onClear = nil
}

function Queue.new(config)
    config = config or {}
    
    local self = setmetatable({}, Queue)
    
    -- Merge config with defaults
    self.config = {}
    for key, value in pairs(DEFAULT_CONFIG) do
        self.config[key] = config[key] or value
    end
    
    -- Queue storage
    self.items = {}
    self.size = 0
    
    -- Processing state
    self.processing = false
    self.currentItem = nil
    self.paused = false
    
    -- Statistics
    self.stats = {
        totalEnqueued = 0,
        totalDequeued = 0,
        totalRemoved = 0,
        totalCleared = 0,
        averageWaitTime = 0,
        peakSize = 0
    }
    
    -- Priority tiers for easier management
    self.priorityTiers = {
        EMERGENCY = { min = 200, max = 255 },
        CRITICAL = { min = 150, max = 199 },
        HIGH = { min = 100, max = 149 },
        NORMAL = { min = 50, max = 99 },
        LOW = { min = 1, max = 49 },
        LOWEST = { min = 0, max = 0 }
    }
    
    return self
end

-- ============================================
-- Core Queue Operations
-- ============================================

function Queue:enqueue(item)
    -- Validate item
    if type(item) ~= "table" then
        return false, "Item must be a table"
    end
    
    if not item.playerId and not item.player then
        return false, "Item must have playerId or player"
    end
    
    -- Ensure playerId
    if item.player and not item.playerId then
        item.playerId = item.player.UserId
    end
    
    -- Check max size
    if self.size >= self.config.maxSize then
        return false, "Queue is full"
    end
    
    -- Check for duplicate
    if self:hasPlayer(item.playerId) then
        return false, "Player already in queue"
    end
    
    -- Set default priority
    item.priority = item.priority or 50
    
    -- Set timestamps
    item.enqueuedAt = os.time()
    item.state = STATES.QUEUED
    
    -- Find insertion point based on priority
    local insertIndex = 1
    for i, queuedItem in ipairs(self.items) do
        if item.priority > queuedItem.priority then
            insertIndex = i
            break
        end
        insertIndex = i + 1
    end
    
    -- Insert item
    table.insert(self.items, insertIndex, item)
    self.size = self.size + 1
    
    -- Update stats
    self.stats.totalEnqueued = self.stats.totalEnqueued + 1
    self.stats.peakSize = math.max(self.stats.peakSize, self.size)
    
    -- Trigger callback
    if self.config.onEnqueue then
        pcall(self.config.onEnqueue, item)
    end
    
    return true, insertIndex
end

function Queue:dequeue()
    if self.size == 0 then
        return nil
    end
    
    if self.paused then
        return nil, "Queue is paused"
    end
    
    local item = table.remove(self.items, 1)
    self.size = self.size - 1
    
    -- Calculate wait time
    if item.enqueuedAt then
        item.waitTime = os.time() - item.enqueuedAt
        self:updateAverageWaitTime(item.waitTime)
    end
    
    item.state = STATES.PROCESSING
    self.currentItem = item
    
    -- Update stats
    self.stats.totalDequeued = self.stats.totalDequeued + 1
    
    -- Trigger callback
    if self.config.onDequeue then
        pcall(self.config.onDequeue, item)
    end
    
    return item
end

function Queue:peek()
    return self.items[1]
end

function Queue:peekAt(index)
    return self.items[index]
end

-- ============================================
-- Removal Operations
-- ============================================

function Queue:remove(playerId)
    for i, item in ipairs(self.items) do
        if item.playerId == playerId then
            table.remove(self.items, i)
            self.size = self.size - 1
            item.state = STATES.CANCELLED
            
            -- Update stats
            self.stats.totalRemoved = self.stats.totalRemoved + 1
            
            -- Trigger callback
            if self.config.onRemove then
                pcall(self.config.onRemove, item)
            end
            
            return true, item
        end
    end
    return false, "Player not found in queue"
end

function Queue:removeAtIndex(index)
    if index < 1 or index > self.size then
        return false, "Invalid index"
    end
    
    local item = table.remove(self.items, index)
    self.size = self.size - 1
    item.state = STATES.CANCELLED
    
    -- Update stats
    self.stats.totalRemoved = self.stats.totalRemoved + 1
    
    -- Trigger callback
    if self.config.onRemove then
        pcall(self.config.onRemove, item)
    end
    
    return true, item
end

function Queue:clear()
    local clearedCount = self.size
    
    self.items = {}
    self.size = 0
    self.currentItem = nil
    
    -- Update stats
    self.stats.totalCleared = self.stats.totalCleared + clearedCount
    
    -- Trigger callback
    if self.config.onClear then
        pcall(self.config.onClear, clearedCount)
    end
    
    return clearedCount
end

-- ============================================
-- Query Operations
-- ============================================

function Queue:getPosition(playerId)
    for i, item in ipairs(self.items) do
        if item.playerId == playerId then
            return i
        end
    end
    return nil
end

function Queue:hasPlayer(playerId)
    return self:getPosition(playerId) ~= nil
end

function Queue:get(playerId)
    for _, item in ipairs(self.items) do
        if item.playerId == playerId then
            return item
        end
    end
    return nil
end

function Queue:getAll()
    return table.clone(self.items)
end

function Queue:getByPriority(priority)
    local results = {}
    for _, item in ipairs(self.items) do
        if item.priority == priority then
            table.insert(results, item)
        end
    end
    return results
end

function Queue:getByPriorityRange(minPriority, maxPriority)
    local results = {}
    for _, item in ipairs(self.items) do
        if item.priority >= minPriority and item.priority <= maxPriority then
            table.insert(results, item)
        end
    end
    return results
end

function Queue:getByTier(tierName)
    local tier = self.priorityTiers[tierName]
    if not tier then
        return {}
    end
    return self:getByPriorityRange(tier.min, tier.max)
end

-- ============================================
-- Modification Operations
-- ============================================

function Queue:setPriority(playerId, newPriority)
    local item = self:get(playerId)
    if not item then
        return false, "Player not found in queue"
    end
    
    local oldPriority = item.priority
    item.priority = newPriority
    
    -- Re-sort the queue
    table.sort(self.items, function(a, b)
        return a.priority > b.priority
    end)
    
    return true, {
        oldPriority = oldPriority,
        newPriority = newPriority,
        newPosition = self:getPosition(playerId)
    }
end

function Queue:moveToFront(playerId)
    local item = self:get(playerId)
    if not item then
        return false, "Player not found in queue"
    end
    
    -- Set to highest priority
    return self:setPriority(playerId, 255)
end

function Queue:moveToBack(playerId)
    local item = self:get(playerId)
    if not item then
        return false, "Player not found in queue"
    end
    
    -- Set to lowest priority
    return self:setPriority(playerId, 0)
end

-- ============================================
-- Processing Control
-- ============================================

function Queue:startProcessing()
    self.processing = true
end

function Queue:stopProcessing()
    self.processing = false
end

function Queue:pause()
    self.paused = true
end

function Queue:resume()
    self.paused = false
end

function Queue:isPaused()
    return self.paused
end

function Queue:isProcessing()
    return self.processing
end

function Queue:getCurrentItem()
    return self.currentItem
end

-- ============================================
-- Statistics
-- ============================================

function Queue:updateAverageWaitTime(waitTime)
    if self.stats.totalDequeued == 1 then
        self.stats.averageWaitTime = waitTime
    else
        self.stats.averageWaitTime = (
            self.stats.averageWaitTime * (self.stats.totalDequeued - 1) + waitTime
        ) / self.stats.totalDequeued
    end
end

function Queue:getStats()
    return table.clone(self.stats)
end

function Queue:getSize()
    return self.size
end

function Queue:getMaxSize()
    return self.config.maxSize
end

function Queue:isFull()
    return self.size >= self.config.maxSize
end

function Queue:isEmpty()
    return self.size == 0
end

function Queue:getRemainingCapacity()
    return self.config.maxSize - self.size
end

-- ============================================
-- Utility Methods
-- ============================================

function Queue:forEach(callback)
    for i, item in ipairs(self.items) do
        callback(item, i)
    end
end

function Queue:filter(predicate)
    local results = {}
    for _, item in ipairs(self.items) do
        if predicate(item) then
            table.insert(results, item)
        end
    end
    return results
end

function Queue:find(predicate)
    for _, item in ipairs(self.items) do
        if predicate(item) then
            return item
        end
    end
    return nil
end

function Queue:count(predicate)
    if not predicate then
        return self.size
    end
    
    local count = 0
    for _, item in ipairs(self.items) do
        if predicate(item) then
            count = count + 1
        end
    end
    return count
end

function Queue:toArray()
    return table.clone(self.items)
end

function Queue:toDataTable()
    local dataTable = {}
    for i, item in ipairs(self.items) do
        dataTable[i] = {
            playerId = item.playerId,
            priority = item.priority,
            state = item.state,
            waitTime = item.enqueuedAt and (os.time() - item.enqueuedAt) or 0,
            enqueuedAt = item.enqueuedAt
        }
    end
    return dataTable
end

-- ============================================
-- Export
-- ============================================

return function(config)
    return Queue.new(config)
end
