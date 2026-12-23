local function move(cursor, x, y, down, released, z)
    z = z or 0
    Test.actor.down = down
    Test.actor.released = released
    Test.place(cursor, true, x, y, z, Test.square(x, y, z))
end

local function replicate(action)
    action.square.objects[1] = Test.floorObject("test_floor")
end

assert(Test.place == nil, "leave PZ's placement event alone while its callback is unavailable")
Test.createPlayer()
assert(Test.place == nil, "early player creation must leave placement alone")
function DoTileBuilding() Test.vanilla = Test.vanilla + 1 end
Test.gameStart()
local placement = Test.place
local start = ISBuildAction.start
assert(placement and placement ~= DoTileBuilding, "install after PZ loads its build callback")
Test.createPlayer()
Test.gameStart()
assert(placement == Test.place and start == ISBuildAction.start, "install the build hooks only once")

local cursor = Test.makeCursor(true)
move(cursor, 1, 1, false, false)
move(cursor, 1, 1, true, false)
move(cursor, 1, 1, false, true)
assert(Test.vanilla >= 2 and #Test.actions == 0, "ordinary click should use the original callback")

-- PZ's Build menu starts in manual mode. Its cursor can be blocked until the
-- player assigns ingredients, even when a detached row can use carried stock.
cursor.blockBuild = true
move(cursor, 10, 10, true, false)
Test.rendered = {}
move(cursor, 14, 10, true, false)
assert(#Test.rendered == 3 and Test.rendered[3] == "12,10,0", "show only affordable ghosts")
move(cursor, 14, 10, false, true)
assert(Test.removedCursor and #Test.actions == 1 and Test.actions[1].square.key == "10,10,0")
assert(cursor.buildPanelLogic:isManualSelectInputs() and cursor.blockBuild, "a drag must leave the menu's manual selections alone")
local first = Test.actions[1]
ISBuildAction.perform(first)
Test.tick()
assert(#Test.actions == 0, "wait for the first placed tile to arrive")
replicate(first)
Test.tick()
assert(#Test.actions == 1 and Test.actions[1].square.key == "11,10,0")
Test.block(12, 10, 0)
local second = Test.actions[1]
ISBuildAction.perform(second)
replicate(second)
Test.tick()
assert(#Test.actions == 0 and Test.status[1] == "IGUI_PZClickDragBuilding_Blocked")

Test.afford(3)
move(cursor, 20, 20, true, false)
move(cursor, 22, 20, true, false)
move(cursor, 22, 20, false, true)
assert(#Test.actions == 1)
table.remove(Test.actions, 1)
Test.tick()
assert(#Test.actions == 0, "a cancelled piece must not start another action")
assert(ISInventoryPaneContextMenu.getContainers(Test.actor):contains("ground"), "restore vanilla inventory lookup")

Test.afford(5)
Test.square(39, 40, 1).objects[1] = Test.floorObject("existing_floor")
Test.square(43, 40, 1).stairsBelow = true
move(cursor, 40, 40, true, false, 1)
Test.rendered = {}
move(cursor, 44, 40, true, false, 1)
assert(#Test.rendered == 3 and Test.rendered[3] == "42,40,1", "extend from the edge and stop before stairs")
assert(not Test.square(41, 40, 1):connectedWithFloor(), "the preview must not create any real floor support")
move(cursor, 44, 40, false, true, 1)
for x = 40, 42 do
    local action = Test.actions[1]
    assert(action.square.key == x .. ",40,1", "only start this floor after the adjacent floor exists")
    assert(action.item.objectInfo:getScript():getOnIsValid() == "BuildRecipeCode.floor.OnIsValid",
        "real actions must use the original floor validation")
    ISBuildAction.perform(action)
    replicate(action)
    Test.tick()
end
assert(#Test.actions == 0, "the row ends before the stairs")

Test.afford(3)
move(cursor, 60, 60, true, false, 1)
Test.rendered = {}
move(cursor, 62, 60, true, false, 1)
assert(#Test.rendered == 0, "the first tile needs real floor support")
