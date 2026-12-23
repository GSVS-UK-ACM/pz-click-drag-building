local Row = {}

-- A north wall runs along the X axis and a west wall runs along Y.
-- Floors choose the dominant axis of the current drag, with X winning a tie.
function Row.project(anchorX, anchorY, x, y, axis)
    local dx = x - anchorX
    local dy = y - anchorY
    if axis == "x" or (axis == nil and math.abs(dx) >= math.abs(dy)) then
        return dx, 0
    end
    return 0, dy
end

-- Return the contiguous prefix that the player can afford and place.
function Row.preview(anchor, dx, dy, affordable, isValid)
    local stepX = dx == 0 and 0 or (dx < 0 and -1 or 1)
    local stepY = dy == 0 and 0 or (dy < 0 and -1 or 1)
    local count = math.max(math.abs(dx), math.abs(dy)) + 1
    local tiles = {}
    for index = 0, math.min(count, affordable) - 1 do
        local tile = { x = anchor.x + index * stepX, y = anchor.y + index * stepY, z = anchor.z }
        if not isValid(tile) then
            return tiles, "blocked"
        end
        tiles[#tiles + 1] = tile
    end
    return tiles, #tiles < count and "supplies" or nil
end

return Row
