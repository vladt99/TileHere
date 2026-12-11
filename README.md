# TileHere

A tiny macOS menu bar app that tiles all windows on **the screen whose menu bar you clicked**.

- 8 terminals on screen 2 → click the icon on screen 2 → **Auto Layout** → a 4×2 grid.
- 2 terminals on screen 1 → click the icon on screen 1 → **Auto Layout** → left/right halves.

Layout: 1 window = full screen, 2 = halves, 3 = thirds, 4 = 2×2, 5 = 3+2, 8 = 4+4, … (rotated on portrait screens). Minimized, hidden and full-screen windows are left alone.

## Install

Requires macOS 13+ and the Xcode command line tools.

```bash
git clone https://github.com/vladt99/TileHere.git
cd TileHere
./build.sh install   # builds, copies to /Applications and launches
```

On first run, allow TileHere in **System Settings → Privacy & Security → Accessibility** (it needs this to move other apps' windows). Turn on **Launch at Login** from the menu.

> The app is ad-hoc signed, so after rebuilding you may need to remove and re-add it in the Accessibility list.

## License

MIT
