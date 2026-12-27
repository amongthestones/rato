# Next steps

**Finished for its purpose, 2026-12-27.** Rato is for Jorge, through TestFlight. It is not going on the App Store. The notes on submitting it stay below in case that ever changes.

## Where things stand

| Thing | State |
|---|---|
| App | 1.0 (4), the mouse redesign. 28 tests pass |
| TestFlight | Builds 1 to 4, internal group "Beta". Build 4 (uploaded 2026-12-27) stops opening about 2027-03-27 (90 days) |
| App Store page | Texts and images in English and Spanish, 4+, free in 175 countries, build 3 attached |
| App Review | Never submitted. Approval would release it right away |
| Help and privacy page | Removed 2026-12-22. amongthestones.com/rato/ and /es/rato/ redirect to the GitHub repo. An App Store release would need a new one |

## Mouse redesign (2026-12-27)

The icon in TestFlight looked like a trackpad, so the app and icon are now a computer mouse. Still serious and minimal. The Bluetooth side didn't change, so an iPad that is already paired should stay paired. Portrait only, and the "Click buttons" switch is gone. Jimmy tried build 4 on real devices on 2026-12-27 and it works.

Not planned:

- App Store texts and images still show and describe the trackpad
- Middle click by pressing the wheel: needs a third button in `HIDDescriptor.swift`, then pairing again. Untested whether iPadOS accepts it

## Not checked on real devices

Jimmy confirmed pointer, scrolling and clicks with a "Swap up and down" switch on. That swap is now built in and the switch is gone.

- Build 3: up is up, clicks work, it reconnects after closing and opening
- The light and dark look, and the dark icon on the Home Screen

## To submit it one day

1. Try build 3 with the list above. If it has expired, raise the build number and upload again (README, TestFlight).
2. Set App Privacy on the [App Store Connect website](https://appstoreconnect.apple.com/apps/6849890843/distribution/privacy): "No, we do not collect data", then Publish. The API can't do this.
3. Run `python3 tools/appstore.py build <number>` if the build changed.
4. Consider a 30-second video for the reviewer, who needs two devices to see it work.
5. Submit on the website, only with Jimmy's go-ahead.

## Risks

- **Review:** Rato uses Bluetooth behavior Apple doesn't document. Apple could reject it, or an iOS update could stop it working.
- **Maker ID:** it is the placeholder 0xFFFF, which isn't meant for public products. Only companies in the Bluetooth SIG get a real one. Jimmy was fine with trying it as it is.

## What we learned

- **Upside-down pointer:** iPadOS counts trackpad Y from the bottom edge. The flip is in `ContactTracker.contact`.
- **Shaky pointer:** two report clocks and no smoothing. Now one 60 Hz clock and a One Euro filter.
- **Clicks:** guessing presses from the touch froze the pointer. Rato now makes clicks itself from taps and the two buttons.
- **Keyboard:** iPadOS ignores a trackpad that comes without a keyboard, so Rato can't drop it.
- **Pairing:** publishing the services again during the pairing alert breaks pairing. Rato only does it after a real trip to the background.
- **Look:** the playful ideas (cheese, aluminum, old mouse) were rejected. The plain modern mouse came later, on 2026-12-27. It stays serious and minimal.
- **App Store images:** the full Chrome for Testing hung on every page, so `render.py` uses the headless shell.
- **Screenshots:** debug builds accept `-demoConnected`, `-demoSettings`, `-demoGestures`, `-demoMedia`, `-demoPress` and `-demoFingers`. Release builds leave them out.
