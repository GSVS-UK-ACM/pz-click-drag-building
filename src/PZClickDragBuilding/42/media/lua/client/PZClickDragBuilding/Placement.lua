require "BuildingObjects/TimedActions/ISBuildAction"
require "TimedActions/ISTimedActionQueue"
require "ISUI/ISInventoryPaneContextMenu"

local Row = require "PZClickDragBuilding/Row"
local Materials = require "PZClickDragBuilding/Materials"
local FloorPreview = require "PZClickDragBuilding/FloorPreview"

local vanillaPlacement
local vanillaStart
local vanillaPerform
local gestures = {}
local batches = {}
local handledRelease = {}
local replicationWaitMs = 5000

local statusText = {
    blocked = "IGUI_PZClickDragBuilding_Blocked",
    supplies = "IGUI_PZClickDragBuilding_Supplies",
    failed = "IGUI_PZClickDragBuilding_Failed",
}

local function notify(character, reason)
    if reason then
        HaloTextHelper.addText(character, getText(statusText[reason]))
    end
end

local function rowKind(cursor)
    local face = cursor:getFace()
    if not face or face:getWidth() ~= 1 or face:getHeight() ~= 1 or face:getzLayers() ~= 1 then
        return nil
    end
    local tileInfo = face:getTileInfo(0, 0, 0)
    local name = tileInfo and tileInfo:getSpriteName()
    local sprite = name and getSprite(name)
    local props = sprite and sprite:getProperties()
    if not props then
        return nil
    end
    local script = cursor.objectInfo:getScript()
    if props:has(IsoFlagType.solidfloor) or script:getOnIsValid() == "BuildRecipeCode.floor.OnIsValid" then
        return "floor"
    end
    local recipeName = script:getName()
    if recipeName == "WoodenWallFrame" or recipeName == "MetalWallFrame" then
        return "wall"
    end
    if props:has(IsoPropertyType.WALL_N) or props:has(IsoPropertyType.WALL_W)
        or props:has(IsoPropertyType.WALL_N_TRANS) or props:has(IsoPropertyType.WALL_W_TRANS) then
        if not props:has(IsoPropertyType.DOOR_WALL_N) and not props:has(IsoPropertyType.DOOR_WALL_W)
            and not props:has(IsoPropertyType.WINDOW_N) and not props:has(IsoPropertyType.WINDOW_W) then
            return "wall"
        end
    end
    return nil
end

local function makeCursor(source, kind)
    local character = source.character
    local cursor = ISBuildIsoEntity:new(character, source.objectInfo, source.nSprite, Materials.carriedContainers(character))
    -- The Build menu defaults to manual ingredients. A row fills its own
    -- recipe from carried stock and leaves the menu's selections untouched.
    cursor.buildPanelLogic:setManualSelectInputs(false)
    cursor.player = character:getPlayerNum()
    cursor.dragNilAfterPlace = false
    cursor.drawFloorGrid = false
    cursor.isWallLike = kind == "wall"
    cursor.pzClickDragCarried = true
    -- Entity previews use the face texture directly. The vanilla action and
    -- network request still read the legacy sprite fields from the cursor.
    local sprite = cursor:getFace():getTileInfo(0, 0, 0):getSpriteName()
    cursor.sprite = sprite
    cursor.northSprite = sprite
    cursor:getSprite()
    -- The detached cursor owns its own recipe state. Finishing one piece must
    -- not refresh the Build window or replace a new cursor the player selected.
    cursor.onActionComplete = function(self)
        self.buildPanelLogic:stopCraftAction()
    end
    return cursor
end

local function squareFor(cursor, tile)
    local square = getCell():getGridSquare(tile.x, tile.y, tile.z)
    if not square and getWorld():isValidSquare(tile.x, tile.y, tile.z) then
        cursor:ensureSquaresExist(tile.x, tile.y, tile.z)
        square = getCell():getGridSquare(tile.x, tile.y, tile.z)
    end
    return square
end

local function placementSquare(cursor, tile)
    local square = squareFor(cursor, tile)
    if square and cursor:isValid(square) then
        return square
    end
end

