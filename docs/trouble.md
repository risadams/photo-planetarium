# When something's *wrong*

Find what you're seeing on the left. The first table is for when you're inside, and the second is for getting it onto a headset.

## In the app

| What you see | What to do |
| :--- | :--- |
| “It's dark in here” | Photo access is off. Press Open Settings, let Photo Planetarium see some or all of your photos, and come back. If the app closed in the meantime, open it again. |
| “Nothing here yet” | There are no photos in the library on this headset. Turn on iCloud Photos in Settings, give it a little while, then press Look again. The made-up photos are there while you wait. |
| Only some of your photos | You shared some, not all. Press Leave, then Choose different photos or Open Settings. |
| “The space didn't open” | Only one immersive app can be open at a time. Close the other one and try again. |
| A photo stays soft | The full copy is still coming from iCloud. Check your connection. Photo Planetarium keeps trying. |
| Blank gray prints | Their small copies are still on the way. Give it a few minutes. If some stay blank, check your connection, press Leave and go in again. |
| Places without names | Names come from Apple Maps, so they need a connection. If there isn't one, it waits, and fills them in later. |
| You keep moving photos by accident | Turn on Lock photos. Undo takes back the last one. |
| You can't move a photo | If Lock photos is on, turn it off. If a photo's open, close it. If it's too far off to light up, open it and press Hang closer. |
| The space won't turn, or the Look buttons are gray | A photo's open, and the space doesn't turn while one is. Close it first. |
| Everything's behind you, or too low | Face the way you want and hold the Digital Crown. |
| The controls have gone | Look down a little for Show controls. If you've turned round since, hold the Digital Crown and it comes to you. |
| Today's photos aren't there | Look for “Your library changed. Refresh” in the controls. |
| The same town has two islands | Apple Maps gave its name in two languages, like Lisbon and Lisboa. There's no fix yet. |

## Getting it onto a headset

| What you see | What to do |
| :--- | :--- |
| The headset isn't in Device Hub | Run `sudo xcodebuild -runFirstLaunch` on the Mac first. Then check that both are on the same Wi-Fi and that IPv6 is on in your router. The headset has to be on its Remote Devices page. Restart it if it still doesn't show. |
| There's no Developer Mode switch | Start pairing first, then look again. |
| “A build only device cannot be used to run this target” | Any visionOS Device is picked, and that can only build. Pick your headset by name. |
| Xcode says it's running, but there's nothing in the headset | On the first run, and again after each visionOS update, it's still copying system files. Look for a percentage at the top of the Xcode window, and wait. |
| Codesign wants to use a key in your keychain | Enter your Mac password and click Always Allow. If you click Deny, the build fails with `errSecInternalComponent`. |
| Signing says your team is missing | Pick one under Signing & Capabilities. The project ships without a team. |
| The headset doesn't trust the developer | On the headset, go to Settings > General > VPN & Device Management, find your account and trust it. |
| It worked last week, and now it won't open | Free accounts run out after 7 days. Press Run again. |
| The headset vanished from Xcode after an update | Pair it again. You may need a newer Xcode too. |

## Still stuck?

[Open an issue on GitHub](https://github.com/risadams/photo-planetarium/issues). Say what you did, what you saw and which visionOS you're on. If you add a screenshot, remember that anyone can see it there. To get the made-up photos back for one, turn photo access off in Settings, then open the app again.
