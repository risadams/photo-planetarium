# App Store listing

What to paste into App Store Connect, field by field. Limits are Apple's. Apple's rules for writing about the device apply here: always “Apple Vision Pro”, never “headset”, AR, VR, XR or MR.

## Name (30 characters)

```text
Photo Planetarium
```

## Subtitle (30)

```text
Stand inside your photos
```

## Promotional text (170)

You can change this at any time without a new review.

```text
Every photo you've ever taken, hung in the air around you. The latest hang right in front of you. Pull the years closer, and your oldest ones come to meet you.
```

## Description (4,000)

```text
Stand in the middle of your photos.

Photo Planetarium hangs your whole photo library in the air around you. What you took lately is right in front of you. The oldest ones are out at the edge. Look at a photo, pinch, and it comes to you, big and sharp.

THREE WAYS TO HANG THEM
• Sphere: all around you, with the latest nearest.
• Time spiral: one loop for every year, climbing.
• Islands: a pile for each of your biggest places, albums or kinds of photo.

ONCE YOU'RE INSIDE
• Open a photo and gather others from that week underneath, up to 16.
• Say a place, a month or an album, and the matches gather in front of you.
• Pull older years closer with both hands.
• Carry a photo somewhere better. It's still there when you come back.
• Turn on Lock photos, and dragging only ever turns the space.
• Fade your room in or out behind it all.
• Rather press a button? There's one for most gestures.

YOUR LIBRARY STAYS YOURS
Photo Planetarium reads your library. It never edits, moves or deletes anything in it, so photos you carry around only move here. There's no account, no ads and no tracking. Two things go to Apple and nowhere else: a rough location, so Apple Maps can turn it into “Kyoto”, and your voice if you dictate a search. The code is open source, so you can check.

LOOK AROUND FIRST
Not ready to share your photos? Go in with 1,200 made-up ones. They need no permission, and everything works.

GOOD TO KNOW
• Videos are skipped for now. Spatial photos and panoramas open flat, and Live Photos hang as stills.
• Photos that are only in iCloud need a connection to come down, first small and then in full when you open one.
• Albums only show if you share your whole library.
```

## Keywords (100 bytes, commas and no spaces)

```text
gallery,album,library,memories,timeline,spatial,browse,travel,years,places,sphere,spiral,viewer
```

## Addresses

| Field | Value |
| :--- | :--- |
| Support URL | `https://risadams.github.io/photo-planetarium/trouble` |
| Marketing URL (optional) | `https://risadams.github.io/photo-planetarium/` |
| Privacy policy URL | `https://risadams.github.io/photo-planetarium/privacy` |

## Screenshots (3840 × 2160, 1 to 10)

In [`screenshots`](screenshots), in this order. They're the real app in the simulator, with real photos that are free for anyone to use. [`docs/thanks.md`](../docs/thanks.md) says who took them. The made-up ones in the app are drawings, so the notes for App Review below say the two are different.

1. `1-sphere.jpg`: the sphere
2. `2-open-photo.jpg`: an open photo, with its week underneath
3. `3-time-spiral.jpg`: the time spiral, almost four years back
4. `4-find.jpg`: everything from Kyoto, gathered
5. `5-islands.jpg`: islands, one for each place

To take them again, run a Debug build in the Apple Vision Pro simulator with these arguments, then `xcrun simctl io booted screenshot`. You'll get drawings, unless you make the change that [the site's README](../docs-site/README.md#the-films) describes. The file it makes has transparency, which Apple refuses, so convert it to JPEG.

| Picture | Arguments |
| :--- | :--- |
| 1 | `-sample 100 -closeControls 1` |
| 2 | `-sample 100 -closeControls 1 -open 1199 -week 1` |
| 3 | `-sample 100 -closeControls 1 -arrangement spiral -year 8` |
| 4 | `-sample 100 -closeControls 1 -find kyoto` |
| 5 | `-sample 100 -closeControls 1 -arrangement place -look 3.3` |

## Notes for App Review (4,000 bytes)

Fill in the visionOS version you tested on.

```text
WHAT IT IS
Photo Planetarium shows a person's photo library as a space they can stand in on Apple Vision Pro. It's for anyone who wants to look back through their own photos. There's no account, no sign-in, no purchase and no server.

TRYING IT WITHOUT A PHOTO LIBRARY
On the first screen, choose "Look around with made-up photos". It opens the full app with 1,200 drawings and needs no permission. The same button is there if photo access is refused, if no photos are shared, or if the library is empty. The screenshots show the same views with real photos, which are CC0, in place of the drawings.

WHY IT ASKS FOR PHOTO ACCESS
The app's whole purpose is to show the library at once, arranged by time, place and album. The photo picker returns only the photos someone picks, one visit at a time, so it can't do that. Sharing only some photos works too. The app only reads: no code in it changes the library. Photos has no read-only permission for a library, so it asks for read and write.

WHAT TO TRY
1. Look at a photo and pinch to open it. Pinch empty space to close it.
2. Pinch empty space and drag sideways to turn the space.
3. Pinch a photo and carry it somewhere. It moves only in the app.
4. In the controls, switch between Sphere, Time spiral and Islands.
5. In the controls, type Kyoto in the search field, or look at the microphone and say it.
6. Press Leave to come back out.

SERVICES IT USES
Apple Maps gets a location rounded to a tenth of a degree (11 km or less), to name places. Names older than 30 days are deleted the next time the app reads the library. Apple's dictation is used if someone says a search. Nothing else leaves the device, and the developer receives nothing.

TESTED ON
Apple Vision Pro with visionOS [VERSION].
```

## Questions App Store Connect asks

Suggested answers, from what the app does. They're your declarations, so check each one.

| Question | Suggested answer | Because |
| :--- | :--- | :--- |
| Primary category | Photo & Video | It's a photo app |
| Age rating | No or None to everything, which comes to 4+ | It shows people their own photos. No web access, chat, sharing, ads or purchases. |
| Shared location (new since November 2026) | No | It never shows anyone else where someone is |
| Does this app collect data? | No | Apple counts data as collected when it leaves the device for you or a partner to keep. Nothing here does. |
| App motion | No high motion | The app never moves your viewpoint. Your room stays still, and only the photos move. Drift, which turns them slowly by itself, is off to begin with. Read [Apple's guide](https://developer.apple.com/help/app-store-connect/reference/app-information/provide-app-motion-information/) after wearing it for a while. You can change the answer at any time. |
| Content rights | Yes, it has third-party content, and you have the rights to it | That's the fonts, which have open licenses, and those are in the app. The made-up photos were drawn for it. The photos in the screenshots are CC0, and aren't in the app. |
| Digital goods and services, if it appears | No | It sells and unlocks nothing. The answer for the EU can't be changed for 12 months. |
| Encryption | It won't ask | `Config/Info.plist` already says there's none beyond Apple's own |
| Copyright | The year, then the owner's name | App Store Connect adds the © itself |
