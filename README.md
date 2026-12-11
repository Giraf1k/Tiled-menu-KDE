# KDE Plasma 6 Application Launcher (Folders)

> [Читати українською (README.uk.md)](README.uk.md)

A drop-in fork of the native **KDE Plasma 6 Application Launcher (Kickoff)** that adds **app folder tiles** inside the **Favorites** section — preserving 100% of KDE's native appearance, themes, search, categories, places, and power controls.

---

## Features

- **100% Native KDE Look & Feel:** Built directly on upstream Plasma 6 Kickoff — adapts automatically to your Plasma/Breeze light or dark theme, icon pack, and settings.
- **2×2 Folder Preview Tiles:** Folder tiles match the exact footprint of standard app icons (`48×48` in grid view, `32×32` / `22×22` in list view) with uniformly scaled mini-icons:
  - **1 app:** centered mini-icon
  - **2 apps:** two mini-icons in a centered horizontal row
  - **3 apps:** symmetrical `2 + 1` layout (two on top, one centered on bottom)
  - **4+ apps:** `2×2` grid of the first 4 apps (the folder itself can hold any number of apps with smooth scrolling)
- **Centered Folder Popup Card:** Clicking a folder opens a floating card centered strictly over the **Favorites** area with a gently dimmed backdrop — keeping the sidebar, search bar, and footer visible.
- **Effortless Drag & Drop:**
  - Drag an app onto the **center** of another app in Favorites to create a new folder.
  - Drag an app onto the **center** of a folder tile to move it inside (without leaving duplicates in the Favorites root).
  - Drag near the **edge** of a tile to reorder items (a crisp insertion bar shows the exact drop slot).
  - Drag apps inside an open folder to reorder them — the first 4 apps update the folder cover tile immediately.
  - Drag an app out of an open folder onto the dimmed backdrop to extract it back to Favorites root.
- **Full Context Menus & Inline Rename:**
  - Right-click any app **anywhere** (Favorites, Categories, All Applications, Search) → **Add to Folder / Move to Folder**.
  - Click a folder's title inside the popup card (or right-click → **Rename…**) to rename inline.
  - Right-click a folder tile to **Open**, **Rename**, **Ungroup** (returns all apps to Favorites), or **Delete**.
- **Works in Both Grid & List View:** Supports both Favorites layout modes in Kickoff settings.
- **Non-Destructive:** Installs as a separate widget (`com.local.kickoff.folders`). Your stock KDE Application Launcher remains untouched, and you can switch back anytime via **Show Alternatives…**.

---

## Requirements

- **KDE Plasma 6** (tested on Plasma 6.8.3 / Qt 6)
- `kpackagetool6` (included with KDE Plasma 6 on almost all distros)

If `kpackagetool6` is not installed:
- **Arch / EndeavourOS / CachyOS / Manjaro:** `sudo pacman -S kpackage`
- **Fedora:** `sudo dnf install kf6-kpackage`
- **Ubuntu / Kubuntu / Debian / KDE neon:** `sudo apt install kpackagetool6`
- **openSUSE:** `sudo zypper install kpackage6`

---

## Installation

### Option 1: Automatic Install (Recommended)

```bash
git clone https://github.com/Giraf1k/Tiled-menu.git
cd Tiled-menu
./install.sh
```

What `./install.sh` does:
1. Installs (or upgrades, if already installed) the plasmoid into `~/.local/share/plasma/plasmoids/com.local.kickoff.folders`.
2. Syncs your system's native KDE Kickoff translation files (`.mo`) so all standard KDE labels match your system language automatically.
3. Prompts to restart `plasma-plasmashell` so Plasma picks up the new widget immediately.

Non-interactive flags:
- `./install.sh --restart` — install/upgrade and restart Plasma Shell automatically.
- `./install.sh --no-restart` — install/upgrade without restarting Plasma Shell.

### Option 2: Manual Install via `kpackagetool6`

```bash
kpackagetool6 --type=Plasma/Applet --install package/
systemctl --user restart plasma-plasmashell
```

*(To upgrade an existing manual installation, replace `--install` with `--upgrade`.)*

---

## How to Enable

1. **Right-click** your current KDE Application Launcher icon on the panel.
2. Select **Show Alternatives…**.
3. Choose **Application Launcher (Folders)** and click **Switch**.

> **Tip:** Switching via **Show Alternatives…** keeps the same Plasma applet ID, so all your existing pinned Favorites are preserved automatically.

You can also add it from scratch via **Right-click Panel → Enter Edit Mode → Add Widgets → Application Launcher (Folders)**.

---

## Usage Guide

| Action | How to do it |
| --- | --- |
| **Create a folder from 2 apps** | Drag one app onto the **center** of another app in Favorites |
| **Create an empty folder** | Right-click empty space in Favorites → **Create Folder** |
| **Add an app to a folder** | Drag an app onto a folder tile, or right-click any app (even in All Applications / Search) → **Add to Folder** |
| **Reorder tiles or folders** | Drag to the left/right **edge** of a tile (wait for the vertical highlight bar), or press `Ctrl+Shift+Arrow` |
| **Change folder cover icons** | Open the folder and drag apps into the first 4 positions |
| **Rename a folder** | Open the folder and click its title, or right-click folder → **Rename…** |
| **Extract an app from a folder** | Drag the app onto the dimmed area outside the folder card, or right-click app → **Remove from Folder** |
| **Ungroup a folder** | Right-click folder (or `⋮` button inside the card) → **Ungroup Folder** (keeps all apps in Favorites) |
| **Delete a folder** | Right-click folder (or `⋮` button inside the card) → **Delete Folder & Remove Apps** |

---

## Updating

Pull the latest changes and re-run `./install.sh`:

```bash
git pull
./install.sh
```

Your saved folders and layout are stored in Plasma's applet configuration (`favoriteFolders`) and are preserved across updates.

---

## Uninstalling

1. Switch your panel button back to the standard **Application Launcher** via **Right-click → Show Alternatives…**.
2. Run:

```bash
./uninstall.sh
systemctl --user restart plasma-plasmashell
```

---

## Troubleshooting

- **Widget doesn't show up after installing:** Restart Plasma Shell with `systemctl --user restart plasma-plasmashell` (or log out and log back in).
- **Pinned favorites don't persist after a restart:** Restart KDE's Activity Manager daemon together with Plasma Shell:
  ```bash
  systemctl --user restart plasma-kactivitymanagerd plasma-plasmashell
  ```
- **Native KDE labels appear in English instead of your language:** Re-run `./install.sh` so it copies your system's `/usr/share/locale/*/LC_MESSAGES/plasma_applet_org.kde.plasma.kickoff.mo` catalogs into the local plasmoid directory.

---

## Credits & License

Based on the upstream KDE Plasma **Kickoff** Application Launcher (`plasma-desktop` v6.8.3) by the KDE Plasma Team.

Licensed under the **GNU General Public License v2.0 or later** — see [LICENSE](LICENSE) for details.
