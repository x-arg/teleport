# Teleport Module for Roblox

A comprehensive, feature-rich teleportation module for Roblox with queue control, priority system, callbacks, and multiple teleport modes.

**Version:** 1.0.0  
**Author:** x-arg  
**Repository:** https://github.com/x-arg/teleport

---

## 🚀 Quick Start

### Load via loadstring (Recommended)

```lua
local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))()
```

### With Custom Configuration

```lua
local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))({
    enableLogging = true,
    maxQueueSize = 200,
    maxRetries = 5
})
```

### Using GitHub Token (Private Repos)

```lua
-- Edit the loader.lua file to set:
local USE_TOKEN = true
local TOKEN = "ghp_your_token_here"
```

---

## 📖 Features

- ✅ **Queue Control System** - Manage teleportation queues with position tracking
- ✅ **Priority System** - 8 priority levels from EMERGENCY to LOWEST
- ✅ **Callback System** - Pre/Post teleport callbacks with priority execution
- ✅ **Multiple Modes** - Direct, Queue, Batch, Scheduled, Conditional, Reservable
- ✅ **Retry Mechanism** - Automatic retry on failure
- ✅ **Statistics Tracking** - Track teleport success/failure rates
- ✅ **Anti-Exploit Ready** - Built-in rate limiting support

---

## 📚 API Reference

### Constants

```lua
-- Priority Levels
Teleport.PRIORITIES.EMERGENCY  -- 255
Teleport.PRIORITIES.ADMIN      -- 200
Teleport.PRIORITIES.VIP        -- 150
Teleport.PRIORITIES.HIGH       -- 100
Teleport.PRIORITIES.ELEVATED   -- 75
Teleport.PRIORITIES.NORMAL     -- 50 (default)
Teleport.PRIORITIES.LOW        -- 25
Teleport.PRIORITIES.LOWEST     -- 0

-- Teleport Modes
Teleport.MODES.DIRECT          -- Immediate teleport
Teleport.MODES.QUEUE           -- Queue-based teleport
Teleport.MODES.BATCH           -- Batch multiple players
Teleport.MODES.SCHEDULED       -- Scheduled for future
Teleport.MODES.CONDITIONAL     -- Condition-based
Teleport.MODES.RESERVABLE      -- Reserved server

-- States
Teleport.STATES.QUEUED
Teleport.STATES.PROCESSING
Teleport.STATES.COMPLETED
Teleport.STATES.FAILED
Teleport.STATES.CANCELLED
```

---

### Core Methods

#### `teleport(player, placeId, options)`

Teleport a player to a place.

```lua
-- Basic teleport
Teleport:teleport(player, 1234567890)

-- With options
Teleport:teleport(player, 1234567890, {
    mode = Teleport.MODES.QUEUE,
    priority = Teleport.PRIORITIES.HIGH,
    teleportData = { spawn = "lobby" },
    maxRetries = 5
})
```

#### `teleportBatch(players, placeId, options)`

Teleport multiple players together.

```lua
Teleport:teleportBatch({ player1, player2, player3 }, 1234567890, {
    reserveServer = true,
    teleportData = { matchId = "abc123" }
})
```

---

### Teleport Modes

#### Direct Mode (Default)

Immediately teleports the player.

```lua
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.DIRECT,
    serverInstanceId = "specific-job-id",  -- Optional: target specific server
    teleportData = { key = "value" }
})
```

#### Queue Mode

Adds player to a priority queue.

```lua
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.QUEUE,
    priority = Teleport.PRIORITIES.VIP
})

-- Check queue position
local position = Teleport:getQueuePosition(player.UserId)
print("Queue position:", position)
```

#### Batch Mode

Teleport multiple players together (same server).

```lua
local players = game.Players:GetPlayers()
Teleport:teleportBatch(players, placeId, {
    reserveServer = true
})
```

#### Scheduled Mode

Schedule teleport for a future time.

```lua
-- Teleport in 60 seconds
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.SCHEDULED,
    scheduledTime = 60  -- seconds from now
})

-- Teleport at specific timestamp
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.SCHEDULED,
    scheduledTime = 1704067200  -- Unix timestamp
})
```

#### Conditional Mode

Teleport when conditions are met.

```lua
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.CONDITIONAL,
    conditions = {
        minPlayers = function() return #game.Players:GetPlayers() >= 4 end,
        gameStarted = function() return game:GetService("ReplicatedStorage").GameState.Value == "playing" end
    },
    timeout = 300  -- Cancel after 5 minutes
})
```

#### Reservable Mode

Teleport to a reserved server.

```lua
-- Create new reserved server
local success, result = Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.RESERVABLE
})

if success then
    print("Access code:", result.accessCode)
end

-- Join existing reserved server
Teleport:teleport(player, placeId, {
    mode = Teleport.MODES.RESERVABLE,
    accessCode = "existing-access-code"
})
```

---

### Callback System

Register callbacks for various events.

