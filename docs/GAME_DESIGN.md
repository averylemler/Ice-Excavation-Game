# Game Design Document

> Working title: **Frostbound** (placeholder, change any time)
> Engine: Godot 4.7.2 · Language: GDScript · Platform: PC (Steam)
> Status: Draft v0.1 (2026-12-06). Owner: Avery. Living document: update it when a design decision changes.

---

## 1. One-line pitch

A realistic first-person co-op game where you and up to 3 friends chip a frozen creature out of a giant block of ice, sell the ice you remove, buy better tools, and work your way up from a frozen fox to a woolly mammoth and beyond.

## 2. Reference games and what we take from them

| Reference | What we borrow | What we do differently |
|---|---|---|
| Moon Sweepers | Co-op, simple repeatable action, constant visible progress, upgrade ladder | Our action carves a 3D shape instead of sweeping a surface |
| No Asteroids | Dig into a big object, sell what you remove, upgrade to dig faster | There is a *prize* inside. Careful digging near it matters |

The feeling we want: "one more swing". Every hit removes a visible piece of ice, every trip to the sell crate gives money, every upgrade makes the next block go noticeably faster.

## 3. Core loop

```
 Chip ice  ->  Collect ice  ->  Sell ice  ->  Buy upgrades / tools
    ^                                               |
    +-----------------------------------------------+
                         |
            Free the specimen fully  ->  Big reward + unlock next, bigger specimen
```

1. **Chip.** Aim at the ice and hit it. Each hit removes an irregular, organic piece of ice exactly where you aimed (no cubes). Bigger tools remove bigger pieces.
2. **Collect.** Removed ice goes straight into your pack, which has limited space. When it's full, walk it to the sell crate. Bigger packs are an upgrade.
3. **Sell.** Bring the pack to the sell crate. Money depends on how much ice you sold.
4. **Upgrade.** Spend money on better tools and upgrades (bigger pack, faster swings, wider hits).
5. **Excavate.** The goal of each block is to fully expose the specimen inside. Freeing it pays a big bonus and unlocks the next, larger specimen.

## 4. The twist that makes it more than a clicker: precision near the specimen

Big tools are fast but clumsy. If you hit the specimen itself, you damage it and its final bonus goes down. So the game naturally shifts between:

- **Bulk phase:** big, fast tools to clear lots of ice far from the specimen (makes money).
- **Detail phase:** small, precise tools near the specimen (protects the bonus).

That gives every tool a purpose for the whole game, instead of the starter tool becoming useless. *(Open question Q3: confirm we want specimen damage.)*

## 5. Finds (progression)

Since 2026-12-07 the whole game is one open pit (the single-block levels are gone, Avery). Progression is depth: each layer needs a better tool and holds bigger, rarer finds, from bones and fish near the top to a UFO at the bottom, with rumor letters pointing at an ancient civilization deeper still. Goal: at least 100 kinds of finds over time.

## 6. Tools and upgrades

Tools are defined as data (see Architecture doc), so designers can tune them without touching code.

| Tool (proposal) | Hit size | Speed | Precision | Notes |
|---|---|---|---|---|
| Ice pick (starter) | Small | Medium | High | Always useful near the specimen |
| Chisel + mallet | Small | Slow | Very high | Detail tool, minimal specimen damage |
| Pickaxe | Medium | Medium | Medium | First real upgrade |
| Jackhammer | Large | Fast | Low | Bulk tool |
| Heat lance / steam drill | Large, melts | Continuous | Low | Late game, no chips, faster pay |
| Hair Dryer, Heat Gun (built) | Smooth melt | Fast | High (gentle) | Side branch: safe next to finds; water worth 20% of ice, kept only with the Water Canister |
| Blowtorch, Steam Lance, Thermal Lance (built) | Wide melt / 1.4 m tunnel / 2 m beam | Fast | High (gentle) | Late heat tools: Black Ice, then Primordial Ice |
| Hand Saw, Ice Auger, Chainsaw (built) | Saws draw a cut line and cut blocks out (35 cm / 70 cm deep); blocks over 40 lbs must be sawn smaller to carry / 70 cm narrow hole | Medium / medium / very fast | Medium / medium / very low | Ladder steps between the Ice Pick and the Jackhammer. The chainsaw shreds finds |
| Mining Laser (built) | 2 m beam from 8 m away | Medium | Perfect | Top of the ladder: cuts every layer and never harms a find |

