# Completed Quest XP

A small World of Warcraft addon for the **WoW Forever** client that shows how much XP you'll get from turning in the completed quests currently in your quest log.

![Completed Quest XP screenshot](screenshots/main.png)
<!-- TODO: add screenshots to the screenshots/ folder -->

## Features

- **XP total:** a small, movable text box, e.g. `Quest XP: 4,200 (35%)`. The percentage is how much of your current level that XP would fill.
- **Level-up check mark:** a green ✓ appears when your completed quests are worth enough XP to reach the next level.
- **Chat alert and ding:** when your completed-quest XP crosses the level-up threshold, a message appears in chat and the level-up sound plays.
- **Tooltip:** hover over the box to see each completed quest and its XP reward, plus how much XP you still need (or how much extra you'll have).
- Counts quests with no objectives (e.g. "talk to X" quests) and skips failed quests.
- Saves the box position and settings between sessions.

## Installation

1. Download the latest version from this repository (or the Releases page).
2. Copy the `CompletedQuestXP` folder from the newest version folder (currently `v1.2/CompletedQuestXP`) into your game's AddOns folder:
   ```
   World of Warcraft/<forever client folder>/Interface/AddOns/CompletedQuestXP
   ```
   The folder must be named exactly `CompletedQuestXP`.
3. Restart the game, or type `/reload` if you're already logged in.
4. On the character select screen, open **AddOns** and make sure **Completed Quest XP** is enabled.

Only install one version at a time. Each version uses the same folder name and keeps your saved settings.

## Commands

| Command | Description |
|---|---|
| `/cqxp lock` | Lock the box in place |
| `/cqxp unlock` | Unlock the box so you can drag it |
| `/cqxp reset` | Move the box back to its default position |
| `/cqxp percent` | Show or hide the percent-of-level value |
| `/cqxp sound` | Turn the level-up ding on or off |
| `/cqxp test` | Preview the chat alert and ding |
| `/cqxp show` / `/cqxp hide` | Show or hide the box |

## Screenshots

<!-- TODO: replace these placeholders with real screenshots -->

| XP box | Tooltip | Chat alert |
|---|---|---|
| ![XP box](screenshots/xp-box.jpg) | ![Tooltip](screenshots/tooltip.jpg) | ![Chat alert](screenshots/chat-alert.jpg) |

## Known limitations

- Quests show no XP at max level, so the total reads 0.
- If the game hides XP values from addons ("secret values"), the affected numbers are skipped instead of causing errors.

## Compatibility

- Client: World of Warcraft Forever (interface `16001`)
- If the game lists the addon as out of date, run `/dump select(4, GetBuildInfo())` and update the `## Interface:` line in the `.toc` file to match.

## Repository layout

Each feature release lives in its own version folder:

| Folder | Version | Changes |
|---|---|---|
| `CompletedQuestXP/` | 1.0.0 | XP total display, tooltip, movable frame |
| `v1.1/CompletedQuestXP/` | 1.1.0 | Level-up check mark |
| `v1.2/CompletedQuestXP/` | 1.2.0 | Chat alert and level-up ding when crossing the threshold |

## License

[MIT](LICENSE) © 2026 Traydenlock
