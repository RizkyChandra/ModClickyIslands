# Clicky Islands Mod

An English-language mod for the native Linux version of **Clicky Islands** on Steam. Press **F1** to adjust production, automate harvesting, edit resources, change the camera, or restore a backup.

[Download v2.0.0 for Linux x86-64](https://github.com/RizkyChandra/ModClickyIstlands/releases/download/v2.0.0/Clicky-Islands-Mod-v2.0.0-linux-x86_64.zip) · [All releases](https://github.com/RizkyChandra/ModClickyIstlands/releases)

**The full mod uses a separate local profile.** Your Steam progress stays in the original profile. You can import a copy at any time. The full mod disables Steam leaderboard submissions and achievements.

![The F1 menu showing game speed, production multipliers, free building, and infinite resources](menu.png)

## Install

You need the Steam game, its native Linux x86-64 executable, and Bash. The mod was tested with Steam build `27547511` and Godot `4.5.2`. It uses the engine bundled with the game.

1. Close the game. Download the mod ZIP above and extract it to a permanent folder.
2. Open a terminal inside the extracted `Clicky-Islands-Mod` folder and run the following commands.

   ```bash
   chmod +x play.sh
   ./play.sh --enable-steam
   ```

3. Click **Play** in Steam. Leave **Launch Options** empty. Press **F1** to open the mod menu.

The launcher looks in `~/.local/share/Steam/steamapps/common/Clicky Islands`. For another Steam library, set `CLICKY_DIR` to the folder containing `Clicky Islands.x86_64` and `Clicky Islands.pck`. Replace the example path with your own and use the same setting when disabling the mod.

```bash
export CLICKY_DIR="/mnt/games/SteamLibrary/steamapps/common/Clicky Islands"
./play.sh --enable-steam
```

The launcher creates `override.cfg` beside the game executable. It leaves an existing, unrelated configuration untouched. Keep the extracted folder in place because the configuration points to its scripts.

## Start playing

The game pauses while the menu is open. Settings save automatically. **Reset settings** restores defaults and keeps your island progress, buildings, and resource edits.

| Tab | Controls |
| --- | --- |
| **Gameplay** | Set game speed from 0.5× to 10×, combine click and production multipliers, or enable free building and infinite resources. |
| [**Automation**](automation.png) | Auto-click under the cursor or harvest across the island at up to 20 actions per second for each mode. |
| [**Resources**](resources.png) | Search 50 resources, change a balance, or set a harvest target. |
| [**Visual**](visual.png) | Extend zoom to 1×–16×, turn off camera shake, or remove CRT scanlines. Middle-click to reset zoom to 4×. |
| [**Saves**](saves.png) | Import a local copy of a Steam save, restore a backup, or manage automatic backups. |

### Harvest a specific resource

Open an island and go to **F1 → Resources**. Search for a resource such as **Amber**, click **Set as harvest target**, then turn on **Auto-harvest** in **Automation**. Choose a rate and close the menu. Select **All** to cycle through every eligible resource.

Auto-harvest uses revealed tiles that support the game's auto-click action and require no materials. It stops while paused, building, dismantling, or viewing a modal dialog. The target carries over between islands. If it is unavailable, choose another resource or select **All**.

**Auto-click** works on the object under the cursor. Both modes can run together. Rates apply per real second, even when the simulation runs faster. Low frame rates can reduce the actual rate.

### Adjust production and inventory

- A **3× click multiplier** with a **2× production multiplier** turns a base yield of 1 into 6 for clicks and auto-harvest, or 2 for workers. The game's floating numbers still show the base yield. Multipliers leave costs, refunds, rewards, and attack damage unchanged.
- **Free building** removes material costs. Unlock and placement rules still apply.
- **Infinite resources** returns spent items to your inventory. You still need enough stock to begin a transaction.
- To change a balance, select an item in **Resources**. Enter an amount from `0` to `999999999` or use **+100** and **+1000**, then press **Apply** or **Enter**. Use a decimal point or comma and omit thousands separators.

## Import a Steam save or restore a backup

1. Open **F1 → Saves**. Select a **Steam** entry or a **Local backup** by date and time.
2. Choose **Import Steam save…** or **Restore backup…**. Review the selection. Press **Esc** or **Cancel** to go back.
3. Choose **Confirm and quit**. Click **Play** in Steam again. At startup, the mod backs up the current local save if one exists, then installs the selected copy. This safety backup runs even when automatic backups are off.

Imports are one-way. The mod reads locally available Linux Steam saves from `~/.local/share/Karrot Games/Clicky Islands/saves/`. Changes stay in the mod profile. If no Steam entry appears, check that the original game has a local save on this computer.

The mod profile lives in `~/.local/share/Karrot Games/Clicky Islands Mod/`. If set, `XDG_DATA_HOME` replaces `~/.local/share` for both profiles.

| File in the mod profile | Purpose |
| --- | --- |
| `saves/non_steam_full_save_game_1_0_0.bin` | Active local save |
| `mod_backups/island-*.bin` | Up to 10 recent local backups |
| `mod_pending.bin` | Copy awaiting the next launch |
| `islands_mod.cfg` | Mod preferences |
| `settings_demo_1_3_6.ini` | Game settings, including auto-click, camera shake, and CRT |

Automatic backups are on by default. The mod checks for changes at startup, when you enable backups, and after the game saves. It skips consecutive identical copies. Backups only include saved progress. Turning off automatic backups keeps existing copies.

## Shortcuts

| Key | Action |
| --- | --- |
| **F1** | Open or close the mod menu |
| **Esc** | Cancel a pending confirmation or close the menu |
| **C** | Toggle the game's auto-click feature |
| **F8** | Show or hide the stats panel |
| **Shift + F8** | Switch the panel between the left and right sides |
| **Ctrl + F8** | Reset clicks and session time |

The [stats panel](preview.png) counts physical left clicks outside the F1 menu. Holding the button counts once. **Auto** and **Harvest** show the [configured rates](hud.png). The timer continues while paused. The panel fades under the cursor and lets clicks pass through.

## Disable, update, or run once

Close the game and run the following command from the installed mod folder to return Steam **Play** to the original game and profile. This removes the matching configuration and keeps both profiles.

```bash
./play.sh --disable-steam
```

Disable the mod before moving, replacing, or deleting its folder. To update, extract the new version and run `./play.sh --enable-steam` from the new folder.

For a single session, use `./play.sh` to launch the full mod or `./play.sh --stats-only` for the click counter on the original profile. These commands use a temporary launcher configuration.

This is an unofficial mod. The game is sold separately.
