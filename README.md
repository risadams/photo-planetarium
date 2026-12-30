# Photo Planetarium

An Apple Vision Pro app that hangs your whole iCloud photo library in the air around you.

![The sphere: photos hanging all around a living room](docs/sphere.jpg)

Most photo apps show you a grid and make you scroll. This one puts every photo in the room at once. What you took lately is close enough to touch, and older photos sit farther out, in the gaps between the newer ones. A library of 48,000 still shows nearly all of them.

It only reads. Photos you move around stay moved in Photo Planetarium, and your library never changes.

## Quick start

You need a Mac with Xcode 27 and the visionOS simulator, or a Vision Pro on visionOS 26 or later.

```sh
open PhotoPlanetarium.xcodeproj
```

Pick **Apple Vision Pro** as the destination and press Run. No photos in the simulator? Choose **Look around with made-up photos** on the first screen.

To run on a headset, pick your team under Signing & Capabilities first. The project ships without one.

## Using it

| To | With your hands | Or in the controls |
| :--- | :--- | :--- |
| Open a photo | Look at it and pinch. Pinch empty space to close it. | |
| Move a photo | Pinch it and carry it, with Lock photos off | Open it, then Hang closer or Hang farther. Undo, Put all back |
| Turn the space | Pinch empty space and drag. With Lock photos on, drag from anywhere. | Look left, Look right, Drift |
| Change years | Pinch with both hands and spread them | Year |
| Bring your room back | Double-click the Digital Crown | Your room |
| Find something | Look at the microphone and say "Kyoto, May 2022" | Search |

Every gesture and button, with a film of each arrangement, is in [the docs](docs/README.md).

There are three arrangements.

| Sphere | Time spiral | Islands |
| :--- | :--- | :--- |
| All around you, nearest in time is nearest to you | One loop per year, climbing | One pile per place, album or kind |
| ![Sphere](docs/sphere.jpg) | ![Time spiral](docs/spiral.jpg) | ![Islands](docs/islands.jpg) |

Open a photo and you can gather others from that week underneath it, up to 16.

![An open photo with the rest of its week below](docs/open.jpg)

The photos in these pictures are real, and [these people gave them away](docs/thanks.md). The made-up ones that come with the app are drawings.

## What it does with your photos

- It asks Photos for access, then reads. No code in the app writes to the library.
- When you go in, it asks for a small copy of every photo. Any that are only in iCloud download then, through Apple's Photos framework. The full photo downloads when you open it.
- Place names come from Apple Maps. It gets a location rounded to a tenth of a degree (11 km or less), once per area, and is asked again every few weeks. Names older than 30 days are deleted the next time the app reads your library.
- There's no account, no server and no analytics.

## What it doesn't do yet

- **Much headset testing.** It has run on one Vision Pro so far, so the hand gestures still need tuning.
- **People.** Photos doesn't share names or faces with other apps.
- **Videos.** It skips them.
- **Depth.** Spatial photos and panoramas open flat.

## How it's put together

| Where | What |
| :--- | :--- |
| `PhotoPlanetarium/App` | The shared model, scenes and type |
| `PhotoPlanetarium/Library` | Reading Photos, naming places |
| `PhotoPlanetarium/Space` | Drawing the photos, gestures |
| `PhotoPlanetarium/Screens` | First screen, controls, photo details |
| `Packages/PhotoPlanetariumCore` | Arrangements, search and saved moves, with no Apple UI code. This is where the app's tests are. |
| `docs`, `docs-site` | The user docs, and [the website made from them](docs-site/README.md) |

Up to 220 photos nearest you are separate objects with sharp pictures and their own highlight. Every other photo is part of one mesh, drawn from a few big textures of small copies. That's how it gets to tens of thousands.

## Development

Run the tests:

```sh
cd Packages/PhotoPlanetariumCore
swift test
```

Fill a running simulator's Photos library with 300 dated, located, made-up photos (also from `Packages/PhotoPlanetariumCore`):

```sh
swift run seed-photos ~/Desktop/seed-photos
xcrun simctl addmedia booted ~/Desktop/seed-photos/*.jpg
```

Debug builds take launch arguments, which is the quickest way to get to a particular view:

```sh
xcrun simctl launch booted com.risadams.photoplanetarium -sample 100 -arrangement spiral
```

| Argument | Does |
| :--- | :--- |
| `-sample 100` | Opens the space with made-up photos, this many a year for 12 years |
| `-enter 1` | Opens the space with the real library, once access is granted |
| `-arrangement spiral` | Starts in `spiral`, `place`, `album` or `kind` |
| `-find kyoto` | Searches |
| `-open 1199` | Opens a photo by its position, oldest first. Add `-week 1` to gather its week. |
| `-hands 1` | Runs the tap, carry, undo and turn checks and logs each result |
| `-demo sphere` | Plays a scripted tour for recording: `sphere`, `spiral` or `islands`. Add `-sample 100`. |
| `-timing 1` | Logs how much of each frame the app uses |
| `-pull 1` | Slides through every year and back |
| `-cancels 1` | Asks for 200 pictures, gives up on them, and logs that every request came back. Needs `-enter 1`. |

## License

Apache License 2.0. See [LICENSE](LICENSE).

The bundled fonts (Fraunces, Caveat and JetBrains Mono) are under the SIL Open Font License, with copies in `PhotoPlanetarium/Resources/Fonts`.
