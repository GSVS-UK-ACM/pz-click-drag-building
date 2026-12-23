local FloorPreview = {}

-- This name is resolved by PZ's Lua recipe callback lookup. It belongs only
-- to the detached preview cursor and is never sent with a build action.
local previewCheck = "PZClickDragBuildingCheckSupportedFloor"
local stockCheck = "BuildRecipeCode.floor.OnIsValid"

function PZClickDragBuildingCheckSupportedFloor(params)
    local square = params.square
    -- PZ's floor recipe checks stairs and existing objects before checking
    -- connectivity. Only model the support supplied by the preceding ghost.
    params.square = {
        HasStairsBelow = function() return square:HasStairsBelow() end,
        getObjects = function() return square:getObjects() end,
        connectedWithFloor = function() return true end,
    }
    local ok, result = pcall(BuildRecipeCode.floor.OnIsValid, params)
    params.square = square
    if not ok then error(result) end
    return result
end

function FloorPreview.canUsePlannedSupport(cursor)
    if not BuildRecipeCode or not BuildRecipeCode.floor or not BuildRecipeCode.floor.OnIsValid
        or cursor.objectInfo:getScript():getOnIsValid() ~= stockCheck then
        return false
    end
    local sprite = getSprite(cursor:getSprite())
    return sprite and sprite:getProperties():has(IsoFlagType.solidfloor)
end

-- Run the normal entity validation for a one-tile preview. Give only this
-- cursor a temporary floor check so the game's shared callback stays intact.
function FloorPreview.isValidWithPlannedSupport(cursor, square)
    local info = cursor.objectInfo
    local script = { getOnIsValid = function() return previewCheck end }
    cursor.objectInfo = {
        getScript = function() return script end,
        getFace = function(_, index) return info:getFace(index) end,
    }
    local ok, result = pcall(cursor.isValid, cursor, square)
    cursor.objectInfo = info
    if not ok then error(result) end
    return result
end

function FloorPreview.drawSupportedGhost(cursor, tile)
    local sprite = cursor.spriteCache[cursor:getSprite()]
    sprite:RenderGhostTileColor(tile.x, tile.y, tile.z, 0, 0, 1, 1, 1, 0.6)
end

return FloorPreview
