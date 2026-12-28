# Testing Photo Planetarium on your Vision Pro

How to get Photo Planetarium from Xcode onto a real headset, and what to try once it's there.

The setup steps come from Apple's Xcode 27 documentation. Photo Planetarium has run on one real headset so far.

## What you need

- A Mac with Xcode 27, and an account on it that can install software
- An Apple Vision Pro on visionOS 26 or later
- Both on the same Wi-Fi network, with IPv6 turned on in the router
- An Apple Account. A free one works, but the app stops opening after 7 days, and then you press Run again. You also get at most 3 devices, and 3 of your own apps on each. With a paid developer membership the app lasts up to a year.

You don't need a cable. Apple sells a Developer Strap that adds one, but only to paid members.

## Set up, once

### 1. Finish installing Xcode (Mac)

Xcode needs some extra system software before it can talk to a headset. Check whether you have it:

```sh
xcodebuild -checkFirstLaunchStatus; echo $?
```

`0` means you're done. Anything else means you aren't, so run this and enter your Mac password:

```sh
sudo xcodebuild -runFirstLaunch
```

Skip this and the headset may never show up, with nothing to tell you why.

### 2. Choose who signs the app (Mac)

1. Open `PhotoPlanetarium.xcodeproj`.
2. Go to **Xcode > Settings > Apple Accounts** and sign in.
3. Click the project at the top of the sidebar, then the **PhotoPlanetarium** target, then **Signing & Capabilities**.
4. Click **Set Up Signing** and pick your team. A free account shows up as a personal team. If there's no such button, turn on **Automatically manage signing** and pick your team there.
5. If Xcode says the bundle identifier is taken, change `com.risadams.photoplanetarium` to something of your own.

Xcode writes your team ID into `PhotoPlanetarium.xcodeproj/project.pbxproj`. This repository is public, so leave that file out of your commits unless you want the ID in it.

### 3. Pair the headset (both)

1. **Headset:** open **Settings > General > Remote Devices** and stay on that page.
2. **Mac:** in Xcode, choose **Xcode > Open Developer Tool > Device Hub**.
3. **Mac:** click **+**, then **Pair Nearby Device…**, and pick Apple Vision Pro. If your Mac asks to find devices on your network, click **Allow**.
4. **Mac:** select your headset, click **Next**, and type in the PIN the headset shows.
5. **Headset:** if it asks whether to trust this computer, tap **Trust**.

Older instructions send you to a window called Devices and Simulators. Device Hub does that job in Xcode 27.

### 4. Turn on Developer Mode (headset)

1. Open **Settings > Privacy & Security > Developer Mode** and turn it on. The switch only appears once you've started pairing.
2. Restart when it asks, then confirm that you want it on.

Developer Mode makes the headset a little less secure. You can turn it off again when you've finished testing.

## Run it

1. **Mac:** pick your headset from the run destination menu at the top of the Xcode window.
2. **Headset:** put it on and unlock it.
3. **Mac:** press **Run** (Command-R).

The first time, Xcode copies about 6 GB of system files from the headset to your Mac before it installs anything. Over Wi-Fi that takes around five minutes, and Xcode can say it's running while nothing shows up in the headset. Leave it alone and keep the headset awake. It happens again after each visionOS update.

Once it's installed, Photo Planetarium is also in your Home View, and you can open it without the Mac.

To see Xcode while you're wearing the headset, use Mac Virtual Display.

## What to try

Start with **Look around with made-up photos**. It needs no permission and has 1,200 photos in it. Then go through this list. The last column is where to look if something feels wrong.

| Try | What should happen | Where it's set |
| :--- | :--- | :--- |
| Go in standing up, then again sitting down | Photos hang around your eyes, not over your head or at your knees | `HeadTracker.swift` |
| Look at a photo without pinching | It lights up | `NearPhoto.swift` |
| Pinch it | It opens about 1.3 m away, with its details beside it | `openDistance` in `SpaceRenderer.swift` |
| Pinch empty space | It closes | `tap` in `SpaceRenderer.swift` |
| Pinch a far-off speck | That moment comes close, and nothing opens yet | `tap` in `SpaceRenderer.swift` |
| Pinch a photo and carry it, also toward you and away | It follows your hand and stays where you let go | `carry` in `SpaceRenderer.swift` |
| Pinch empty space and drag sideways | The space turns with your hand and the photos fade by half | `turnGain` in `SpaceRenderer.swift` |
| Turn on **Lock photos** in the controls and drag from a photo | The space turns just as it does from a gap, and the photo keeps its place among the others | `drag` in `SpaceRenderer.swift` |
| With **Lock photos** on, pinch a photo with both hands and spread them slowly through a few years | The years keep going for as long as you hold on. Turn **Lock photos** off again before you go on. | `pull` in `SpaceView.swift` |
| Pinch with both hands and spread them | Older years come closer. Twice as far apart is two years. | `pull` in `SpaceView.swift` |
| Look at the microphone in the search field and say "Kyoto" | Results gather in front of you | `ControlsView.swift` |
| Turn round, then hold the Digital Crown | Everything comes round to face you | `recenter` in `SpaceRenderer.swift` |
| Close the controls | A **Show controls** button appears, low in front of you | `offerControls` in `SpaceRenderer.swift` |

