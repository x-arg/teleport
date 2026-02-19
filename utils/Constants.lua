--[[
    Constants Module - Constants and Types for Teleport Module
    Part of the Teleport Module by x-arg
    
    Features:
    - Priority levels
    - Teleport modes
    - State definitions
    - Error codes
    - Configuration defaults
]]

local Constants = {}

-- ============================================
-- Module Information
-- ============================================

Constants.VERSION = "1.0.0"
Constants.AUTHOR = "x-arg"
Constants.GITHUB_REPO = "https://github.com/x-arg/teleport"
Constants.GITHUB_RAW = "https://raw.githubusercontent.com/x-arg/teleport/main"

-- ============================================
-- Priority Levels
-- ============================================

Constants.PRIORITIES = {
    -- System levels
    EMERGENCY = 255,    -- System critical, highest priority
    SYSTEM = 240,       -- System operations
    
    -- Admin levels
    ADMIN = 200,        -- Administrator teleportation
    MODERATOR = 175,    -- Moderator teleportation
    
    -- Premium levels
    VIP_PLUS = 150,     -- VIP Plus tier
    VIP = 125,          -- VIP tier
    PREMIUM = 100,      -- Premium tier
    
    -- Standard levels
    ELEVATED = 75,      -- Elevated access (event winners, etc.)
    NORMAL = 50,        -- Default for all players
    LOW = 25,           -- Low priority
    
    -- Deferred levels
    LOWEST = 0,         -- Lowest priority
    BACKGROUND = -1     -- Background processing
}

-- ============================================
-- Priority Tiers
-- ============================================

Constants.PRIORITY_TIERS = {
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

-- ============================================
-- Teleport Modes
-- ============================================

Constants.MODES = {
    DIRECT = "Direct",           -- Immediate teleport
    QUEUE = "Queue",             -- Queue-based teleport
    BATCH = "Batch",             -- Batch multiple players
    SCHEDULED = "Scheduled",     -- Scheduled for future
    CONDITIONAL = "Conditional", -- Condition-based
    RESERVABLE = "Reservable",   -- Reserved server
    CROSS_SERVER = "CrossServer", -- Target specific server
    MATCHMAKING = "Matchmaking"  -- Matchmaking system
}

Constants.MODE_DESCRIPTIONS = {
    Direct = "Immediately teleports the player without queueing",
    Queue = "Adds player to a priority queue for orderly teleportation",
    Batch = "Teleports multiple players together in a single operation",
    Scheduled = "Schedules teleport for a specific future time",
    Conditional = "Teleports when specified conditions are met",
    Reservable = "Teleports to a reserved/private server",
    CrossServer = "Teleports to a specific server instance",
    Matchmaking = "Integrates with matchmaking for player matching"
}

-- ============================================
-- State Definitions
-- ============================================

Constants.STATES = {
    -- Initial states
    IDLE = "Idle",
    PENDING = "Pending",
    
    -- Queue states
    QUEUED = "Queued",
    WAITING = "Waiting",
    
    -- Processing states
    PROCESSING = "Processing",
    PREPARING = "Preparing",
    TELEPORTING = "Teleporting",
    
    -- Final states
    COMPLETED = "Completed",
    SUCCESS = "Success",
    FAILED = "Failed",
    CANCELLED = "Cancelled",
    TIMEOUT = "Timeout",
    EXPIRED = "Expired"
}

-- ============================================
-- Event Types
-- ============================================

Constants.EVENTS = {
    -- Teleport lifecycle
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
    ON_ERROR = "onError"
}

-- ============================================
-- Error Codes
-- ============================================

Constants.ERRORS = {
    -- Player errors
    PLAYER_NOT_FOUND = {
        code = 1001,
        message = "Player not found"
    },
    PLAYER_INVALID = {
        code = 1002,
        message = "Invalid player instance"
    },
    PLAYER_NOT_IN_GAME = {
        code = 1003,
        message = "Player is not in the game"
    },
    
    -- Place errors
    PLACE_INVALID = {
        code = 2001,
        message = "Invalid place ID"
    },
    PLACE_NOT_ACCESSIBLE = {
        code = 2002,
        message = "Place is not accessible"
    },
    PLACE_FULL = {
        code = 2003,
        message = "Place is at maximum capacity"
    },
    
    -- Queue errors
    QUEUE_FULL = {
        code = 3001,
        message = "Queue is at maximum capacity"
    },
    QUEUE_EMPTY = {
        code = 3002,
        message = "Queue is empty"
    },
    QUEUE_DUPLICATE = {
        code = 3003,
        message = "Player already in queue"
    },
    
    -- Teleport errors
    TELEPORT_FAILED = {
        code = 4001,
        message = "Teleport operation failed"
    },
    TELEPORT_TIMEOUT = {
        code = 4002,
        message = "Teleport operation timed out"
    },
    TELEPORT_CANCELLED = {
        code = 4003,
        message = "Teleport was cancelled"
    },
    TELEPORT_UNAUTHORIZED = {
        code = 4004,
        message = "Unauthorized teleport attempt"
    },
    
    -- Mode errors
    MODE_INVALID = {
        code = 5001,
        message = "Invalid teleport mode"
    },
    MODE_NOT_SUPPORTED = {
        code = 5002,
        message = "Teleport mode not supported"
    },
    
    -- Configuration errors
    CONFIG_INVALID = {
        code = 6001,
        message = "Invalid configuration"
    },
    CONFIG_MISSING = {
        code = 6002,
        message = "Required configuration missing"
    },
    
    -- System errors
    SYSTEM_ERROR = {
        code = 9001,
        message = "Internal system error"
    },
    SERVICE_UNAVAILABLE = {
        code = 9002,
        message = "Required service unavailable"
    },
    RATE_LIMITED = {
        code = 9003,
        message = "Rate limit exceeded"
    }
}

-- ============================================
-- Default Configuration
-- ============================================

Constants.DEFAULT_CONFIG = {
    -- Queue settings
    maxQueueSize = 100,
    queueProcessInterval = 0.5,
    
    -- Teleport settings
    defaultTimeout = 30,
    maxRetries = 3,
    retryDelay = 2,
    
    -- Callback settings
    maxCallbacksPerEvent = 50,
    callbackTimeout = 5,
    
    -- Logging settings
    enableLogging = false,
    logLevel = "INFO",
    
    -- Security settings
    enableAntiExploit = true,
    rateLimitWindow = 60,
    maxTeleportsPerWindow = 10,
    
    -- History settings
    maxHistorySize = 1000,
    
    -- Priority settings
    defaultPriority = Constants.PRIORITIES.NORMAL,
    
    -- Mode defaults
    modeDefaults = {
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
        }
    }
}

