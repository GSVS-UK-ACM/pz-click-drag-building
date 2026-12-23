# Click & Drag Building for Project Zomboid

Choose a wall, frame or floor in the Build menu. Hover it in the world and press the Rotate Building key (`R` by default) to turn a wall. Hold the build button and drag along the grid. Release to build the previewed pieces one at a time, starting where you pressed the button.

A row uses one recipe. Drag a row of frames, then select the wall recipe and drag across those frames to finish them. Floor rows follow the dominant grid axis. Wall rows follow the chosen wall edge.

To extend an upper floor, start on the first empty spot next to the existing floor and drag out. Each new tile gives the next tile something to connect to.

The preview ends at the first blocked tile or when your carried supplies run out. If a tile or your supplies change while the character is building, the row stops. You can cancel using the usual timed-action controls. A drag selects its own carried supplies. A single click still uses the Build menu's selected ingredients and PZ's single-piece placement.

## Gameplay

![Gameplay demo showing a wooden floor preview dragged into a row, then built tile by tile](docs/media/click-and-drag-building.gif)

![Row of wooden wall frames along the edge of a plank deck](docs/media/wall-frame-row.png)

![Translucent wall previews lined up beside a fire and rescue van](docs/media/wall-placement-preview.png)

## Test build

The mod ID is `PZClickDragBuilding`. The target is Project Zomboid 42.21.0 in solo and dedicated multiplayer. See [the handover](docs/HANDOVER.md) for verified results and outstanding checks.

Copy `src/PZClickDragBuilding` to the game's user `mods` folder and enable **Click & Drag Building** in a disposable save. Before using it on a dedicated server, install the same test build on the server and clients and add `PZClickDragBuilding` to the server's `Mods` list during an agreed test window.

Use [the acceptance checklist](docs/TESTING.md) to test installation and play through the building cases. Run `pwsh -NoProfile -File tools/Build-TestPackage.ps1` to create the manual-install ZIP in `dist/`.

## Support

If you find a bug or have an idea for building controls, open an issue with the PZ version and the recipe you used. [Project issues](https://github.com/GSVS-UK-ACM/pz-click-drag-building/issues)