**Twist:** fast tools hurt finds and gentle ones don't, so players keep switching instead of only using the newest. The tech tree shows each tool's "Gentle / Careful / Rough on finds" line and the deepest layer it cuts.

Upgrades are permanent stat boosts: pack capacity, swing speed, hit size, sell price, move speed while carrying.

## 7. Economy (starting numbers, will be tuned in playtests)

- Ice sells per litre removed. Start value: **$1 per litre**.
- Tier 1 block (1.5 m cube, minus the fox) is about **3,000 litres**, so roughly $3,000 for clearing all of it.
- First upgrade costs about **$400**, so the player gets their first upgrade within ~3 to 4 minutes.
- Freeing the specimen pays a bonus = base bonus x (specimen condition %).

## 8. Multiplayer

- Co-op only, 1 to 4 players.
- One player hosts, friends join through Steam (see Architecture doc, section "Networking explained").
- Everyone works on the same ice block at the same time.
- *(Open question Q2: shared team wallet or separate wallets?)*

## 9. Art and audio direction

- **Realistic.** The ice is the star: clear, refractive, slightly blue, with frosty, cloudy surfaces where it was freshly chipped, and the specimen visible as a dark shape through the ice from the start. Seeing it slowly sharpen is the main reward.
- Setting (proposal): a research tent / dig site on a glacier, with a sell crate, a tool shop table and a heater.
- Audio: satisfying crunchy hit sounds that change with tool size; a distinct "crack" sound when a large chunk breaks off.
- Milestone 1 uses placeholder art. Realistic art comes after the loop is proven fun.

## 10. Milestone 1 scope (playable single-player prototype)

In scope: one player, one ice block with an Arctic fox placeholder, one starter tool, collect and sell ice, one upgrade, freeing the fox, save and load. Built on the multiplayer-ready architecture, but no online play yet.

Out of scope: Steam, online play, more specimens, final art, menus beyond the basics.

Full task list: [MILESTONE_1.md](MILESTONE_1.md).

## 11. Open questions for Avery

These are design choices only you should make. Each has a default we will use until you say otherwise.

| # | Question | Default we will build with |
|---|---|---|
| Q1 | How does chipped ice become money? | **Decided 2026-12-06:** pack with limited capacity, walk to sell crate |
| Q2 | Co-op money: one shared team wallet, or each player earns their own? | Shared team wallet |
| Q3 | Should hitting the specimen damage it and lower the reward? | Yes |
| Q4 | First specimen: Arctic fox OK? | Arctic fox |
| Q5 | Working title | Undecided, see Roadmap "Game title". In-game company: Permafrost Recovery Co. |

## 12. Roadmap (ideas from Avery, not built yet)

