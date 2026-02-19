--[[
    Priority Module - Priority System for Teleportation
    Part of the Teleport Module by x-arg
    
    Features:
    - Predefined priority levels
    - Custom priority tiers
    - Priority validation
    - Priority modifiers
]]

local Priority = {}
Priority.__index = Priority

-- Predefined priority levels
local LEVELS = {
    EMERGENCY = 255,    -- System critical, immediate processing
    URGENT = 200,       -- Admin/VIP urgent needs
    CRITICAL = 150,     -- Important gameplay events
    HIGH = 100,         -- Premium/VIP players
    ELEVATED = 75,      -- Special events/promotions
    NORMAL = 50,        -- Default for all players
    LOW = 25,           -- Background tasks
    LOWEST = 0,         -- Deferred processing
    BACKGROUND = -1     -- Non-essential, batch processing
}

-- Priority tier definitions
local TIERS = {
    SYSTEM = {
        name = "System",
        min = 200,
        max = 255,
        color = Color3.fromRGB(255, 0, 0),
        description = "System critical operations"
    },
    PREMIUM = {
        name = "Premium",
        min = 100,
        max = 199,
        color = Color3.fromRGB(255, 170, 0),
        description = "Premium and VIP players"
    },
    STANDARD = {
        name = "Standard",
        min = 50,
        max = 99,
        color = Color3.fromRGB(0, 255, 0),
        description = "Standard player teleportation"
    },
    DEFERRED = {
        name = "Deferred",
        min = 0,
        max = 49,
        color = Color3.fromRGB(128, 128, 128),
        description = "Low priority, deferred processing"
    }
}

-- Default configuration
local DEFAULT_CONFIG = {
    defaultPriority = LEVELS.NORMAL,
    maxPriority = 255,
    minPriority = 0,
    enableModifiers = true,
    enableValidation = true
}

function Priority.new(config)
    config = config or {}
    
    local self = setmetatable({}, Priority)
    
    -- Merge config with defaults
    self.config = {}
    for key, value in pairs(DEFAULT_CONFIG) do
        self.config[key] = config[key] or value
    end
    
    -- Store levels and tiers
    self.levels = table.clone(LEVELS)
    self.tiers = table.clone(TIERS)
    
    -- Custom tiers
    self.customTiers = {}
    
    -- Priority modifiers
    self.modifiers = {}
    self.playerModifiers = {}
    
    -- Priority history for auditing
    self.history = {}
    self.maxHistorySize = 1000
    
    return self
end

-- ============================================
-- Priority Level Methods
-- ============================================

function Priority:getLevel(levelName)
    return self.levels[levelName]
end

function Priority:getAllLevels()
    return table.clone(self.levels)
end

function Priority:setLevel(levelName, value)
    if type(value) ~= "number" or value < self.config.minPriority or value > self.config.maxPriority then
        return false, "Invalid priority value"
    end
    
    self.levels[levelName] = value
    return true
end

function Priority:addLevel(levelName, value)
    if self.levels[levelName] then
        return false, "Level already exists"
    end
    
    return self:setLevel(levelName, value)
end

function Priority:removeLevel(levelName)
    if not self.levels[levelName] then
        return false, "Level does not exist"
    end
    
    self.levels[levelName] = nil
    return true
end

-- ============================================
-- Priority Tier Methods
-- ============================================

function Priority:getTier(tierName)
    return self.tiers[tierName] or self.customTiers[tierName]
end

function Priority:getAllTiers()
    local allTiers = table.clone(self.tiers)
    for name, tier in pairs(self.customTiers) do
        allTiers[name] = tier
    end
    return allTiers
end

function Priority:addTier(tierName, config)
    if self.tiers[tierName] or self.customTiers[tierName] then
        return false, "Tier already exists"
    end
    
    if not config.min or not config.max then
        return false, "Tier must have min and max values"
    end
    
    self.customTiers[tierName] = {
        name = config.name or tierName,
        min = config.min,
        max = config.max,
        color = config.color or Color3.fromRGB(255, 255, 255),
        description = config.description or ""
    }
    
    return true
end

function Priority:removeTier(tierName)
    if self.tiers[tierName] then
        return false, "Cannot remove built-in tier"
    end
    
    if not self.customTiers[tierName] then
        return false, "Tier does not exist"
    end
    
    self.customTiers[tierName] = nil
    return true
end

function Priority:getTierForPriority(priority)
    -- Check custom tiers first
    for _, tier in pairs(self.customTiers) do
        if priority >= tier.min and priority <= tier.max then
            return tier
        end
    end
    
    -- Check built-in tiers
    for _, tier in pairs(self.tiers) do
        if priority >= tier.min and priority <= tier.max then
            return tier
        end
    end
    
    return nil
end

-- ============================================
-- Priority Validation
-- ============================================

function Priority:validate(priority)
    if not self.config.enableValidation then
        return true
    end
    
    if type(priority) ~= "number" then
        return false, "Priority must be a number"
    end
    
    if priority < self.config.minPriority or priority > self.config.maxPriority then
        return false, string.format("Priority must be between %d and %d", 
            self.config.minPriority, self.config.maxPriority)
    end
    
    return true
end

function Priority:normalize(priority)
    if type(priority) ~= "number" then
        return self.config.defaultPriority
    end
    
    return math.clamp(priority, self.config.minPriority, self.config.maxPriority)
end

-- ============================================
-- Priority Modifiers
-- ============================================

function Priority:addModifier(modifierName, modifierFunc)
    if type(modifierFunc) ~= "function" then
        return false, "Modifier must be a function"
    end
    
    self.modifiers[modifierName] = modifierFunc
    return true
end

