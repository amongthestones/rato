# Rato

Turns an iPhone into a trackpad for an iPad, over Bluetooth. Made for a friend, after sofapad.app. "Rato" is Galician for mouse.

**Status: parked 2026-12-20.** Pointer, scrolling and clicks work on a real iPhone and iPad. English and Spanish. 1.0 (3) is on TestFlight and the App Store page is filled in, but it was never submitted. See [NEXT_STEPS.md](NEXT_STEPS.md).

## How it works

The iPhone presents itself as a Bluetooth keyboard with a built-in trackpad and sends raw finger positions. iPadOS does the pointer, scrolling, pinch and three-finger gestures. Only the iPhone app is needed day to day. The same app on the iPad is a pairing helper and test page, mainly for when both devices share an Apple Account.

| File | Job |
|---|---|
| `HIDDescriptor.swift` | Describes the keyboard and trackpad to iPadOS |
| `TouchFrame.swift` | Turns touches into trackpad reports |
| `TrackpadLink.swift` | iPhone side of Bluetooth |
| `PairingHelper.swift` | iPad side of pairing |
| `TrackpadSurface.swift` | Touch area and what it looks like |
| `TouchEngine.swift` | Taps, clicks, dragging and direction |
| `Steadying.swift` | Smoothing |
| `Palette.swift` | Every color, light and dark |

## Run it

    xcodegen generate && open Rato.xcodeproj

Choose a real device and run. Edit `project.yml`, not the Xcode project, which is generated.

## First test on real devices

1. Run Rato on the iPhone and allow Bluetooth.
2. Unlock the iPad, then choose it in Rato's settings. Tap Pair if asked.
3. If that fails, run Rato on the iPad too and tap Pair with iPhone.
4. Check that Settings > General > Trackpad appears on the iPad.
5. Try: pointer, tap, two-finger scroll, pinch, three fingers up, hold to drag, both click buttons, volume.
6. Close Rato on the iPhone and open it again. It should reconnect by itself.

## Texts

English is the key, Spanish lives in `tools/strings.py`. Add a line there for every new text and run `python3 tools/strings.py`. Don't edit the `.xcstrings` files.

## TestFlight

App Store Connect name: Rato Trackpad (app 6849890843). Raise `CURRENT_PROJECT_VERSION` in `project.yml` for every upload, then:

    xcodegen generate
    xcodebuild -scheme Rato -destination 'generic/platform=iOS' -archivePath build/Rato.xcarchive -allowProvisioningUpdates archive

Upload with Xcode's Organizer, or with `xcodebuild -exportArchive` and `tools/export.plist`. That file signs with the local Apple Distribution certificate and the "Rato App Store" profile, because the API key can't use Apple's cloud signing.

## App Store page

Texts live in `design/appstore/listing.md`, images in `design/appstore/out` (`shoot.sh` takes the app screens, `render.py` lays them out). Then:

    python3 tools/appstore.py info
    python3 tools/appstore.py images
    python3 tools/appstore.py build <number>

None of these submit for review. App Privacy can only be set on the App Store Connect website. Help and privacy page: `rato.md` in among-the-stones, linked from its Workbench only.

## Good to know

- After any change to `HIDDescriptor.swift`, forget the device on both sides and pair again. iPadOS caches it.
- Publishing the keyboard service relies on iOS accepting its Bluetooth ID in long form. Apple doesn't document this, so an iOS update could end it. Other App Store apps use the same route.
- The vendor ID is the placeholder 0xFFFF. Only a Bluetooth SIG member company can get a real one. Removing it is untested and could break pairing.
- Rato has no typing, but it still has to announce a keyboard: iPadOS ignores a trackpad without one. So the iPad hides its on-screen keyboard while connected; the keyboard button brings it back.

## Sources

- [Apple Accessory Design Guidelines](https://developer.apple.com/accessories/Accessory-Design-Guidelines.pdf), section 14
- [Clak's notes on CoreBluetooth and HID](https://github.com/sryo/clak/blob/main/docs/corebluetooth-hid-notes.md)

Written from those documents. No code was copied; [darwin-bt-remote](https://github.com/jqssun/darwin-bt-remote) is AGPL, so don't paste from it.
