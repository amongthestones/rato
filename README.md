# Rato

Turns an iPhone into a mouse for an iPad, over Bluetooth. "Rato" is Galician for mouse.

I made it for my friend Jorge. He had seen Sill and DuoTrackpad, which turn an iPhone into a trackpad for a Mac, and wanted the same for his iPad, since that's the computer he uses.

**Status: parked, open for contributions.** Pointer, scrolling and clicks work on a real iPhone and iPad, in English and Spanish. It isn't on the App Store: version 1.0 got as far as TestFlight and a filled-in App Store page, but was never submitted. [NEXT_STEPS.md](NEXT_STEPS.md) has what's left and what we learned.

## Helping out

Issues and pull requests are welcome. Things that would help most:

- **Testing on your own devices**, especially other iPhone and iPad models and iPadOS versions. The list under "First test on real devices" below is a good start.
- **Keeping it working** if an iOS update breaks it. Rato depends on Bluetooth behavior Apple doesn't document (see "Good to know").
- **Translations.** English and Spanish so far; see "Texts".

For anything bigger than a fix, open an issue first so we can talk it through. Rato looks and works like a computer mouse, and stays serious and minimal.

## How it works

The iPhone presents itself as a Bluetooth keyboard with a built-in trackpad and sends raw finger positions. iPadOS does the pointer, scrolling, pinch and three-finger gestures. On screen it is a mouse: two buttons, a wheel, and a palm that works as a trackpad. Rolling the wheel sends two fingers moving together, so the iPad scrolls and coasts by itself. Only the iPhone app is needed day to day. The same app on the iPad is a pairing helper and test page, mainly for when both devices share an Apple Account.

| File | Job |
|---|---|
| `HIDDescriptor.swift` | Describes the keyboard and trackpad to iPadOS |
| `TouchFrame.swift` | Turns touches into trackpad reports |
| `TrackpadLink.swift` | iPhone side of Bluetooth |
| `PairingHelper.swift` | iPad side of pairing |
| `MouseShape.swift` | The mouse outline, shared by the app and the icon |
| `MouseSurface.swift` | Draws the mouse and collects touches |
| `WheelView.swift` | The scroll wheel |
| `TouchEngine.swift` | Taps, clicks, dragging and the wheel |
| `Steadying.swift` | Smoothing |
| `Palette.swift` | Every color, light and dark |

## Run it

You need [XcodeGen](https://github.com/yonaskolb/XcodeGen), Xcode, and a real iPhone and iPad. The simulator has no Bluetooth.

1. In `project.yml`, set `DEVELOPMENT_TEAM` to your own team and change the bundle ID `com.amongthestones.rato` to one of yours.
2. `xcodegen generate && open Rato.xcodeproj`
3. Choose a real device and run.

Edit `project.yml`, not the Xcode project, which is generated.

## First test on real devices

1. Run Rato on the iPhone and allow Bluetooth.
2. Unlock the iPad, then choose it in Rato's settings. Tap Pair if asked.
3. If that fails, run Rato on the iPad too and tap Pair with iPhone.
4. Check that Settings > General > Trackpad appears on the iPad.
5. Try: pointer, tap, two-finger scroll, pinch, three fingers up, hold to drag, both mouse buttons, volume.
   Then the wheel: roll it, flick it, touch it to stop, and touch it without rolling (nothing should happen).
6. Close Rato on the iPhone and open it again. It should reconnect by itself.

## Texts

English is the key, Spanish lives in `tools/strings.py`. Add a line there for every new text and run `python3 tools/strings.py`. Don't edit the `.xcstrings` files.

## Releasing (maintainer only)

These steps use Jimmy's Apple account and an App Store Connect helper that lives outside this repo.

### TestFlight

App Store Connect name: Rato Trackpad (app 6849890843). Raise `CURRENT_PROJECT_VERSION` in `project.yml` for every upload, then:

    xcodegen generate
    xcodebuild -scheme Rato -destination 'generic/platform=iOS' -archivePath build/Rato.xcarchive -allowProvisioningUpdates archive

Upload with Xcode's Organizer, or with `xcodebuild -exportArchive` and `tools/export.plist`. That file signs with the local Apple Distribution certificate and the "Rato App Store" profile, because the API key can't use Apple's cloud signing.

### App Store page

Texts live in `design/appstore/listing.md`, images in `design/appstore/out` (`shoot.sh` takes the app screens, `render.py` lays them out). Then:

    python3 tools/appstore.py info
    python3 tools/appstore.py images
    python3 tools/appstore.py build <number>

None of these submit for review. App Privacy can only be set on the App Store Connect website. The help and privacy page is gone, so its links in the App Store texts now lead to this repo.

## Good to know

- After any change to `HIDDescriptor.swift`, forget the device on both sides and pair again. iPadOS caches it.
- Publishing the keyboard service relies on iOS accepting its Bluetooth ID in long form. Apple doesn't document this, so an iOS update could end it. Other App Store apps use the same route.
- The vendor ID is the placeholder 0xFFFF. Only a Bluetooth SIG member company can get a real one. Removing it is untested and could break pairing.
- Rato has no typing, but it still has to announce a keyboard: iPadOS ignores a trackpad without one. So the iPad hides its on-screen keyboard while connected; the keyboard button brings it back.

## Sources

- [Apple Accessory Design Guidelines](https://developer.apple.com/accessories/Accessory-Design-Guidelines.pdf), section 14
- [Clak's notes on CoreBluetooth and HID](https://github.com/sryo/clak/blob/main/docs/corebluetooth-hid-notes.md)

Written from those documents. No code was copied; [darwin-bt-remote](https://github.com/jqssun/darwin-bt-remote) is AGPL, so don't paste from it.

## License

[MIT](LICENSE)