local function recipePreview(gesture, x, y)
    local cursor = gesture.cursor
    local dx, dy = Row.project(gesture.x, gesture.y, x, y, gesture.axis)
    local requested = math.max(math.abs(dx), math.abs(dy)) + 1
    local affordable = Materials.affordable(cursor, requested)
    local canUsePlannedSupport = gesture.kind == "floor" and gesture.z ~= 0 and FloorPreview.canUsePlannedSupport(cursor)
    local hasPreviousFloor = false
    local tiles, reason = Row.preview(gesture, dx, dy, affordable, function(tile)
        local square = squareFor(cursor, tile)
        if not square then return false end
        local valid = cursor:isValid(square)
        if not valid and canUsePlannedSupport and hasPreviousFloor and not square:connectedWithFloor() then
            valid = FloorPreview.isValidWithPlannedSupport(cursor, square)
            tile.plannedSupport = valid
        end
        hasPreviousFloor = valid
        return valid
    end)
    return tiles, reason, requested
end

local function matchingObject(square, sprite)
    local objects = square:getObjects()
    for index = 0, objects:size() - 1 do
        local object = objects:get(index)
        if object:getSpriteName() == sprite or object:getTextureName() == sprite then
            return object
        end
    end
end

local function releaseBatch(character, reason)
    batches[character] = nil
    notify(character, reason)
end

local function carriedTool(cursor, input)
    if not input then
        return nil
    end
    local inventory = cursor.character:getInventory()
    local options = input:getPossibleInputItems()
    for index = 0, options:size() - 1 do
        local name = options:get(index):getFullName()
        local items = inventory:getAllTypeEvalRecurse(name, ISBuildIsoEntity.predicateMaterial)
        if items:size() > 0 then
            return items:get(0)
        end
    end
end

local function startPiece(character, batch)
    local tile = batch.tiles[batch.index]
    local cursor = batch.cursor
    if not tile then
        releaseBatch(character)
        return
    end
    if Materials.affordable(cursor, 1) < 1 then
        releaseBatch(character, "supplies")
        return
    end
    local square = placementSquare(cursor, tile)
    if not square then
        releaseBatch(character, "blocked")
        return
    end

    cursor.equipBothHandItem = carriedTool(cursor, cursor.craftRecipe:getToolBoth())
    local right = carriedTool(cursor, cursor.craftRecipe:getToolRight())
    local left = carriedTool(cursor, cursor.craftRecipe:getToolLeft())
    cursor.firstItem = right and right:getFullType()
    cursor.secondItem = left and left:getFullType()
    batch.sprite = cursor:getSprite()
    batch.previousObject = matchingObject(square, batch.sprite)
    -- The vanilla entity override does not return its action. Call its base
    -- method and keep the same recipe's timed-action validity callback.
    batch.action = ISBuildingObject.tryBuild(cursor, tile.x, tile.y, tile.z)
    if batch.action then
        batch.action.onIsValid = cursor.objectInfo:getScript():getTimedActionOnIsValid()
    else
        releaseBatch(character, "failed")
    end
end

local function updateBatches()
    for character, batch in pairs(batches) do
        if character:isDead() or getSpecificPlayer(character:getPlayerNum()) ~= character then
            batches[character] = nil
        else
            local queue = ISTimedActionQueue.getTimedActionQueue(character)
            if batch.action and queue:indexOf(batch.action) == -1 then
                local tile = batch.tiles[batch.index]
                if not batch.action.pzClickDragPerformed then
                    if Materials.affordable(batch.cursor, 1) < 1 then
                        releaseBatch(character, "supplies")
                    elseif not placementSquare(batch.cursor, tile) then
                        releaseBatch(character, "blocked")
                    else
                        releaseBatch(character)
                    end
                elseif queue.queue[1] then
                    releaseBatch(character)
                else
                    local square = getCell():getGridSquare(tile.x, tile.y, tile.z)
                    local object = square and matchingObject(square, batch.sprite)
                    if object and object ~= batch.previousObject then
                        batch.index = batch.index + 1
                        batch.action = nil
                        startPiece(character, batch)
                    elseif not isClient() or getTimestampMs() - batch.action.pzClickDragPerformed >= replicationWaitMs then
                        releaseBatch(character, "failed")
                    end
                end
            end
        end
    end
end

-- Build 42.21 refreshes the action's container list immediately before the
-- built-in multiplayer request. Restrict that refresh for this action only.
-- The server still creates the vanilla entity and validates and consumes it.
local function startBuildAction(self)
    if not self.item.pzClickDragCarried then
        return vanillaStart(self)
    end
    Materials.refresh(self.item)
    local getContainers = ISInventoryPaneContextMenu.getContainers
    ISInventoryPaneContextMenu.getContainers = function(character)
        if character == self.character then
            return self.item.containers
        end
        return getContainers(character)
    end
    local ok, result = pcall(vanillaStart, self)
    ISInventoryPaneContextMenu.getContainers = getContainers
    if not ok then
        error(result)
    end
    return result
