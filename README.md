<p align="center"><img src="branding/icon.png" width="128" alt="TileHere icon"></p>

<h1 align="center">TileHere</h1>

<p align="center"><b>Click the menu bar. Tile that screen.</b></p>

A tiny macOS menu bar app that tiles all windows on **the screen whose menu bar you clicked**.

- 8 terminals on screen 2 → click the icon on screen 2 → **Auto Layout** → a 4×2 grid.
- 2 terminals on screen 1 → click the icon on screen 1 → **Auto Layout** → left/right halves.

Layout: 1 window = full screen, 2 = halves, 3 = thirds, 4 = 2×2, 5 = 3+2, 8 = 4+4, … (rotated on portrait screens). Minimized, hidden and full-screen windows are left alone.

## Shortcut

Turn on **Shortcut ⌘T** in the menu to tile the screen under the mouse with ⌘T, no clicking. It is off by default because, while on, ⌘T no longer opens new tabs in other apps.

## Install

Requires macOS 13+ and the Xcode command line tools.

```bash
git clone https://github.com/vladt99/TileHere.git
cd TileHere
./build.sh install   # builds, copies to /Applications and launches
```

On first run, allow TileHere in **System Settings → Privacy & Security → Accessibility** (it needs this to move other apps' windows). Turn on **Launch at Login** from the menu.

> By default the app is ad-hoc signed, so after rebuilding you may need to remove and re-add it in the Accessibility list. To avoid that, sign with a stable certificate: create `.signing.env` with `SIGN_IDENTITY="<your cert name>"` (see `build.sh`).

## Branding

The icon is drawn in code: edit `branding/make-icon.swift` and run `./branding/make-icons.sh` to regenerate `Resources/AppIcon.icns` and `branding/icon.png`. The menu bar glyph lives in `Sources/TileHere/MenuBarIcon.swift`.

## License

MIT
