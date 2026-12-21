# IslandPet

A tiny pixel cat that lives in your iPhone's Dynamic Island, as a Live Activity.

![sprites](docs/sprites.png)

- **Moods:** idle, sleepy, hungry, happy. Hunger rises over time on its own.
- **Dynamic Island:** compact view shows the cat (and a live hunger ring);
  long-press for the expanded view with **Feed** and **Play** buttons
  (interactive Live Activity via App Intents).
- **App:** name the pet, see its stats, and one tap **Summon** to put it in the island.
- **Lock Screen:** the same Live Activity, with buttons.

Built for iPhone 17 Pro, works on any Dynamic Island iPhone on iOS 17.2+.

## How it works without a paid developer account

- No push notifications, no App Groups, no server.
- Hunger is stored as a snapshot plus a rate, and the bar is a
  `ProgressView(timerInterval:)`, so it fills up live with zero updates.
- The Live Activity's *stale date* is set to the next moment the mood should
  change, so iOS re-renders it then (e.g. the cat turns hungry by itself).
- The Feed/Play buttons are `LiveActivityIntent`s, which run in the app's own
  process and update the activity directly.
- A best-effort background refresh nudges the mood every so often.

### The 8-hour limit

iOS ends Live Activities after 8 hours (they stay on the Lock Screen a bit longer). To bring the cat back:

- Open the app: with **Auto-summon** on (default) it reappears immediately, or tap **Summon**.
- Siri / Shortcuts: "Summon IslandPet". You can add a Shortcuts **automation**
  (e.g. every day at 8:00 → *Summon Pet*) or map it to the Action button.

## Getting the .ipa (no Mac needed)

Every push to `main` runs [`.github/workflows/build.yml`](.github/workflows/build.yml)
on a macOS runner: it installs XcodeGen, generates the Xcode project from
[`project.yml`](project.yml), builds unsigned for device, and uploads
**IslandPet-ipa** as an artifact.

1. Open the repo's **Actions** tab, pick the latest green run.
2. Download the **IslandPet-ipa** artifact and unzip it to get `IslandPet.ipa`.

You can also start a build by hand with **Run workflow** in the Actions tab.

## Sideloading with Sideloadly (free Apple ID)

1. Plug the iPhone in, open Sideloadly, drag in `IslandPet.ipa`, enter your Apple ID.
2. On the iPhone: Settings › General › VPN & Device Management → trust your Apple ID.
3. iOS 16+: turn on Settings › Privacy & Security › **Developer Mode** (needs a restart).
4. Open IslandPet and tap **Summon**. If asked, allow Live Activities
   (Settings › IslandPet › Live Activities).

Free Apple ID limits: the app expires after **7 days** (re-sideload to refresh,
your pet's state is kept), and the widget extension uses a second App ID out of
the 10-per-week allowance.

## Project layout

| Path | What |
| --- | --- |
| `project.yml` | XcodeGen spec (no `.xcodeproj` is committed) |
| `App/` | SwiftUI app: pet screen, Summon, background refresh, Siri shortcuts |
| `Widget/` | Widget extension: the Live Activity / Dynamic Island UI |
| `Shared/` | Pet model, sprites + pixel renderer, App Intents, Live Activity engine (compiled into both targets) |
| `tools/render-sprites.ps1` | Renders the sprites to `docs/sprites.png` and regenerates the app icon, on Windows |

### Editing the sprites

Sprites are plain text grids in `Shared/PetSprites.swift` (one character per
pixel, `.` = transparent). After editing, run:

```powershell
powershell -ExecutionPolicy Bypass -File tools/render-sprites.ps1
```

and check `docs/sprites.png`.
