# Testing on Project Zomboid 42.21.0

Use the same test ZIP on the client and the main dedicated server. Extract it into the user `Zomboid/mods` directory. The resulting path is `Zomboid/mods/PZClickDragBuilding/42/mod.info`. For a server with `-cachedir`, use that cache's `mods` directory.

Start in a disposable solo save and enable **Click & Drag Building**. For dedicated multiplayer, stop the server, back up its profile and save, and install the mod. Append `PZClickDragBuilding` to the existing `Mods=` list with a semicolon. Start the server and connect using a client with the same ZIP. Use an agreed test area and a second client to confirm that placed objects appear on both.

## In-game checks

Use a character who meets the chosen recipes' skill requirements, with a usable tool for each recipe.

For the ghost error on 0.1.0, first select a recipe and hover its ghost for a few seconds before pressing the mouse button. The Lua error counter should stay steady. Rotate a wall while hovering, then start and release a short drag.

1. With build cheats off, choose a wooden floor. Carry a hammer, three planks and enough nails. Drag across five valid tiles. Expect three ghosts and three floors, with one plank and one nail spent per floor.
2. Put extra planks and nails on the ground or in a nearby container. Drag again. Only supplies in the character's inventory or carried bags should count or be used. Try a normal single click to check the existing Build menu behaviour.
3. Drag a floor across a square that already has that floor. The preview should stop at that square. Repeat with a blocker placed after release by a second player. The earlier pieces should still finish, and the row should stop at the changed square.
4. Rotate using the current Rotate Building binding and place a row of wooden wall frames. Test both wall directions and reverse the drag direction. Select a wall recipe and drag over the frames. Check that each finished wall replaces the frame on its own tile.
5. Cancel partway through a row by moving away. Completed pieces should stay. No later piece should start. Restart a new row after cancellation.
6. From an existing upper floor, start on the first empty tile beside it and drag at least three tiles out. Expect the entire affordable row to preview and each step to provide support for the next. Starting away from any supporting edge should show no row. PZ still checks for stairs and existing objects.
7. Join multiplayer and wait for the chat tab to finish loading. Expect one pink thank-you in local chat without sending a player message. In solo, check the console for the notice.

Record the exact game version, where the game ran, and the actual result of each check. If multiplayer stops before a piece appears, capture the client and server log entries around that attempt. To remove the mod, disable it in solo or remove its ID from the server's `Mods=` list while stopped. Use the pre-test backup if the test placements need to be undone.

## Offline checks

Compile `tests/PZLuaChecks.java` with `javac -d dist/check-classes tests/PZLuaChecks.java` from this repository. From the PZ installation directory run `jre64/bin/java.exe -cp "projectzomboid.jar;<project>/dist/check-classes" PZLuaChecks "<project>"`. The harness runs the mod's Lua and the installed floor recipe predicate in PZ's Kahlua VM. It simulates game input, materials, placement and chat.
