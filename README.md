<div align="center">

# Deskpond

**A little desktop fishing game for Mac and Windows.**

A ripple appears over your desktop. Click to fish, or let it drift away.

[**deskpond.app**](https://deskpond.app/) · [Watch gameplay](https://deskpond.app/media/Deskpond-preview.mp4) · [Installation help](https://deskpond.app/support) · [Privacy](https://deskpond.app/privacy)

<img src="Media/aquarium.gif" width="740" alt="A clownfish ducks behind a shipwreck and reappears while a turtle and a whale shark swim past.">

| Download | Requirements | Build |
| --- | --- | --- |
| [Mac · Universal](https://deskpond.app/download/mac) | Intel or Apple silicon, macOS 13+ | Signed and notarized |
| [Windows · x64 preview](https://deskpond.app/download/windows) | 64-bit Windows 10 or 11 with .NET Framework 4.8 or newer | Unsigned preview |

Free · Single player · [Release notes and checksums](https://github.com/sants2001/deskpond/releases) · [Build locally](#build-locally) · [Report a bug](https://github.com/sants2001/deskpond/issues)

</div>

**Mac** · The universal download is signed with Developer ID and notarized by Apple. Quit any older copy, unzip Deskpond, then drag it to Applications. Find the bobber in the menu bar.

**Windows** · The preview is unsigned and may trigger a SmartScreen warning. Keep your security settings enabled. Extract the whole ZIP and keep the Assets folder beside `Deskpond.exe`. Left-click the tray icon to reopen the game. Right-click for practice, aquarium controls or Quit.

Both versions share 105 creatures, four games, five rarity tiers and the same animation cycles. Windows has its own interface. [Windows test results](https://github.com/sants2001/deskpond/actions/runs/52009189730) cover the packaged app on Windows Server 2025. Intel game checks ran under Rosetta.

<details>
<summary><strong>See the Windows preview</strong></summary>

<p align="center">
  <img src="Media/windows-lake.png" width="45%" alt="Deskpond home on Windows with the afternoon pool, practice buttons and journal.">
  <img src="Media/windows-reel.png" width="48%" alt="Gold Dial running on Windows.">
</p>

</details>

## Deskpond while you work

<a href="Media/deskpond-aquarium.jpg"><img src="Media/deskpond-aquarium.jpg" width="32%" alt="A translucent Deskpond aquarium with a clownfish, a turtle and a shipwreck sits over the corner of a weekly checklist."></a>
<a href="Media/deskpond-ripple.jpg"><img src="Media/deskpond-ripple.jpg" width="32%" alt="A small fishing ripple appears beside the code in a dark editor."></a>
<a href="Media/deskpond-reel.jpg"><img src="Media/deskpond-reel.jpg" width="32%" alt="The Gold Dial fishing reel floats above a sample inventory spreadsheet."></a>

[View the gallery](https://deskpond.app/#screenshots) · Mac gameplay over sample workspaces.

## Updating Deskpond

**On 1.13.1 or earlier?** [Download 1.13.2 or later](https://deskpond.app/#download) once. Quit Deskpond, then replace the Mac app in a writable Applications folder or extract the full Windows ZIP into a new folder you own. Your catches, gear and aquarium stay with the same computer and user account.

After that, direct downloads check about once a day. Choose **Update & Restart** in the Lake panel to install the next release. Deskpond checks the signed release details and downloaded file before replacing the app. Finish any active cast first. **Remind me later** waits a day. The menu bar or tray has **Check for Updates** and **Check Automatically**. Microsoft Store packages leave updates to Microsoft.

[Update and recovery help](https://deskpond.app/support#updates)

## Your first catch

1. On the first launch, a ripple appears beside the Lake panel after about 8 seconds. Choose **Show ripple now** to skip the wait. Reopen Deskpond from the bobber in the Mac menu bar or Windows system tray.
2. Click a ripple and follow the prompt. Track the fish, match the rings, pop bubbles, or stop the reel’s arrow on gold. Each round is worth up to 500 points.
3. Check **Journal** for your catch history, record lengths and creature facts. Spend coins in **Tackle** on rods, floats and aquarium scenery. A perfect round doubles the fish payout before rank rewards.

<p align="center">
  <img src="Media/chase.png" width="49%" alt="Fish Chase. Keep the moving fish inside the green ring.">
  <img src="Media/catch.png" width="43%" alt="A Blue Tang catch worth 72 coins after a perfect 500.">
</p>

**Want a quick round?** Choose **Practice** from the menu bar or tray to try any game without changing your collection. In **Settings → Frequency**, choose a random wait of 5 to 15 minutes, 15 to 30 minutes (default), or 30 to 60 minutes.

**Try the new reel** in **Practice → Gold Dial**. Tap when the arrow crosses the white center line for a Perfect (100). Light gold earns Great (85), outer gold earns Okay (55), and a tap outside scores zero. Each hit tightens the target and speeds up the next spin.

<p align="center">
  <img src="Media/reel.png" width="540" alt="Gold Dial with a cork rod, a turning crank and a red bobber.">
</p>

## Move the aquarium anywhere on your screen

Use **Choose Fish** on Mac or open a catch in **Journal** on Windows to pick your swimmers. Select **Show Aquarium**. The tank starts in the bottom right and lets clicks pass through to the apps behind it.

1. Click the Mac menu bar bobber or right-click the Windows tray icon. Choose **Interact with Aquarium**.
2. Drag **empty water** to move the whole tank. Clicking a fish opens its details. Resize with the top-left arrow on Mac or the plus and minus buttons on Windows.
3. Click the checkmark on Mac or **Done** on Windows to let clicks pass through to your work again. Deskpond remembers the tank’s position and size.

Choose **Aquarium Music** from the menu bar or tray to keep the lake theme playing while the tank is visible. It starts off and remembers your choice. The Music slider and mute button in Settings apply to the tank too.

Both platforms offer **Aquarium Size** presets. Mac also has **Move to Corner**. To feed your fish, click empty water in interaction mode.

Buy a decoration in **Tackle → Decor** and select **Arrange**. Drag it into place, pull the corner to resize, then click **Done**. Each background remembers its own layout.

Watch what happens around the wreck. Small fish can slip under the hull for a few seconds. Larger animals cruise past, bottom dwellers stay low, and a bit of food can bring a shy swimmer out again.

<details>
<summary><strong>Collection, scores and privacy</strong></summary>

- Discover 105 fish and aquatic creatures in morning, afternoon and night pools. The pools change at 5 AM, noon and 6 PM local time. Sizes, rarity and behavior are stylized for play.
- Five rarity tiers change the difficulty. Best scores are separate for each game, rarity and practice mode.
- Your collection, scores, settings and tank layouts stay on your computer. There is no account, telemetry or online leaderboard. The app uses pointer position and display bounds to place ripples and fade the glass. It does not capture the screen.

</details>

## Windows privacy

Deskpond for Windows works offline without a player account. It has no ads, analytics or telemetry. Version checks in direct-download builds request the same public release list at deskpond.app for everyone. Earlier versions use deskpond.vercel.app. Approving an update downloads the Windows ZIP from GitHub. The host receives standard connection information, including your IP address. No save data, player ID or gameplay is sent. You can turn off **Check Automatically** in the tray menu. Microsoft Store packages do not make this request.

Deskpond checks the pointer position and available desktop space to place ripples. It uses the local clock for fishing pools, quiet hours and catch times. It does not record your screen or track what you do in other apps.

Your catch history, scores, coins, gear, settings and aquarium layout stay on your PC in `%LOCALAPPDATA%\Deskpond`. To erase your progress, quit Deskpond from the system tray and delete `save.xml`, `save.xml.bak`, `save.xml.upgrade` and `save.xml.new` if present in that folder. This also removes both backups. Direct-download builds keep version-check preferences in `updates.json`. Starting the game again creates a fresh save.

For support or privacy questions, [open a GitHub issue](https://github.com/sants2001/deskpond/issues). Issues are public. Leave out personal details, private screenshots and save files. Microsoft Store downloads and GitHub support are separate from gameplay and subject to those services’ own privacy policies.

## Build locally

**Mac** · With Xcode and the macOS SDK installed, run these commands from the repository root.

```sh
bash build.sh
open Deskpond.app
```

The Mac and Windows apps share `Assets/Swim.bin`. If you change the animation meshes, regenerate them with `node Tools/swim.mjs` before building.

The script runs gameplay and aquarium checks, renders previews in `build/`, then packages an ad hoc signed app and ZIP. It does not submit anything to Apple. The output contains arm64 and x86_64 code.

**Windows** · Use Windows x64 with a recent .NET SDK, .NET Framework 4.8 developer pack, Node.js, and PowerShell 7. From the repository root, run the same script as the manual GitHub Actions workflow.

```powershell
pwsh -File Windows/build.ps1
```

The build reads the catalog from `Sources/Game.swift`, packages the WPF app, then runs tests against the extracted ZIP. The ZIP and test screenshots are in `build/`. The test uses a separate save.

For bug reports, include your OS version, chip, display scaling and the steps to reproduce the issue. Crop out private desktop content from screenshots.

## License and brand

The [MIT License](LICENSE) covers the code and bundled assets, including artwork, music and sound effects. The Deskpond brand is reserved. See the [brand notice](NOTICE) for details.

Deskpond was made with AI assistance, including code and generated artwork.