| Idea | Notes |
|---|---|
| **Expeditions** (built 2026-12-09) | After you claim a pit's giant final find, a new expedition starts at a new site (5 sites, each with its own sky) with a different giant find. The museum, Bearville, money and tools carry over (Avery). Each pit holds only about half of all finds and buries the ones you haven't collected first, so every regular find is collected in 2 to 3 expeditions, never all in one (Avery). Target: 150 regular finds + 5 giant finds. **Prestige** (a reset with permanent bonuses) maybe later, not built. |
| **Walk-in museum** (built 2026-12-09) | The owl's museum is a building past the rim, a boardwalk from camp: small finds on tables, medium on podiums, large on large stands, giant finds at real size in their own Giant Finds Hall (Avery). The building is a European hall made of ice, with arched windows, vaulted ceilings and a great chandelier (Avery, built 2026-12-26). It curves along the pit's edge, and its ice changes colour with the environment: blue, green, amber, red, pink (Avery, built 2026-12-31). Each stand has a label with when the find was first found (date and expedition) and its best quality (Avery). |
| **Bearville grows big** (tall buildings built 2026-12-26) | Taller buildings from deeper ice (Avery): townhouses from Blue Ice, apartments and a clock tower from Ancient Blue Ice, high rises from Black Ice, skyscrapers and a stadium from Primordial Ice. Only a plan: districts, one per expedition, permafrost and town perks (`docs/BEARVILLE_GROWTH.md`). |
| **Nano Scalpel** and other futuristic precision tools | Top of the tool ladder: extremely precise, extremely expensive. Also "coming later" in the tech tree. |
| **Home base** | A place of your own between digs (Avery). Collections from digs can decorate it; later a **museum** to display your finds. Ties in with uses for water (plants, pets) and the compendium. |
| **Uses for water** | Later: water plants at your base, give water to pets. Gives meltwater a purpose beyond selling. |
| **Find looks worse as condition drops** | Cracks, chips or discolouring on the find as condition falls. |
| **In-game company: Permafrost Recovery Co.** | The player works for this company (Avery's pick). It is not the game's title. Future expansions can be divisions, for example "Permafrost Recovery Co. Space Division" digging meteorites, or digging into rock instead of ice. |
| **Open pit** (the whole game since 2026-12-07; an irregular circle 31 to 39 m across at the top for Standard, 42 m deep in 7 layers, 50 % wider at the bottom, mounds with starter finds, "Dig here" sign, loading screen) | One big pit (Avery). The endpoint is the chamber under the last layer; finds random each game but standard by layer (small and common near the top, rarer and bigger deeper). The old single-block levels were removed. |
| **Rumors and the end goal** | Letters at camp (later a snowbird drops them off) point to the next layer. The big end-goal rumor: an **ancient civilization** deep in the ice, bigger than any single find. The trial has the letters; the civilization itself is not built yet. |
| **Scanner, more levels** | Built: Find Scanner I to III (key R). Ideas for later: a map of what it found, a direction ping, showing how deep a find is. |
| **Automation** (first part built 2026-12-14) | Built: **Ice Robot** ($3,000, G) bores straight down to the bottom and leaves a shell of ice around every find so you still free it by hand; **Hoppers** ($3,000 upgrade) beside the pit catch the ice the robots launch in a high arc and hold it, or feed **Conveyor Belts** to **Block Compactors** whose blocks sell for 1.5x ($5,000) and on to **Trading Chutes** ($8,000) that sell what arrives; build as many lines as you like, each machine and belt from a paid blueprint filled with ice from your pack ($500 for the first machine of a kind, $1,000 more for each next one, belts $50 per metre); **Second Ice Robot** ($8,000). **Line machines** (built 2026-12-22): **Belt Splitter** ($6,000), **Storage Silo** ($8,000), **Sorter** ($20,000) and **Ice Polisher** ($30,000), whose blocks sell for more; Blue Ice and deeper comes out as **clear ice**. The **Bear Artist** ($150,000, from 33 m) carves clear ice into sculptures to sell or put up in Bearville. **Bear workers** (built): unlock with 3 igloos in Bearville, $500 doubling, $50 a day, right-click for a job (digger, hauler, conveyor operator); haulers take ice from digger bears and from compactors with no belt to sell on, and bring it to the bear shop, the hopper you pick, or up the bucket lift from deep in the pit; hoppers can be renamed. **Depth milestones** (built): 3 m Firn (celebration only), 7 m conveyors, 12 m second robot, Ice Polisher and Sorter, 18 m Grand Opening, Winter Festival and Penguin Tour Guide, 25 m blast charges (later), 33 m bear artist. Only runs while you play (Avery). Ideas for later (Avery): robot + charging console it returns to, drill speed / range / battery upgrades, robots that pick the nearest sector, a heat drill or melt lance, blast charges (mid to late game, warn near finds, up to 50 % damage), machines that cost stored ice, sculptures in the museum, moving the camp beside the pit with a bridge over it. |
| **More pit machines** | More ways to move ice from deep down and pack it tighter as the pit grows (Avery). |
| **Final finds (the end goal)** | One giant, life-size find at the very bottom of every pit, picked per expedition from 5 (ones not found yet first): a **steam tugboat**, a **statue of Mosswick's great tree**, a **Spinosaurus skeleton**, an old **mining locomotive** and a **jade dragon** (Avery). Dig through the last ice and you drop slowly into a small rock chamber where it stands; walk up and press E to claim it (bonus $10M, once per pit). A rope by the wall takes you back to camp. The lost city below the chamber will be the finale. |
| **Very deep pit that widens as it goes down** | Built 2026-12-08: 42 m deep (was 23.5), layers 3 to 9 m thick, rim 50 % wider at the bottom, chamber below. Play time per pit needs a fresh estimate. |
| **More finds (toward 100)** | Angler fish and other sea creatures; original stand-ins for the characters Avery mentioned, since those belong to other games and shows, such as a frozen ice king in a crown of icicles and a blocky pixel miner with blocky pixel animals and tools. Planned in the "Plan and generate 100 finds" thread. |
| **Character customization** | Maybe, later (Avery). |
| **Sell stand with an animal buyer** | The sell crate becomes a shop stand where you sell your ice to an animal, such as a bear or a penguin, so the ice feels like it goes to a good cause (Avery). |
| **Game title** | Undecided. Should say what the game is and leave room for expansions beyond ice (rock, meteorites), so avoid "ice" in the name. Avery likes "Permafrost" and "Deep Freeze" as words, and "Excavation" as a theme. |

## Change log

| Date | Change |
|---|---|
| 2026-12-06 | First draft |
| 2026-12-06 | Q1 decided: pack + walk to sell crate |
| 2026-12-06 | Roadmap section: laser, precision tools, condition looks, Permafrost Recovery Co., cold cases, title notes |
| 2026-12-06 | Roadmap: heat tools (hair dryer, heaters) that melt ice |
| 2026-12-06 | Roadmap: melting is faster but water is worth less, Water Canister upgrade, uses for water |
| 2026-12-07 | Roadmap: home base, decorations from collections, museum |
| 2026-12-07 | Pit round 2: bigger pit, 7 layers, mounds, scanner and tether built |
| 2026-12-07 | Open pit trial (Avery's answers), rumors and ancient civilization end goal, rappel hooks and tether |
| 2026-12-07 | Heat tools built: Hair Dryer, Heat Gun, Water Canister (moved off the roadmap) |
| 2026-12-07 | Rappel hooks built: H hangs a rope over an edge, ropes climb at 6 m/s (moved off the roadmap) |
| 2026-12-08 | Title screen and settings built (moved off the roadmap); pit sizes; find spacing by layer; faster upgrade prices; roadmap: final finds, very deep widening pit, more finds |
| 2026-12-09 | Late-game tools built: Hand Saw, Ice Auger, Chainsaw, Mining Laser (replaces the Laser Cutter idea), Blowtorch, Steam Lance, Thermal Lance |
| 2026-12-07 | Cold cases built: 6 cases, "Cases" tab in the Pit menu, a reward when a case closes (moved off the roadmap) |
| 2026-12-09 | Expeditions, finds spread over 2 to 3 expeditions, walk-in museum, Bearville growth plan |
| 2026-12-14 | Automation: Ice Robot, Hopper, conveyor belts and Block Compactor, second robot, bear workers, depth milestones; Avery's later automation ideas on the roadmap |
| 2026-12-19 | Saws cut drawn lines: draw on the ice, the saw cuts along it, closed shapes pop out as ice blocks; blocks over 40 lbs must be sawn smaller to carry and sell (1.25x the price of chipped ice) |
| 2026-12-26 | Guide for the first 30 minutes built: the polar bear leads the first dig, the next goal on screen, first-time hints |
