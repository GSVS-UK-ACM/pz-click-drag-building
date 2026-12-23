local startGame, tick
local server, client = true, false
local logCount, notices = 0, 0

function isServer() return server end
function isClient() return client end
function print(line)
    assert(line:find("Thanks for playing Click & Drag Building", 1, true))
    logCount = logCount + 1
end

Events.OnGameStart = { Add = function(callback) startGame = callback end }
Events.OnTick = {
    Add = function(callback) tick = callback end,
    Remove = function(callback)
        assert(tick == callback)
        tick = nil
    end,
}

testNoticeLoader()
startGame()
assert(logCount == 0 and not tick, "no notice on server")
server = false
startGame()
assert(logCount == 1 and not tick, "solo writes one console notice")
client = true
startGame()
assert(logCount == 1 and tick, "wait for multiplayer chat without repeating the log")
tick()
assert(tick, "keep waiting while the chat tab is missing")

ISChat = {
    instance = { defaultTab = { tabID = 0 } },
    addLineInChat = function(message, tabId)
        local text = message.getTextWithPrefix()
        assert(tabId == 0 and text:find("<RGB:1.00,0.55,0.80>", 1, true) == 1)
        assert(text:find("GSVS-UK-ACM/pz-click-drag-building#support", 1, true))
        assert(message.getAuthor() == nil)
        notices = notices + 1
    end,
}
tick()
startGame()
assert(notices == 1 and not tick, "one pink notice in the local multiplayer chat")