```lua
-- Pre-teleport callback (can cancel teleport)
Teleport:onPreTeleport("checkLevel", function(player, placeId, options)
    if player:GetAttribute("Level") < 10 then
        return false  -- Cancel teleport
    end
    return true
end, Teleport.PRIORITIES.HIGH)

-- Post-teleport callback
Teleport:onPostTeleport("logTeleport", function(player, placeId, options, success, result)
    print(player.Name, "teleported to", placeId, "- Success:", success)
end)

-- Success callback
Teleport:onSuccess("onTeleportSuccess", function(player, placeId, options)
    player:SetAttribute("LastTeleport", os.time())
end)

-- Failure callback
Teleport:onFailure("onTeleportFail", function(player, placeId, options, error)
    warn("Teleport failed:", error)
end)

-- Queue events
Teleport:onQueue("onPlayerQueued", function(player, queueItem)
    print(player.Name, "added to queue at position", queueItem.position)
end)

-- Retry callback
Teleport:onRetry("onRetry", function(player, queueItem, attempt)
    print("Retrying teleport for", player.Name, "- Attempt", attempt)
end)

-- Cancel callback
Teleport:onCancel("onCancel", function(player, playerId)
    print("Teleport cancelled for", player and player.Name or playerId)
end)

-- Timeout callback
Teleport:onTimeout("onTimeout", function(item)
    print("Conditional teleport timed out for player", item.playerId)
end)
```

#### Remove Callbacks

```lua
Teleport:removeCallback("preTeleport", "checkLevel")
```

---

### Queue Management

```lua
-- Get queue size
local size = Teleport:getQueueSize()

-- Get player's position in queue
local position = Teleport:getQueuePosition(player.UserId)

-- Cancel a player's teleport
Teleport:cancelTeleport(player.UserId)

-- Clear entire queue
Teleport:clearQueue()
```

---

### Statistics

```lua
local stats = Teleport:getStats()
print("Total:", stats.totalTeleports)
print("Successful:", stats.successfulTeleports)
print("Failed:", stats.failedTeleports)

-- Get teleport history
local history = Teleport:getHistory(50)  -- Last 50 teleports
for _, entry in ipairs(history) do
    print(entry.playerId, "->", entry.placeId, ":", entry.success)
end
```

---

### Cleanup

```lua
-- When done with the module
Teleport:destroy()
```

---

## ⚙️ Configuration Options

```lua
local Teleport = loadstring(game:HttpGet("...loader.lua"))({
    maxQueueSize = 100,        -- Maximum queue size
    defaultTimeout = 30,       -- Default timeout in seconds
    maxRetries = 3,            -- Maximum retry attempts
    retryDelay = 2,            -- Delay between retries (seconds)
    enableLogging = false,     -- Enable console logging
    processInterval = 0.5      -- Queue processing interval (seconds)
})
```

---

## 📁 File Structure

```
teleport/
├── loader.lua          # Main loader (use this with loadstring)
├── init.lua            # Full module with remote loading
├── modules/
│   ├── Queue.lua       # Queue management system
│   ├── Priority.lua    # Priority system
│   ├── Callback.lua    # Callback management
│   └── Modes.lua       # Teleport modes
├── utils/
│   ├── Utils.lua       # Utility functions
│   └── Constants.lua   # Constants and types
└── README.md           # Documentation
```

---

## 🔧 Integration Examples

### Admin Teleport Command

```lua
local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))()

-- Admin command
game.Players.PlayerAdded:Connect(function(player)
    if player:GetRankInGroup(123456) >= 200 then  -- Admin rank
        Teleport:teleport(player, 987654321, {
            priority = Teleport.PRIORITIES.ADMIN
        })
    end
end)
```

### VIP Queue System

```lua
local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))()

Teleport:onQueue("vipMessage", function(player, item)
    if item.priority >= Teleport.PRIORITIES.VIP then
        -- Send VIP notification
        game.ReplicatedStorage.Notify:FireClient(player, "VIP Queue", "You have priority access!")
    end
end)

-- Handle player teleports
local function handleTeleport(player)
    local priority = Teleport.PRIORITIES.NORMAL
    
    -- Check for VIP
    if player.MembershipType == Enum.MembershipType.Premium then
        priority = Teleport.PRIORITIES.PREMIUM
    end
    
    -- Check for gamepass
    if game:GetService("MarketplaceService"):UserOwnsGamePassAsync(player.UserId, 12345) then
        priority = Teleport.PRIORITIES.VIP
    end
    
    Teleport:teleport(player, targetPlaceId, {
        mode = Teleport.MODES.QUEUE,
        priority = priority
    })
end
```

### Match Teleport System

```lua
local Teleport = loadstring(game:HttpGet("https://raw.githubusercontent.com/x-arg/teleport/main/loader.lua"))()

local function startMatch(players, matchPlaceId)
    -- Teleport all players to match server
    local success, result = Teleport:teleportBatch(players, matchPlaceId, {
        reserveServer = true,
        teleportData = {
            matchId = HttpService:GenerateGUID(false),
            startTime = os.time()
        }
    })
    
    if success then
        print("Match started! Access code:", result.accessCode)
    end
end
```

---

## 🛡️ Best Practices

1. **Always handle failures**: Use `onFailure` callback to handle errors gracefully
2. **Use appropriate priorities**: Reserve high priorities for admins and VIPs
3. **Clean up**: Call `destroy()` when removing the module
4. **Monitor stats**: Use `getStats()` to monitor teleport health
5. **Rate limiting**: Implement rate limiting for player-initiated teleports

---

## 📝 License

MIT License - Feel free to use and modify for your projects.

---

## 🤝 Contributing

Contributions are welcome! Please submit pull requests to the GitHub repository.

---

## 📮 Support

For issues and feature requests, please open an issue on GitHub:
https://github.com/x-arg/teleport/issues