function Priority:removeModifier(modifierName)
    self.modifiers[modifierName] = nil
    return true
end

function Priority:setPlayerModifier(playerId, modifierName, value)
    if not self.playerModifiers[playerId] then
        self.playerModifiers[playerId] = {}
    end
    
    self.playerModifiers[playerId][modifierName] = value
    return true
end

function Priority:removePlayerModifier(playerId, modifierName)
    if self.playerModifiers[playerId] then
        self.playerModifiers[playerId][modifierName] = nil
    end
    return true
end

function Priority:clearPlayerModifiers(playerId)
    self.playerModifiers[playerId] = nil
    return true
end

function Priority:applyModifiers(playerId, basePriority)
    if not self.config.enableModifiers then
        return basePriority
    end
    
    local modifiedPriority = basePriority
    
    -- Apply global modifiers
    for modifierName, modifierFunc in pairs(self.modifiers) do
        local success, result = pcall(modifierFunc, playerId, modifiedPriority)
        if success and type(result) == "number" then
            modifiedPriority = result
        end
    end
    
    -- Apply player-specific modifiers
    local playerMods = self.playerModifiers[playerId]
    if playerMods then
        -- Apply flat modifiers
        if playerMods.flat then
            modifiedPriority = modifiedPriority + playerMods.flat
        end
        
        -- Apply multiplier
        if playerMods.multiplier then
            modifiedPriority = modifiedPriority * playerMods.multiplier
        end
        
        -- Apply cap
        if playerMods.max then
            modifiedPriority = math.min(modifiedPriority, playerMods.max)
        end
        
        if playerMods.min then
            modifiedPriority = math.max(modifiedPriority, playerMods.min)
        end
    end
    
    -- Normalize the result
    return self:normalize(modifiedPriority)
end

-- ============================================
-- Priority Calculation
-- ============================================

function Priority:calculate(playerId, options)
    options = options or {}
    
    local basePriority = options.basePriority or self.config.defaultPriority
    
    -- Apply level if specified
    if options.level and self.levels[options.level] then
        basePriority = self.levels[options.level]
    end
    
    -- Apply modifiers
    local finalPriority = self:applyModifiers(playerId, basePriority)
    
    -- Normalize
    finalPriority = self:normalize(finalPriority)
    
    -- Record in history
    self:recordHistory(playerId, basePriority, finalPriority, options.reason)
    
    return finalPriority
end

-- ============================================
-- Priority Comparison
-- ============================================

function Priority:compare(priorityA, priorityB)
    if priorityA > priorityB then
        return 1
    elseif priorityA < priorityB then
        return -1
    else
        return 0
    end
end

function Priority:isHigher(priorityA, priorityB)
    return priorityA > priorityB
end

function Priority:isLower(priorityA, priorityB)
    return priorityA < priorityB
end

function Priority:isEqual(priorityA, priorityB)
    return priorityA == priorityB
end

-- ============================================
-- History and Auditing
-- ============================================

function Priority:recordHistory(playerId, basePriority, finalPriority, reason)
    table.insert(self.history, {
        playerId = playerId,
        basePriority = basePriority,
        finalPriority = finalPriority,
        reason = reason or "Calculated",
        timestamp = os.time()
    })
    
    -- Limit history size
    if #self.history > self.maxHistorySize then
        table.remove(self.history, 1)
    end
end

function Priority:getHistory(playerId, limit)
    limit = limit or 100
    
    local history = {}
    for i = #self.history, 1, -1 do
        local entry = self.history[i]
        if not playerId or entry.playerId == playerId then
            table.insert(history, entry)
            if #history >= limit then
                break
            end
        end
    end
    
    return history
end

function Priority:clearHistory()
    self.history = {}
    return true
end

-- ============================================
-- Utility Methods
-- ============================================

function Priority:getDefault()
    return self.config.defaultPriority
end

function Priority:setDefault(priority)
    if not self:validate(priority) then
        return false, "Invalid priority value"
    end
    
    self.config.defaultPriority = priority
    return true
end

function Priority:getRange()
    return self.config.minPriority, self.config.maxPriority
end

function Priority:clamp(priority)
    return math.clamp(priority, self.config.minPriority, self.config.maxPriority)
end

function Priority:lerp(t)
    t = math.clamp(t, 0, 1)
    return self.config.minPriority + (self.config.maxPriority - self.config.minPriority) * t
end

function Priority:fromPercentage(percentage)
    return self:lerp(percentage / 100)
end

function Priority:toPercentage(priority)
    priority = self:clamp(priority)
    return ((priority - self.config.minPriority) / (self.config.maxPriority - self.config.minPriority)) * 100
end

-- ============================================
-- Preset Configurations
-- ============================================

function Priority:getPresets()
    return {
        VIP = {
            basePriority = LEVELS.HIGH,
            multiplier = 1.2,
            min = LEVELS.ELEVATED
        },
        Admin = {
            basePriority = LEVELS.CRITICAL,
            multiplier = 1.5,
            min = LEVELS.URGENT
        },
        Event = {
            basePriority = LEVELS.ELEVATED,
            flat = 10
        },
        Penalty = {
            flat = -20,
            max = LEVELS.NORMAL
        }
    }
end

function Priority:applyPreset(playerId, presetName)
    local preset = self:getPresets()[presetName]
    if not preset then
        return false, "Preset not found"
    end
    
    for key, value in pairs(preset) do
        self:setPlayerModifier(playerId, key, value)
    end
    
    return true
end

-- ============================================
-- Export
-- ============================================

-- Static access to levels
Priority.LEVELS = LEVELS
Priority.TIERS = TIERS

return function(config)
    return Priority.new(config)
end
