<div align="center">

<h1>🏘️ Tucktown</h1>

<p><strong>Take out the trash. A tiny town grows.</strong></p>

[![Latest release](https://img.shields.io/github/v/release/anderpudding/desktop-village?label=Version&style=for-the-badge&logo=github&logoColor=white)](https://github.com/anderpudding/desktop-village/releases/latest)
[![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-263238?style=for-the-badge&logo=apple&logoColor=white)](#quick-start)
[![Made with Swift](https://img.shields.io/badge/Swift-F05138?style=for-the-badge&logo=swift&logoColor=white)](Package.swift)
[![Code license: MIT](https://img.shields.io/badge/code-MIT-green?style=for-the-badge)](LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen?style=for-the-badge&logo=github&logoColor=white)](#contributing)

A free idle pixel game that lives in your Mac's desktop wallpaper.

[🌐 Website](https://tucktown.app/) · [⬇️ Download](https://github.com/anderpudding/desktop-village/releases/latest) · [✨ What's New](#whats-new) · [🔒 Privacy](#what-it-looks-at-and-what-it-never-does) · [💬 Report a problem](https://github.com/anderpudding/desktop-village/issues)

**English** · [한국어](docs/i18n/README.ko.md)

</div>

> [!NOTE]
> Tucktown was called **Desktop Village** in version 0.1.0. If you updated from it, the app's file may still be named **DesktopVillage**. That's fine: it's the same app, and your village is still there.

## Screenshots

<table>
<tr>
<td width="50%">
<p align="center"><strong>Sunset</strong></p>
<img src="docs/images/village.png" alt="The village at sunset, along the bottom of the desktop" />
</td>
<td width="50%">
<p align="center"><strong>Night</strong></p>
<img src="docs/images/night.png" alt="The village at night, with lit windows, stars and a moon" />
</td>
</tr>
</table>

<details>
<summary><strong>More screenshots</strong></summary>
<br>
<table>
<tr>
<td width="50%" valign="top">
<p align="center"><strong>Where it starts: level 1</strong></p>
<img src="docs/images/level-1.png" alt="A small village with a hall and a few houses" />
</td>
<td width="50%" valign="top">
<p align="center"><strong>Where it can go: level 8</strong></p>
<img src="docs/images/level-8.png" alt="A wide village with a tall hall in the middle" />
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><strong>Relic Book</strong></p>
<img src="docs/images/relic-book-en.png" alt="The Relic Book, with found relics and question marks for the rest" />
</td>
<td width="50%" valign="top">
<p align="center"><strong>Progress in the menu bar</strong></p>
<img src="docs/images/menu-en.png" alt="The village's level and the points of its six fields of research" />
</td>
</tr>
</table>
</details>

## What's New

- **[v0.1.5: villagers show off their relics](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.5)**
- **[v0.1.4: safer updates](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.4)**
- **[v0.1.3: a real Relic Book, with a story for every relic](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.3)**
- **[v0.1.2: research takes time](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.2)**
- **[v0.1.1: a new name, Tucktown](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.1)**
- **[v0.1.0: the first release](https://github.com/anderpudding/desktop-village/releases/tag/v0.1.0)**

[All releases →](https://github.com/anderpudding/desktop-village/releases)

## Why Tucktown?

Tidying up your files is a chore, and nothing happens when you do it. Here, something does: throw a file in the Trash and the villagers come out, carry it off and study it. Little by little, the village at the bottom of your desktop grows.

There's nothing to manage and nothing to miss. Just use your Mac as usual.

- **🌱 Grows while you tidy up**: the village and its research buildings each grow through 8 levels, over months rather than minutes.
- **🏛️ Becomes your own**: what you throw away decides which buildings rise and how the hall in the middle changes.
- **🏺 Hides 30 relics**: unusual files sometimes turn out to be treasure. How to find them is up to you.
- **🌅 Follows your day**: dawn, day, sunset and night, by the clock on your Mac.
- **🖥️ Works with several displays**: choose the village, only the sky, or nothing for each one.
- **🍃 Stays out of the way**: clicks go straight through to your desktop, there are no notifications, and drawing stops while your windows cover the whole screen.

### Every kind of file has its place

| What you throw away | What it helps | For example |
|---|---|---|
| Images | 🎨 Art Research | `png` `jpg` `heic` `psd` |
| Documents | 📜 History Research | `pdf` `docx` `pages` `txt` |
| Music and video | 🎵 Music Research | `mp3` `wav` `mp4` `mov` |
| Code and data | ⚙️ Tech Research | `swift` `py` `js` `json` |
| Archives and installers | 📦 Trade Research | `zip` `dmg` `pkg` `iso` |
| Everything else | 🔮 Mystic Research | anything without a place above |

The first 30 files of a day count the most, so there's no need to throw away more than you would anyway.

## How It Works

<p align="center">
🗑️ You throw a file away &nbsp;→&nbsp; 🚶 A villager picks it up &nbsp;→&nbsp; 🔎 A research building studies it &nbsp;→&nbsp; 🏘️ The village grows
</p>

A study takes from 10 minutes to 2 hours, depending on how many files there are. It carries on while your Mac sleeps or the app is closed, and there's nothing to collect.

Now and then, a relic turns up among the files. Every so often a villager brings one out to show around, and each gets a page in your Relic Book.

### What it looks at, and what it never does

| It looks at | It never |
|---|---|
| the kind, size and dates of files newly put in the Trash | opens your files to look inside |
| their names, for a moment (some relics depend on them) | saves or shows the names of files you throw away |
| | uses the internet, except to check for updates and get them |

**Why does it need Full Disk Access?** macOS has no way to allow only the Trash, and the village has to know what lands in there. It still looks only at the Trash. Without access you can watch the village, but it won't grow.

### What you can change

Click the house in the menu bar and open **Settings**.

| Setting | What it does |
|---|---|
| **Village height** | Keeps the village above the Dock, or puts it at the very bottom of the screen |
| **Sky** | Follows the time of day, or stays at the one you like |
| **Screens** | The village, only the sky, or nothing, for each display |
| **Pause** | Files you throw away meanwhile don't count |
| **Start when I log in** | Opens the app by itself |
| **Match the Mac wallpaper to the village** | Shows the village in Mission Control and on the lock screen, too |

## Quick Start

### Option A: Download the app

1. Get the `.dmg` from the [latest release](https://github.com/anderpudding/desktop-village/releases/latest).
2. Open it and move the app to your **Applications** folder.
3. Open the app and follow the guide.

The app is notarized by Apple and tells you when there's a new version.

**Where has it been tested?** Only on an Apple silicon Mac with macOS 27. It's built to run on Intel Macs and on macOS 14 to 26 too, but that hasn't been tried yet. The same goes for a wallpaper kept on a network drive. If something goes wrong, please open an [issue](https://github.com/anderpudding/desktop-village/issues).

### Option B: Build it yourself

You need Xcode.

```bash
git clone https://github.com/anderpudding/desktop-village.git
cd desktop-village
swift test
DV_SIGN_IDENTITY="Apple Development" scripts/bundle.sh
open build/Tucktown.app
```

Without an Apple Development certificate, leave out `DV_SIGN_IDENTITY`. You'll then have to turn on Full Disk Access again after every build.

<details>
<summary><strong>Uninstalling</strong></summary>

1. Click the house in the menu bar and open **Settings**.
2. If the village is your wallpaper, click **Restore My Original Wallpaper** first.
3. Turn off **Start when I log in**.
4. Click the house, choose **Quit**, and move the app to the Trash.

Your village stays in `~/Library/Application Support/DesktopVillage`. It carries on if you install the app again; delete that folder and the village is gone.

</details>

## Documentation

These are in Korean.

| Guide | What's in it |
|---|---|
| [Art format](docs/art-format.md) | How the pixel art is laid out, and how the app reads it |
| [How to release](docs/release.md) | Signing, notarizing and publishing a new version |

## Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/anderpudding/desktop-village/issues), in English or Korean.

Pull requests for the code are welcome, too:

1. For anything bigger than a small fix, open an issue first so we can talk it over.
2. Run `swift test` before you send it.
3. Please keep the promises above: no reading what's inside files, no saving their names, no new use of the internet.

The art isn't open to pull requests, as it has [its own license](LICENSE-ART.md).

## Acknowledgements

- [Sparkle](https://sparkle-project.org) keeps the app up to date.

## License

The code is free to use under the [MIT License](LICENSE). The art and the app icon may not be used elsewhere without permission: see the [art license](LICENSE-ART.md).
