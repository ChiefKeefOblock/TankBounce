# Tank Bounce

![Tank Bounce](thumbnails/thumbnail-battle.png)

A top-down Roblox tank battle in a **new random maze every round**. Bullets **bounce off the walls**,
including back into you. 2–8 players, free-for-all. Earn coins to unlock tanks, guns, colors and materials.

## Quick start (no coding needed)
1. Download **`TankBounce.rbxlx`** from this repo.
2. Open it in **Roblox Studio** and press **Play**. A single player can start a practice round in Studio.
3. To test multiplayer: **Test** tab > **Clients and Servers** > 2 players > **Start**.

## Controls
| | Keyboard | Gamepad | Phone/tablet |
|---|---|---|---|
| Drive / turn | WASD or Arrow keys | Left stick | Thumbstick |
| Fire (hold = auto) | Space, F or Left click | RT or A | FIRE button |
| Shop | B | Y | SHOP button |

## Content
**Tanks** (each with its own trait): Rookie, Speedster, Glass Cannon (x2.5 damage, 40 HP), Juggernaut (260 HP),
Regenerator (heals over time), Vampire (lifesteal), Phantom (turns invisible).

**Guns:** Classic, Twin, Shotgun, Ricochet (speeds up each bounce), Sniper, Minigun, Heavy Cannon.

**Cosmetics:** 14 colors (including Gold and animated Rainbow) and 11 materials (Neon, Glass, Ice, Force Field…).

**Coins:** +15 per kill, +30 per round win, +5 per round played. The optional VIP pass doubles them.

## Project layout
```
default.project.json     Rojo project: maps src/ into the Roblox game tree
src/shared/   -> ReplicatedStorage.Shared
  Config.luau            round timing, rewards, maze size, Robux product IDs
  Items.luau             every tank / gun / color / material (add new items here)
  Maze.luau              seeded maze generator (server + clients build identical mazes)
  BulletSim.luau         deterministic bouncing-bullet physics
  TankBuilder.luau       builds tank models from parts
src/server/   -> ServerScriptService.Server
  init.server.luau       round loop
  Arena.luau             builds floor + walls, picks spawn points
  Combat.luau            firing, hits, damage, tank traits
  DataService.luau       saving (DataStores), shop purchases, Robux receipts
src/client/   -> StarterPlayerScripts.Client
  init.client.luau       client entry point
  Controls.luau          tank-style driving + firing
  CameraController.luau  top-down camera fitted to the arena
  Bullets.luau           draws bullets (runs the same physics locally)
  TankFx.luau            rainbow paint + Phantom cloak
  UI.luau                HUD, kill feed, shop
thumbnails/              game thumbnails/icons + generator.html that drew them
TankBounce.rbxlx         ready-to-open place file built from src/
```

## Editing the code (developers)
The code lives in `src/` and is synced into Studio with [Rojo](https://rojo.space):
1. Install the tools: `aftman install` (or `rokit install`), which installs Rojo 7.4.4.
2. Install the Rojo plugin in Studio (Plugins tab, or `rojo plugin install`).
3. Run `rojo serve` in this folder, then click **Connect** in the Studio Rojo plugin.
4. Edit files in `src/`. Changes appear in Studio live.

To rebuild the place file: `rojo build default.project.json -o TankBounce.rbxlx`

### How networking works
The server runs the bullet simulation and decides all hits. When a gun fires, the server only sends the
bullet's starting position, direction and speed. Every client runs the same deterministic simulation
(`BulletSim`, fixed 1/240 s ticks) on the same seeded maze, so bullets look smooth without streaming positions.

## Saving
Progress is saved with DataStores. To test saving in Studio:
**Game Settings > Security > Enable Studio Access to API Services** (the game must be published).

## Robux purchases (optional)
1. Publish the game, then go to create.roblox.com > your game > **Monetization**.
2. Create a **Pass** (VIP) and **Developer Products** (coin packs), then copy their IDs.
3. Paste the IDs into `src/shared/Config.luau` (`VipGamepassId`, `CoinPacks`).

Items left at `0` are hidden from the shop.