Then do the same with two settings from **Settings > Accessibility**:

- **Reduce Motion:** changing the arrangement fades out and back in, and nothing flies past you.
- **VoiceOver:** each photo says what kind it is, where it's from and its date, and offers **Hang it closer** and **Hang it farther**.

### Your own photos

1. Press **Leave**, then **Use my own photos**, and allow access to all of them.
2. Go in. Photos that are on the headset show up first. The ones that are only in iCloud follow.
3. Open a photo that's only in iCloud. It should start soft and turn sharp.
4. Move a few photos, then open Apple's Photos app. Nothing should have changed there.
5. Stay in for ten minutes with your whole library. Watch for stutters, for the headset getting warm, and for the app closing by itself.

## Let it check itself

A debug build can run through opening, carrying, undoing, turning, searching and refreshing by itself, and log each result.

1. Choose **Product > Scheme > Edit Scheme…**, then **Run**, then the **Arguments** tab.
2. Under **Arguments Passed On Launch**, add `-sample 100` and `-hands 1`.
3. Press Run, look straight ahead, and don't touch anything until it's done.
4. Type `rehearsal` into the filter under Xcode's console.

You should see 31 lines that start with `rehearsal ok` and then `rehearsal done`. Any line with `FAILED` names what went wrong. It only uses the made-up photos.

It can't tell whether visionOS recognizes your pinch. That's what the list above is for.

Take the arguments out again when you're finished, or the app will do this every time you run it from Xcode.

## Measure the speed

For a quick look, use the arguments `-sample 4000`, `-timing 1` and `-pull 1`. That slides through 48,000 made-up photos and logs how long Photo Planetarium spends on each frame. Filter the console for `timing`.

In the simulator on a Mac it's typically 3 ms a frame and about 7 ms at worst, after one stutter of about 65 ms as the space opens. Expect the headset to be slower. visionOS draws 90 frames a second, so there are 11 ms for everything, and Photo Planetarium should stay well under that.

For real numbers:

1. Choose **Product > Profile**. That builds the faster release version, which ignores the arguments above.
2. Pick **RealityKit Trace** and start recording.
3. Go in with your own library, turn, slide through the years and open a few photos.
4. Look for dropped frames, and for orange or red under **System Power Impact**.

## If something's wrong

| What you see | What to do |
| :--- | :--- |
| The headset isn't in Device Hub | Do step 1 again. Then check that both are on the same Wi-Fi, that IPv6 is on, and that the headset is on its Remote Devices page. Restart the headset if it still doesn't show. |
| There's no Developer Mode switch | Start pairing first, then look again |
| "A build only device cannot be used to run this target" | The run destination is **Any visionOS Device**, which can only build. Click it at the top of the Xcode window and pick your headset by name. |
| Your Mac says codesign wants to use a key in your keychain | Enter your Mac password and click **Always Allow**. If you click Deny, the build fails with `errSecInternalComponent`. |
| Xcode says it's running, but there's nothing in the headset | On the first run, and again after each visionOS update, it's still copying system files. Look for "Copying OS library symbols" and a percentage at the top of the Xcode window, and wait. |
| Signing says your team is missing | Do step 2 again. The project ships without a team. |
| The headset won't open the app because it doesn't trust the developer | Look in **Settings > General > VPN & Device Management** for your account, and trust it there |
| It worked last week and now it won't open | Free accounts run out after 7 days. Press Run again. |
| The headset is gone from Xcode after a visionOS update | Pair it again. You may need a newer Xcode too. |
| Photo Planetarium finds no photos | Check **Settings > Privacy & Security > Photos** on the headset |

## What to write down

These are the things only a headset can answer:

- Do turning and changing years feel too fast, too slow or right?
- Is a photo easy to pick up on the first try? Does turning the space ever grab one by accident?
- Does anything make you queasy? What were you doing?
- Are the controls easy to reach, sitting and standing?
- How many photos do you have, and did it stay smooth?

## From Apple

- [Managing your devices in Device Hub](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub)
- [Running your app on a device](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
- [Turning on Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
- [What a free account includes](https://developer.apple.com/support/compare-memberships/)
- [Measuring a visionOS app](https://developer.apple.com/documentation/visionos/analyzing-the-performance-of-your-visionos-app)
