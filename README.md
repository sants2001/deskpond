<div align="center">

# Deskpond

**A little fishing game that lives in your Mac menu bar.**

A ripple appears over your desktop. Click to fish, or let it drift away.

<img src="Media/aquarium.gif" width="740" alt="A clownfish ducks behind a shipwreck and reappears while a turtle and a whale shark swim past.">

[**Download Deskpond 1.11 for Mac**](https://github.com/sants2001/deskpond/releases/download/v1.11.0/Deskpond-1.11.0-macOS-arm64.zip) · [Release notes](https://github.com/sants2001/deskpond/releases/tag/v1.11.0) · [Build locally](#build-locally) · [Report a bug](https://github.com/sants2001/deskpond/issues)

Free · Single player · **12.35 MB download · 13.24 MB unzipped**

</div>

Requires a Mac with Apple silicon (M1 or later) running macOS 13 Ventura or later. This build doesn’t run on Intel Macs, Windows, Linux, iPhone, iPad or Android.

> The Mac download is signed with Developer ID and notarized by Apple. Unzip it, drag **Deskpond** to **Applications**, then open it. macOS may ask you to confirm the first launch. If you’re updating, quit Deskpond before replacing the app. Your collection stays on this Mac.

## Your first catch

1. Open Deskpond and select **Show my first ripple**. After that, look for the little bobber in your menu bar.
2. Click a ripple and follow the prompt. Track the fish, match the rings, pop bubbles, or stop the reel’s arrow on gold. Each round is worth up to 500 points.
3. Check **Journal** for your catch history, record lengths and creature facts. Spend coins in **Tackle** on rods, floats and aquarium scenery. A perfect round doubles the fish payout before rank rewards.

<p align="center">
  <img src="Media/chase.png" width="49%" alt="Fish Chase. Keep the moving fish inside the green ring.">
  <img src="Media/catch.png" width="43%" alt="A Blue Tang catch worth 72 coins after a perfect 500.">
</p>

**Want a quick round?** Choose **Practice** in the menu bar to try any game without changing your collection. For frequent real encounters, click **Settings → Frequency** until it reads **Test**. Ripples then appear at random intervals of 10 to 30 seconds. The default averages 16 minutes.

**Try the new reel** in **Practice → Gold Dial**. Watch the arrow on the crank and tap as it crosses the gold section.

<p align="center">
  <img src="Media/reel.png" width="540" alt="Gold Dial with a cork rod, a turning crank and a red bobber.">
</p>

## Move the aquarium anywhere on your screen

Pick your catches in **Choose Fish**, then select **Show Aquarium**. The tank starts in the bottom right and lets clicks pass through to the apps behind it.

1. Click the bobber in the Mac menu bar and choose **Interact with Aquarium**.
2. Drag **empty water** to move the whole tank. Clicking a fish opens its details. Drag the top-left arrow to resize the tank.
3. Click the checkmark at the top right to let clicks pass through to your work again. Deskpond remembers the tank’s position and size.

For a quick preset, open **Move to Corner** or **Aquarium Size** from the bobber menu. To feed your fish, click empty water in interaction mode.

Buy a decoration in **Tackle → Decor** and select **Arrange**. Drag it into place, pull the corner to resize, then click **Done**. Each background remembers its own layout.

Watch what happens around the wreck. Small fish can slip under the hull for a few seconds. Larger animals cruise past, bottom dwellers stay low, and a bit of food can bring a shy swimmer out again.

<details>
<summary><strong>Collection, scores and privacy</strong></summary>

- Discover 105 fish and aquatic creatures in morning, afternoon and night pools. The pools change at 5 AM, noon and 6 PM local time. Sizes, rarity and behavior are stylized for play.
- Five rarity tiers change the difficulty. Best scores are separate for each game, rarity and practice mode.
- Your collection, scores, settings and tank layouts stay on this Mac. There is no account, telemetry or online leaderboard. The app uses pointer position and display bounds to place ripples and fade the glass. It does not capture the screen.

</details>

## Build locally

On an Apple silicon Mac with the Swift compiler, macOS SDK and Apple command line tools installed, run these commands from the repository root.

```sh
bash build.sh
open Deskpond.app
```

The script runs gameplay and aquarium checks, renders previews in `build/`, then packages an ad hoc signed app and ZIP. It does not submit anything to Apple. To report an issue, include your macOS version, Mac chip, Deskpond version and the steps that triggered it. Crop out private desktop content from screenshots.

## License and brand

The [MIT License](LICENSE) covers the code and bundled assets, including artwork, music and sound effects. The Deskpond brand is reserved. See the [brand notice](NOTICE) for details.

Deskpond was made with AI assistance, including code and generated artwork.
