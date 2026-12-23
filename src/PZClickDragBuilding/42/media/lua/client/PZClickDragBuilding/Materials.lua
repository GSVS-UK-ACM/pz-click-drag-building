local Materials = {}

-- Use the same carried containers the Build menu can see, including equipped
-- bags. The loot pane also holds the special container that refreshes ground
-- items, so it must stay out of both the recipe planner and the timed action.
function Materials.carriedContainers(character)
    local containers = ArrayList.new()
    containers:add(character:getInventory())
    local inventory = getPlayerInventory(character:getPlayerNum())
    local backpacks = inventory and inventory.inventoryPane.inventoryPage.backpacks
    for _, entry in ipairs(backpacks or {}) do
        if not containers:contains(entry.inventory) then
            containers:add(entry.inventory)
        end
    end
    return containers
end

function Materials.refresh(cursor)
    cursor.containers = Materials.carriedContainers(cursor.character)
    cursor.buildPanelLogic:setContainers(cursor.containers)
    return cursor.buildPanelLogic
end

function Materials.affordable(cursor, requested)
    if cursor.character:isBuildCheat() then
        return requested
    end
    local logic = Materials.refresh(cursor)
    if not logic:canPerformCurrentRecipe() then
        return 0
    end
    -- PZ's recipe counter handles alternate inputs, reusable tools and uses
    -- on a single item without reserving or consuming anything.
    return math.min(requested, logic:getPossibleCraftCount(true))
end

return Materials
