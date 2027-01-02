# Box an Animal

A Roblox game: train at your punching bag, step up to the line, and launch a rocket glove at wild animals. Each one gets punched into a gift box that grows while your luck rolls, then joins your pen and earns cash.

- 55 mythical animals in 6 zones, 6 sizes, 6 mutations, with about 20 kinds of face. Each zone has its own magic, and rarer animals carry more: gold bands, glowing marks and, for the best ones, a ring of pixel fire
- Cinematics: a short title scene the moment you join, every punch, egg hatching (the fire and colour build with each knock), new zones, new gloves, rebirth and the boss entrance. All can be skipped
- 12 gloves that fit every avatar, from plain mitts to ones with flames, orbiting coins, planets or a rainbow crown
- Bags with faces that go cross-eyed when hit, and shopkeepers that hop and greet you
- Anti-cheat: the server decides every catch, hit and purchase, checks movement, ignores or kicks spammers, and keeps promo codes off players' devices (`GuardService`, `NetServer`)
- Living pens: animals stand proudly at the fence, breathe and look about, then roar, stomp, beat their wings or hop. Little ones wander a few steps
- Original sound effects and four music tracks, made by `tools/sounds.py`
- A short night now and then: the punch zone shuts, training counts double, then a bell reopens it (`Config.Night`)
- 12 gloves, 7 punching bags that grow every level, pen spots, rebirths, index, daily rewards, codes
- Winter shop: 8 game passes, 14 products, Snowglobe Eggs with odds shown
- Timed events, and the Frost Cavern boss fight for crystals

## Play it in Studio

Open `BoxAnAnimal.rbxl` and press Play. Studs, icons and the finished animal models only appear after the publish step uploads them. Before that, surfaces are plain, icons are emoji, and animals are built from simple rounded parts.

## Controls

Everything works on touch, controller, and keyboard and mouse. Controller icons appear on the buttons while a controller is in use. Touch and PC show none.  The pictures come from Roblox, so PlayStation and Xbox players each see their own.

| Action | Controller (Xbox names) | Keyboard |
|---|---|---|
| Shop, Index, Gloves, Rebirth | Y, D-pad left, right, down | B, N, G, R |
| Animals, Rewards, Potions | RB, D-pad up, LB | F, H, P |
| Settings, Odds | View, R3 | K, L |
| Aim, move along the lane | Right stick, left stick | Drag, W and S |
| Box, hit the bag | RT | Space or click the glove |
| Lucky, Triple, Auto, Go home | X, Y, LB, B | 1, 2, 3, Q |
| Punch Frostmaw | RT | F or click |
| Upgrade boards | X | E |
| Throw a punch anywhere | RT | Z or click the glove |
| Menus | A select, B close, right stick scrolls | Mouse, X closes |

Buttons are set where they're used, with `Input.bind` and `Kit.hint`.

## Publish from GitHub

1. On create.roblox.com, make a new empty experience. Its server size is set for you.
2. Give your API key access to it: Universe Places (write), Assets (read and write), Game Passes and Developer Products (read and write).
3. In this repo: Settings, Secrets and variables, Actions. The key goes in the secret `ROBLOX_API_KEY`. Add the variables `BOX_UNIVERSE_ID` and `BOX_PLACE_ID`.
4. In Actions, open "Check and publish", press Run workflow and pick the branch `box-an-animal`. Every later push to that branch publishes too. Nothing runs until both variables are set. It tests the game, uploads pictures and new models, creates the passes and products, and publishes.

Store buttons say SOON until their item exists on Roblox.

## Where things are

| Folder | What it is |
|---|---|
| `src/shared/Config.luau` | Every price, odd, timer and reward. Start here to rebalance. |
| `src/shared/Animals.luau`, `Rules.luau` | Animals and the maths behind income, luck and range |
| `src/server/Services` | Saving, boxing, training, raids, shop, map. The server decides every catch. |
| `src/client/Controllers` | Aiming, cinematics, effects, sky, pens |
| `src/client/UI` | The UI kit, HUD and menus |
| `tools` | `icons.py` draws icons, `studs.py` the stud texture, `lowpoly.py` stacks the animals out of small bricks, `petart.py` makes their pictures, `logo.py` paints the title, `sky.py` paints the skies, `sounds.py` composes the audio, plus uploads and store setup |
| `tests` | `lune run tests/game.luau` (server and cheats), `lune run tests/play.luau 12` (a whole playthrough), `lune run tests/monkey.luau 12` (random mashing), `lune run tests/pens.luau` (every animal act and a full pen), `lune run tests/ui.luau 844 332 touch` (client on any screen size, played with a controller and a keyboard) |

Codes: `WINTER`, `KNOCKOUT`. Saving uses ProfileStore (Apache 2.0, in `vendor`).
