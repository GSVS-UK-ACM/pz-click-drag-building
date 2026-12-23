-- Multiplayer can open the default chat tab after the game starts.
local thankYou = "[PZClickDragBuilding] Thanks for playing Click & Drag Building and supporting GSVS UK ACM! " ..
    "Visit our GitHub for ways to support the project: https://github.com/GSVS-UK-ACM/pz-click-drag-building#support"
local notice = {
    getTextWithPrefix = function() return "<RGB:1.00,0.55,0.80> " .. thankYou end,
    getAuthor = function() return nil end,
}
local logged = false
local posted = false
local chatDeadline

local function postWhenChatReady()
    if isClient() and getTimestampMs() < chatDeadline then
        local chat = ISChat and ISChat.instance
        local tab = chat and chat.defaultTab
        if not tab or tab.tabID == nil or not ISChat.addLineInChat then return end

        -- Add to local chat history without sending a message to other players.
        local ok, problem = pcall(ISChat.addLineInChat, notice, tab.tabID)
        posted = ok
        if not ok then
            print("[PZClickDragBuilding] Could not display the support notice in chat: " .. tostring(problem))
        end
    end
    Events.OnTick.Remove(postWhenChatReady)
    chatDeadline = nil
end

Events.OnGameStart.Add(function()
    if isServer() then return end
    if not logged then
        logged = true
        print(thankYou)
    end
    if isClient() and not posted and not chatDeadline then
        chatDeadline = getTimestampMs() + 30000
        Events.OnTick.Add(postWhenChatReady)
    end
end)