end

local function performBuildAction(self)
    vanillaPerform(self)
    if self.item.pzClickDragCarried then
        self.pzClickDragPerformed = getTimestampMs()
    end
end

local function beginGesture(cursor, kind, x, y, z)
    local batchCursor = makeCursor(cursor, kind)
    local axis = nil
    if kind == "wall" then
        axis = batchCursor.north and "x" or "y"
    end
    return { source = cursor, cursor = batchCursor, kind = kind, x = x, y = y, z = z, axis = axis, moved = false }
end

local function placeRow(cursor, render, x, y, z, square)
    local character = cursor.character
    if cursor.Type ~= "ISBuildIsoEntity" or not character or not cursor.craftRecipe then
        return vanillaPlacement(cursor, render, x, y, z, square)
    end
    local gesture = gestures[character]
    if gesture and gesture.source ~= cursor then
        gesture = nil
        gestures[character] = nil
    end
    if not character:isBuildButtonDown() and not character:isBuildButtonReleased() then
        gestures[character] = nil
        handledRelease[character] = nil
        return vanillaPlacement(cursor, render, x, y, z, square)
    end
    if character:isBuildButtonDown() then
        handledRelease[character] = nil
    elseif handledRelease[character] then
        return
    end
    if not gesture then
        local kind = rowKind(cursor)
        if not kind or not character:isBuildButtonDown() or cursor.buildPanelLogic:isCraftActionInProgress()
            or batches[character] then
            return vanillaPlacement(cursor, render, x, y, z, square)
        end
        gesture = beginGesture(cursor, kind, x, y, z)
        gestures[character] = gesture
    end
    gesture.moved = gesture.moved or x ~= gesture.x or y ~= gesture.y or z ~= gesture.z

    if character:isBuildButtonDown() then
        if render and z == gesture.z then
            if gesture.moved then
                local tiles = recipePreview(gesture, x, y)
                for _, tile in ipairs(tiles) do
                    if tile.plannedSupport then
                        FloorPreview.drawSupportedGhost(gesture.cursor, tile)
                    else
                        gesture.cursor:render(tile.x, tile.y, tile.z, squareFor(gesture.cursor, tile))
                    end
                end
            elseif square then
                cursor:render(x, y, z, square)
            end
        end
        return
    end

    gestures[character] = nil
    handledRelease[character] = true
    if z ~= gesture.z then
        return
    end
    if not gesture.moved then
        square = squareFor(cursor, gesture)
        cursor.square = square
        cursor.canBeBuild = square and cursor:isValid(square)
        return vanillaPlacement(cursor, render, x, y, z, square)
    end
    local tiles, reason, requested = recipePreview(gesture, x, y)
    local recipeName = gesture.cursor.objectInfo:getScript():getName()
    local limit = reason and (" (" .. reason .. ")") or ""
    print(string.format("[PZClickDragBuilding] Released %s row on level %d with %d/%d preview tiles%s.",
        recipeName, gesture.z, #tiles, requested, limit))
    if #tiles == 0 then
        notify(character, reason)
        return
    end
    getCell():setDrag(nil, character:getPlayerNum())
    local batch = { cursor = gesture.cursor, tiles = tiles, index = 1 }
    batches[character] = batch
    startPiece(character, batch)
end

local function installBuildHooks()
    if vanillaPlacement or type(DoTileBuilding) ~= "function" or not ISBuildIsoEntity then
        return
    end

    -- The client loads this mod before the world loads its building classes.
    -- Capture the existing mouse callback only once PZ has registered it.
    vanillaPlacement = DoTileBuilding
    vanillaStart = ISBuildAction.start
    vanillaPerform = ISBuildAction.perform
    ISBuildAction.start = startBuildAction
    ISBuildAction.perform = performBuildAction

    -- Keep PZ's controller callback and other recipes on the original path.
    Events.OnDoTileBuilding2.Remove(vanillaPlacement)
    Events.OnDoTileBuilding2.Add(placeRow)
    Events.OnTick.Add(updateBatches)
end

Events.OnCreatePlayer.Add(installBuildHooks)
Events.OnGameStart.Add(installBuildHooks)
