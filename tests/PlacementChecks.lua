local function list(items)
    return {
        add = function(_, item) items[#items + 1] = item end,
        get = function(_, index) return items[index + 1] end,
        size = function() return #items end,
        contains = function(_, item)
            for _, existing in ipairs(items) do
                if item == existing then return true end
            end
            return false
        end,
    }
end

local function validWhen(x, y)
    return function(tile) return x ~= tile.x or y ~= tile.y end
end

local anchor = { x = 10, y = 10, z = 1 }
local dx, dy = testRow.project(10, 10, 16, 12)
assert(dx == 6 and dy == 0, "floor should snap along the longer drag axis")
dx, dy = testRow.project(10, 10, 24, 6, "y")
assert(dx == 0 and dy == -4, "west wall should follow the edge in either direction")
local tiles, reason = testRow.preview(anchor, dx, dy, 9, validWhen(10, 8))
assert(#tiles == 2 and tiles[2].y == 9 and tiles[2].z == 1 and reason == "blocked")
tiles, reason = testRow.preview(anchor, 8, 0, 3, validWhen(50, 50))
assert(#tiles == 3 and tiles[3].x == 12 and reason == "supplies")
tiles, reason = testRow.preview(anchor, 2, 0, 0, validWhen(50, 50))
assert(#tiles == 0 and reason == "supplies")

local inventory, bag = {}, {}
local capacity = 3
local blocked = {}
local map = {}

Test = { actions = {}, status = {}, rendered = {}, clock = 1000, online = true, vanilla = 0 }
local function squareId(x, y, z)
    return x .. "," .. y .. "," .. z
end

function Test.square(x, y, z)
    local key = squareId(x, y, z)
    if not map[key] then
        local objects = {}
        map[key] = {
            getObjects = function() return list(objects) end,
            HasStairsBelow = function(self) return self.stairsBelow end,
            connectedWithFloor = function()
                if z == 0 then return true end
                for _, neighbor in ipairs({ squareId(x - 1, y, z), squareId(x + 1, y, z),
                    squareId(x, y - 1, z), squareId(x, y + 1, z) }) do
                    if map[neighbor] and #map[neighbor].objects > 0 then return true end
                end
                return false
            end,
            objects = objects,
            key = key,
        }
    end
    return map[key]
end

function Test.floorObject(sprite)
    return { getSpriteName = function() return sprite end, getTextureName = function() return sprite end }
end

Test.actor = {
    getInventory = function() return inventory end,
    getPlayerNum = function() return 0 end,
    isBuildButtonDown = function(self) return self.down end,
    isBuildButtonReleased = function(self) return self.released end,
    isBuildCheat = function() return false end,
    isDead = function() return false end,
}

local function recipeLogic(manual)
    return {
        manual = manual,
        isManualSelectInputs = function(self) return self.manual end,
        setManualSelectInputs = function(self, value) self.manual = value end,
        isCraftActionInProgress = function() return false end,
        setContainers = function(self, value) self.containers = value end,
        canPerformCurrentRecipe = function() return capacity > 0 end,
        getPossibleCraftCount = function() return capacity end,
        stopCraftAction = function() end,
    }
end

local recipe = {
    getToolBoth = function() end,
    getToolLeft = function() end,
    getToolRight = function() end,
}
local script = {
    getOnIsValid = function() return "BuildRecipeCode.floor.OnIsValid" end,
    getName = function() return "WoodFloorLvl1" end,
    getTimedActionOnIsValid = function() end,
}
local face = {
    getWidth = function() return 1 end,
    getHeight = function() return 1 end,
    getzLayers = function() return 1 end,
    getTileInfo = function() return { getSpriteName = function() return "test_floor" end } end,
}

local function draw(_, x, y, z)
    Test.rendered[#Test.rendered + 1] = Test.square(x, y, z).key
end

function Test.makeCursor(manual)
    return {
        Type = "ISBuildIsoEntity", character = Test.actor, player = 0, nSprite = 1, craftRecipe = recipe,
        objectInfo = { getScript = function() return script end }, buildPanelLogic = recipeLogic(manual),
        getFace = function() return face end, getSprite = function(self) return self.sprite end,
        isValid = function(self, square)
            if blocked[square.key] then return false end
            local callback = self.objectInfo:getScript():getOnIsValid()
            local validate = callback == "BuildRecipeCode.floor.OnIsValid"
                and BuildRecipeCode.floor.OnIsValid or PZClickDragBuildingCheckSupportedFloor
            return validate({ square = square, tileInfo = face:getTileInfo() })
        end,
        render = draw,
        spriteCache = { test_floor = { RenderGhostTileColor = draw } },
    }
end

function Test.block(x, y, z) blocked[Test.square(x, y, z).key] = true end
function Test.afford(value) capacity = value end

function require(path)
    if path == "PZClickDragBuilding/Row" then return testRow end
    if path == "PZClickDragBuilding/Materials" then return testMaterials end
    if path == "PZClickDragBuilding/FloorPreview" then return testFloorPreview end
end

luautils = { stringStarts = function(value, prefix) return value:sub(1, #prefix) == prefix end }
ArrayList = { new = function() return list({}) end }
function getPlayerInventory()
    return { inventoryPane = { inventoryPage = { backpacks = { { inventory = inventory }, { inventory = bag } } } } }
end
function getSprite() return { getProperties = function() return { has = function() return true end } end } end
function getSpecificPlayer() return Test.actor end
function getTimestampMs() return Test.clock end
function isClient() return Test.online end
function getText(key) return key end

IsoFlagType = { solidfloor = 1 }
UIManager = { getUI = function() return list({}) end }
HaloTextHelper = { addText = function(_, reason) Test.status[#Test.status + 1] = reason end }
Events = {
    OnDoTileBuilding2 = {
        Add = function(callback) Test.place = callback end,
        Remove = function(callback) assert(callback == DoTileBuilding) end,
    },
    OnTick = { Add = function(callback) Test.tick = callback end },
    OnGameStart = { Add = function(callback) Test.gameStart = callback end },
    OnCreatePlayer = { Add = function(callback) Test.createPlayer = callback end },
}
function getCell()
    return {
        setDrag = function() Test.removedCursor = true end,
        getGridSquare = function(_, x, y, z) return Test.square(x, y, z) end,
    }
end

ISInventoryPaneContextMenu = { getContainers = function() return list({ inventory, bag, "ground" }) end }
ISBuildIsoEntity = { new = function() return Test.makeCursor(true) end }
ISBuildAction = {
    start = function(self)
        local containers = ISInventoryPaneContextMenu.getContainers(self.character)
        assert(containers:size() == 2 and containers:contains(bag) and not containers:contains("ground"))
    end,
    perform = function(self)
        table.remove(Test.actions, 1)
        capacity = capacity - 1
    end,
}
ISBuildingObject = {
    tryBuild = function(cursor, x, y, z)
        assert(#Test.actions == 0 and cursor:getSprite() == "test_floor")
        assert(not cursor.buildPanelLogic:isManualSelectInputs(), "a drag must select carried supplies automatically")
        local action = { item = cursor, character = cursor.character, square = Test.square(x, y, z) }
        Test.actions[1] = action
        ISBuildAction.start(action)
        return action
    end,
}
ISTimedActionQueue = {
    getTimedActionQueue = function()
        return {
            queue = Test.actions,
            indexOf = function(_, action) return Test.actions[1] == action and 1 or -1 end,
        }
    end,
}
