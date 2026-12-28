# It *reads* them. That's all.

MindVision never edits, moves or deletes anything in your library. Here's what it does do, and what leaves your headset.

## What leaves your headset

| What | Where it goes | Why |
| :--- | :--- | :--- |
| A rough location, rounded to about 11 km | Apple Maps | To turn coordinates into “Kyoto”. It asks once for each area, not for each photo. |
| Your voice, if you say a search | Apple's dictation | To turn it into words. Depending on your language and settings, that may happen on Apple's servers. MindVision only gets the words. |
| Nothing else from MindVision | Nowhere | There's no account, no server and no analytics. |

Your photos come the other way. When you go in, MindVision asks Photos for a small copy of every picture, and any that aren't on your headset yet come down from iCloud then. The ones near you get a sharper copy, and the big one only comes down when you open a photo. Apple's own Photos framework does the downloading.

## What it keeps

MindVision keeps these in the app, and doesn't send them anywhere:

- Where you've hung photos
- The names of places it has looked up
- Whether Lock photos is on

If you back up your headset to iCloud, they can be in that backup, like any other app's.

## Why it asks for so much

Photos doesn't have a “look but don't touch” permission for whole libraries. An app that wants to read yours gets asked in the same words as one that wants to change it. So it comes down to a promise, and here it is: there's no code in MindVision that writes to your library.

You don't have to take that on trust. It's all [open source](https://github.com/risadams/mindvision), and these are the files to read:

| File | What to look for |
| :--- | :--- |
| `PhotoKitSource.swift` | How it reads your photos |
| `PlaceNamer.swift` | What it sends to Apple Maps |
| `SpaceModel.swift` | Where it asks for permission |

Then search the code for `performChanges` and `SavedPhotosAlbum`, the usual ways to write to a library. You won't find either.

## Change what it can see

On the headset, go to **Settings > Privacy & Security > Photos**. You can share fewer photos, or none, and MindVision will make do.

> [!NOTE]
> **no photos at all?**
>
> The made-up ones work without any permission, and you can try every arrangement and gesture with them. They're on the first screen until you share your own.
