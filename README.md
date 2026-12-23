# Room Scanner

Personal iPhone app. It scans a room with LiDAR (Apple RoomPlan). It gives a 3D model, a floor plan with wall lengths, areas, and a list of doors, windows, and furniture.

Needs a LiDAR iPhone (12 Pro or later Pro model) and iOS 17 or later.

## Build without a Mac

1. Every push starts the "Build iPhone app" workflow in the Actions tab.
2. Open the finished run. Download `RoomScanner-ipa` under Artifacts and unzip it.
3. If the run fails, the compile errors are listed on the run's summary page.

## Install from Windows

1. Install iTunes and iCloud from apple.com, not from the Microsoft Store.
2. Install Sideloadly from sideloadly.io.
3. Connect the iPhone by cable and tap Trust.
4. Drag `RoomScanner.ipa` into Sideloadly, enter your Apple ID, and press Start.
5. On the iPhone: Settings > General > VPN & Device Management > your Apple ID > Trust.
6. On the iPhone: Settings > Privacy & Security > Developer Mode > On. The phone restarts.

With a free Apple ID, install again every 7 days. Install over the old app to keep saved rooms.

## Build with a Mac

```
brew install xcodegen
xcodegen generate
open RoomScanner.xcodeproj
```

Choose your team under Signing & Capabilities, then press Run.
