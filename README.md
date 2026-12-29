<p align="center">
  <img src="assets/banner.png" alt="Lyra Banner" width="720" />
</p>

<h1 align="center">Lyra</h1>

<p align="center">
  A lightweight, live Home Screen layout editor for iOS 12+.<br/>
  Built with Theos &amp; Logos — zero blur, smooth 60fps even on iPhone 5s.
</p>

---

## Features

- **Draggable Live Editor Popup**
  - Triple-tap empty Home Screen wallpaper to toggle the floating editor.
  - Drag anywhere on the screen using the header or top grabber pill — remembers its last position.
  - Target switcher cycles through **Global → Page N → Dock → Folder**.
  - Crisp CoreGraphics vector icons (no external icon assets).
  - Live sliders for `Rows`, `Columns`, `Icon Scale`, `Icon Alpha`, `Top/Bottom/Side Insets`, `Spacing X/Y`, `Offset X/Y`, `Label Size`, `Card Alpha`, and `Card Radius`.
  - Built-in **Reset** (per item), **Reset All** (with confirmation), and **Respring** button when grid size changes.
- **Sticky Welcome Text**
  - Default text: `WhatsUp ?` — anchored cleanly above the icon grid.
  - Stays fixed while swiping pages (no jitter even with Cylinder).
  - Tap the text directly on the Home Screen to edit it inline.
  - Automatically fades out during Spotlight pull-down search and Today View, then restores seamlessly.
- **Lightweight Grid Card (No Blur)**
  - Solid translucent dark/light card with subtle border and rounded corners — zero `UIVisualEffectView` blur cost.
- **Clean Settings Pane**
  - Minimal iOS Settings entry with `Enabled`, `Layout Modifications`, `Show Welcome Text`, `Disable Triple-Tap Editor`, `Reset All to Default`, and `Respring`.

## Compatibility

- Tested on **iPhone 5s — iOS 12.5.8** (`arm64`, rootful `iphoneos-arm`).
- Uses `rootless.h` (`ROOT_PATH`) so rootless (`iphoneos-arm64`) builds are ready for iOS 15–16 expansion.
- Conflicts with `me.lau.atria`, `com.irepo.boxy4`, and `me.kritanta.homepluspro`.

## Build

```bash
make THEOS=~/theos clean package FINALPACKAGE=1
```

## License

Personal project by `tenchii`.
