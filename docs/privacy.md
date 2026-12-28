# It *reads* them. That's all.

Photo Planetarium never edits, moves or deletes anything in your library. This page is its privacy policy: what it reads, what leaves your Apple Vision Pro, what it keeps, and how to get rid of that. Last changed December 28, 2026.

## What it reads

All of this is worked out on your Apple Vision Pro. The only parts that leave it are in the next table.

| What | Why |
| :--- | :--- |
| Your photos | To hang them |
| When each was taken and last edited, its shape, which albums it's in, whether it's a favorite, and what kind it is | To arrange them, find them and tell you about the open one |
| Where each was taken | To group photos by place and find them by name |
| Where your head is while you're inside | To hang the photos at the height of your eyes, and gather results in front of you. It isn't saved. |

It can't tell where you're looking. visionOS keeps that to itself, and only tells an app what you pinched.

## What leaves your device

| What | Where it goes | Why |
| :--- | :--- | :--- |
| A rough location, rounded to a tenth of a degree, which is 11 km or less | Apple Maps | To turn coordinates into “Kyoto”. It asks once for each area, not for each photo, and checks again every few weeks. |
| Your voice, if you say a search | Apple's dictation | To turn it into words. Depending on your language and settings, that may happen on Apple's servers. Photo Planetarium only gets the words. |
| Nothing else from Photo Planetarium | Nowhere | There's no account, no server, no ads, no tracking and no analytics. |

Your photos come the other way. When you go in, Photo Planetarium asks Photos for a small copy of every picture, and any that aren't on your device yet come down from iCloud then. The ones near you get a sharper copy, and the big one only comes down when you open a photo. Apple's own Photos framework does the downloading.

Apple is the only company Photo Planetarium sends anything to. It handles all of this under [its own privacy policy](https://www.apple.com/legal/privacy/), which protects it at least as well as this page does. Nothing is ever sold.

This page is on a website, though, and so is the help. Opening either from the app shows it in Safari. The site is hosted by GitHub, which [logs the IP address](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages#data-collection) of anyone who visits.

## What the developer can see

Photo Planetarium itself sends its developer nothing. Apple can pass some things on:

- **If you get it from the App Store:** how many people did, and where, but not who. If you've chosen to share analytics with app developers in Settings, that adds crash reports and how much the app gets used.
- **If you're testing it through TestFlight:** your crashes, how much you use the app, details of your device and, if you were invited by email, your name and email address. Any feedback you send comes too. If that has a screenshot, it shows whatever photos were in view.

All of it is only used to fix and improve Photo Planetarium. [Apple explains what TestFlight shares](https://www.apple.com/legal/privacy/data/en/test-flight/), and keeps it for a year. To have yours deleted, [ask](#ask-about-it).

## What it keeps

Photo Planetarium keeps these in the app, and doesn't send them anywhere:

- Where you've hung photos
- The names of places it has looked up, and the rough location each one goes with
- Whether Lock photos is on

If you back up your Apple Vision Pro to iCloud, they can be in that backup, like any other app's.

## Get rid of it

Once a place name is 30 days old, it's deleted the next time Photo Planetarium reads your library, and looked up again if it's still needed. [Returning photos to where they started](move-a-photo.md#change-your-mind) forgets where you'd hung them. Anything left goes when you delete Photo Planetarium. Copies in an iCloud backup go when you delete the backup, in Settings.

Once photo access is off, the app can't read your library. That doesn't delete what's in the list above.

## Change what it can see

On your Apple Vision Pro, go to **Settings > Privacy & Security > Photos**. You can share fewer photos, or none, and Photo Planetarium will make do.

> [!NOTE]
> **no photos at all?**
>
> The made-up ones work without any permission, and you can try every arrangement and gesture with them. They're on the first screen until you share your own.

## Why it asks for so much

Photos doesn't have a “look but don't touch” permission for whole libraries. An app that wants to read yours gets asked in the same words as one that wants to change it. So it comes down to a promise, and here it is: there's no code in Photo Planetarium that writes to your library.

You don't have to take that on trust. It's all [open source](https://github.com/risadams/photo-planetarium), and these are the files to read:

| File | What to look for |
| :--- | :--- |
| `PhotoKitSource.swift` | How it reads your photos |
| `PlaceNamer.swift` | What it sends to Apple Maps, and how long it keeps the answers |
| `SpaceModel.swift` | Where it asks for permission |

Then search the code for `performChanges` and `SavedPhotosAlbum`, the usual ways to write to a library. You won't find either.

## Ask about it

[Open an issue on GitHub](https://github.com/risadams/photo-planetarium/issues) with any question about this page. If the policy changes, the date at the top does too, and [every earlier version](https://github.com/risadams/photo-planetarium/commits/main/docs/privacy.md) stays readable.
