# Future Warfront

A near-future conquest shooter for phones and computers, made in Godot 4.3. Play it at https://gametapgo.com/games/future-warfront/

20 against 20, blue against red, with robots, robot dogs and drones on top. Hold the flags and run the other side out of tickets. Every building in the city can come down, the rubble stays as part of the map, and a full day and night passes every eight minutes.

## Where things are
- `src/plan.gd`: the whole map in numbers (streets, buildings, flags, bases). Change the map here.
- `src/city.gd`, `src/geo.gd`: build the map from the plan, and the custom shapes for barriers, skyway and props.
- `src/structure.gd`, `src/rubble.gd`, `src/fx.gd`: damage, collapse, rubble you can climb, dust and explosions (from Global Mecha Strike).
- `src/daynight.gd`: the clock, sun, moon and sky.
- `src/unit.gd`, `src/player.gd`, `src/game.gd`, `src/nav.gd`: soldiers and robots, the player, the match, and finding the way.
- `src/hud.gd`, `src/bridge.gd`: screen and thumb controls, link to Aurora, and lighter drawing on slow phones.
- `web/`: the page and Aurora's guide. `bash web/publish.sh <gametapgo folder>` exports the game and puts it there.

- `src/vehicle.gd`, `src/shapes.gd`: everything you can drive, ride or fly, and the placeholder bike and glider shapes. Put a finished model in at `Vehicle._look`.
- `src/stage.gd`: the tight stages for the round games, drawn as floor plans in letters. `src/mesa.gd`: the desert map. `src/carriers.gd`: the two landed carriers and the lanes between them. `Plan.LEVELS` says which maps each game offers.
- `src/army.gd`: the soldiers and civilians (from Homelancer) and the shader that turns armour and machines to the side's colour. `src/flame.gd`: thrusters.
- `tools/army.gd`, `tools/machines.gd`: turn lightened models into game scenes.
- `src/interior.gd`, `src/rooms.gd`: buildings with an inside, their doors, glass and lift, and the floors behind broken shells.
- `src/rounds.gd`: the bomb and hostage games. `src/tools.gd`: flashlight, laser, night vision.
- `src/grapple.gd`: the hook. `tools/sfx.py` makes the glass, door, engine, hook and sniper sounds.

## Check it
`godot --path . -- --test=war --out=/tmp/shots` plays a battle and takes pictures. Other tests: `look`, `boom`, `bots`, `cover`, `rooms`, `shell`, `garage`, `drive`, `arms`, `eyes`, `menu`, `hostage`, `soak`. Add `?demo=1` to the web address and it plays itself.

## Next
Computer players in vehicles, finished models in place of the bike and glider shapes.