-- ============================================
-- TeleportService Result Types
-- ============================================

Constants.TELEPORT_RESULTS = {
    Success = Enum.TeleportResult.Success,
    Failure = Enum.TeleportResult.Failure,
    GameNotFound = Enum.TeleportResult.GameNotFound,
    GameFull = Enum.TeleportResult.GameFull,
    Unauthorized = Enum.TeleportResult.Unauthorized,
    IsTeleporting = Enum.TeleportResult.IsTeleporting
}

Constants.TELEPORT_RESULT_MESSAGES = {
    [Enum.TeleportResult.Success] = "Teleport successful",
    [Enum.TeleportResult.Failure] = "Teleport failed",
    [Enum.TeleportResult.GameNotFound] = "Game not found",
    [Enum.TeleportResult.GameFull] = "Game is full",
    [Enum.TeleportResult.Unauthorized] = "Unauthorized teleport",
    [Enum.TeleportResult.IsTeleporting] = "Player is already teleporting"
}

-- ============================================
-- HTTP Headers
-- ============================================

Constants.HTTP_HEADERS = {
    ["Content-Type"] = "application/json",
    ["User-Agent"] = "TeleportModule/" .. Constants.VERSION,
    ["Accept"] = "application/json"
}

-- ============================================
-- Utility Functions
-- ============================================

function Constants.getErrorMessage(errorCode)
    for _, errorData in pairs(Constants.ERRORS) do
        if errorData.code == errorCode then
            return errorData.message
        end
    end
    return "Unknown error"
end

function Constants.getPriorityTier(priority)
    for tierName, tier in pairs(Constants.PRIORITY_TIERS) do
        if priority >= tier.min and priority <= tier.max then
            return tierName, tier
        end
    end
    return nil
end

function Constants.isValidMode(mode)
    for _, modeName in pairs(Constants.MODES) do
        if modeName == mode then
            return true
        end
    end
    return false
end

function Constants.isValidState(state)
    for _, stateName in pairs(Constants.STATES) do
        if stateName == state then
            return true
        end
    end
    return false
end

-- ============================================
-- Export
-- ============================================

return function()
    return Constants
end
