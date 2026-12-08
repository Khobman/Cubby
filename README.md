# Cubby

A desk organizer for your Mac: a see-through overlay on the edge of your screen that holds drawer tabs. Click a tab and a drawer slides out with your files, links and screenshots. A separate dashboard lets you create and style the drawers.

**Status:** v0.1, first working build. Every push builds on GitHub Actions. Real renders of the app are on the [`previews` branch](../../tree/previews), and the unsigned app is attached to each run as `Cubby-app`.

**Memory:** about 16 MB at idle with the overlay showing (measured in CI with `footprint`).

## Try it

1. Download `Cubby-app` from the latest [Actions run](../../actions) and unzip it.
2. Move `Cubby.app` to Applications, then right-click it and choose **Open** (it's unsigned).
3. Drawer tabs appear on the right edge. The dashboard opens on first launch, and later from the tray icon in the menu bar.

## Original mockups

| | |
|---|---|
| ![Overlay](docs/mockups/1-overlay-collapsed.png) | ![Drawer open](docs/mockups/2-drawer-open.png) |
| ![Drag in, list view](docs/mockups/3-drag-in-and-list.png) | ![Dashboard](docs/mockups/4-dashboard-overview.png) |
| ![Appearance](docs/mockups/5-dashboard-appearance.png) | |

## Planned architecture

- **Overlay:** borderless, non-activating `NSPanel`s along one screen edge (one per display). Above other apps, including fullscreen ones, and click-through outside the tabs.
- **Storage:** items are bookmarks to the original files, never copies. Missing originals get flagged with Locate and Remove options. Library is JSON in Application Support, written atomically.
- **Dashboard:** SwiftUI window, opened from the menu bar. It shares one store with the overlay, so applied changes show up instantly.
- **Stack:** Swift and SwiftUI, macOS 14+, XcodeGen, GitHub Actions compile checks.

Mockups are generated from HTML (`docs/mockups/source/gen.js`) and are not the app itself.
