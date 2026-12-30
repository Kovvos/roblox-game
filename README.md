# Dig for an Egg

A multiplayer Roblox digging simulator. Dig up eggs, hatch them into 40 pixel animals, train your speed, outrun five guardians, and stop thieves.

## How publishing works

Every push to `main` type-checks the code, plays the game offline with fake players, builds the place with Rojo and publishes it. It needs one repository secret, `ROBLOX_API_KEY`. What the key may do decides what you get:

| Permission on the key | What it turns on |
|---|---|
| `universe:publish` | Publishing. Required. |
| Assets API, read and write | Fine-pixel models with studs. Without it, animals and scenery are built from chunkier boxes. |
| `game-pass` read and write, `developer-product` read and write | Creates the game passes and products once and shows the Store. Without it, the Store button stays hidden. |
 To publish again without a change: Actions, "Check and publish", Run workflow.

If GitHub Actions is down, open a Codespace on this repo and run `bash tools/publish.sh`. It asks for your Roblox API key and doesn't save it.

Edits made to the place in Roblox Studio are replaced by the next publish. Change the files here instead.

## Set these once on the Creator Dashboard

- **Server size: 8.** There are eight bases.
- Keep the game private until you have playtested it.

## Where everything goes

Rojo places all of this for you from `default.project.json`. There is nothing to insert by hand. The map, eggs, shovels and menus are built by code when the game starts.

| Folder here | Place in Roblox | What it is |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | ModuleScripts used by server and client |
| `src/server/Main.server.luau` | `ServerScriptService.Server.Main` | Script that starts the server |
| `src/server/Services` | `ServerScriptService.Server.Services` | Server ModuleScripts |
| `src/client/Main.client.luau` | `StarterPlayer.StarterPlayerScripts.Client.Main` | LocalScript that starts the client |
| `src/client/Controllers`, `src/client/UI` | Same `Client` folder | Client ModuleScripts |
| `vendor/ProfileStore.luau` | `ServerScriptService.Vendor.ProfileStore` | Saving library (Apache 2.0) |

### Shared

| Module | Job |
|---|---|
| `Config` | Every price, odd, timer and reward. Start here to rebalance. |
| `Eggs`, `Creatures` | Names of the 40 eggs, 40 animals and 5 guardians |
| `Rules` | Income, luck, costs and odds. The menus use the same maths as the server. |
| `ModelLibrary`, `EggModel`, `ShovelModel` | Build any animal, egg, monster, prop or shovel |
| `Voxels`, `ModelBounds`, `ModelIds`, `StoreIds` | Written by the tools. Don't edit by hand. |
| `Grid`, `Format`, `Net` | Pit layout, number formatting, remote names |

### Server

| Service | Job |
|---|---|
| `DataService`, `Sessions` | Saves and live player state |
| `NetServer`, `SecurityService` | Request checks, movement checks |
| `MapBuilder`, `BaseService` | The island and the eight bases |
| `DigService`, `CarryService` | Digging, finding, carrying, banking |
| `StealService`, `LairService` | Stealing and defending, the five guardians and their eggs |
| `TrainService` | Treadmills and the Dash race |
| `StoreService` | Game passes, products, receipts, hatching |
| `Showcase`, `ModelLoader` | Things on display, uploaded models |
| `ShopService`, `GearService`, `RewardService`, `LeaderboardService` | Buying, shovels, gifts and goals, top ten boards |

## Stealing rules

- Only eggs on stands can be stolen, one at a time, by holding the prompt for 2.5 seconds.
- Locked eggs (up to 3), shielded bases and protected bases are safe.
- New players are protected for their first 10 minutes. Stealing ends your own protection.
- The thief is slowed and has 90 seconds to get home. The owner can hit them to get the egg back.
- After a successful steal the victim is protected for 2 minutes, and that thief can't return for 5.
- A thief who leaves, dies or teleports returns the egg. An owner who leaves mid-chase loses it.

## Remotes

Each one is rate limited and type checked in `NetServer` before anything else runs.

| Remote | Sends | Per second | Server checks |
|---|---|---|---|
| `Dig` | tile number | 20 | alive, distance, zone unlocked, swing speed, tile not empty |
| `Bonk` | nothing | 3 | a thief holding your egg is within 12 studs |
| `Buy` | item name | 8 | cash, next in order, not maxed |
| `Egg` | action, egg id | 8 | you own it, not mid-steal, lock and space rules |
| `Bulk` | action | 2 | skips locked and mid-steal eggs |
| `Rebirth` | nothing | 1 | cash |
| `Shield` | nothing | 1 | recharge |
| `Claim` | reward id | 3 | not claimed, earned, server's own date |
| `Setting` | name, on/off | 4 | known setting |
| `Ready` | nothing | 1 | starts sending your save |
| `Train` | on/off | 3 | at your own treadmill, bag empty |
| `Tap` | nothing | 6 | only while training, bonus capped at x1.5 |
| `Trail` | trail number | 3 | you own it |
| `Potion` | potion name | 3 | cash |
| `Prompt` | item name | 1 | only opens Roblox's own purchase window |

Prices, positions, odds and rewards are never accepted from a client.

## Models

`tools/sculpts` holds every animal, egg and prop as simple shapes. To change one:

1. Edit its line in `tools/sculpts/Creatures.luau`.
2. `rojo sourcemap default.project.json -o sourcemap.json`
3. `lune run tools/export.luau`
4. `python3 tools/voxelize.py` (needs numpy, scipy, trimesh and pillow)

## Music

Four tracks from APM Music in Roblox's own audio library: Happy Song, Night Out, Running and Stadium Rave. The ids are at the top of `src/client/Controllers/Music.luau`.

## Paid items

Prices are in `Config.Passes` and `Config.Products`. They are used once, when an item is first created. After that, change prices on the Creator Dashboard. Nothing random is sold for Robux, and every item's effect can be reached by playing.

## Tests

- `lune run tests/game.luau` plays the server, including cheating attempts.
- `lune run tests/screens.luau` runs the client, opens every menu and fires every effect.
- `lune run tests/pacing.luau` shows how long each milestone takes after a balance change.

Run `rojo sourcemap default.project.json -o sourcemap.json` first. The tests use a stand-in for Roblox, so they don't cover physics, sound, saving to Roblox's servers or how it feels to play.
