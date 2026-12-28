# Get it *running*

Photo Planetarium isn't on the App Store. You build it on a Mac with Xcode, then run it on your headset or in the simulator.

## What you need

| To run it | You need |
| :--- | :--- |
| In the simulator | A Mac with Xcode 27 and its visionOS simulator. No headset, and no Apple Account. |
| On your headset | The same Mac, an Apple Vision Pro on visionOS 26 or later, and an Apple Account. Both have to be on the same Wi-Fi network, with IPv6 turned on in the router. You don't need a cable. |

## Try it in the simulator

This is the quickest way to see what it does.

```bash
git clone https://github.com/risadams/photo-planetarium.git
cd photo-planetarium
open PhotoPlanetarium.xcodeproj
```

1. Pick **Apple Vision Pro** from the destination menu at the top of the Xcode window.
2. Press **Run**, or Command-R.
3. On the first screen, choose **Look around with made-up photos**. The simulator's own library is nearly empty.

## Run it on your headset

The first three steps are one-time chores. After that it's just Run, until visionOS updates. Then the first run is slow again, and you may have to pair again.

### 1. Finish installing Xcode

Xcode needs some extra system software before it can talk to a headset. Skip this and the headset may never show up, with nothing to tell you why.

```bash
sudo xcodebuild -runFirstLaunch
```

### 2. Choose who signs the app

1. In Xcode, go to **Xcode > Settings > Apple Accounts** and sign in.
2. Click the project at the top of the sidebar, then the **PhotoPlanetarium** target, then **Signing & Capabilities**.
3. Click **Set Up Signing** and pick your team. A free account shows up as a personal team. If there's no such button, use the **Team** menu there.
4. If Xcode says the bundle identifier is taken, change `com.risadams.photoplanetarium` to something of your own.

### 3. Pair the headset

1. **Headset:** open **Settings > General > Remote Devices** and stay on that page.
2. **Mac:** in Xcode, choose **Xcode > Open Developer Tool > Device Hub**.
3. **Mac:** click **+**, then **Pair Nearby Device…**, and pick Apple Vision Pro. If your Mac asks to find devices on your network, click **Allow**. Click **Next** and type in the PIN the headset shows. If the headset asks whether to trust this computer, tap **Trust**.
4. **Headset:** open **Settings > Privacy & Security > Developer Mode** and turn it on. The switch only appears once you've started pairing. Restart when it asks, then confirm that you want it on.

### 4. Press Run

1. Pick your headset *by name* from the destination menu. **Any visionOS Device** can only build.
2. Put the headset on and unlock it.
3. Press **Run** on the Mac.

> [!IMPORTANT]
> **the first time is slow**
>
> Xcode copies about 6 GB of system files from the headset before it installs anything. That's around five minutes over Wi-Fi, and Xcode can say it's running while nothing shows up in the headset. Leave it alone and keep the headset awake.

Once it's installed, Photo Planetarium is in your Home View and you can open it without the Mac.

## Free account or paid?

| What you get | Free Apple Account | Paid developer membership |
| :--- | :--- | :--- |
| How long the app opens for | 7 days, then press Run again | Up to a year |
| Limits | 3 devices, and 3 of your own apps on each | No need to worry about it |

## Get a newer version

Run `git pull` in the folder, then press Run again. Photos you've hung somewhere stay where you hung them.

If git says your changes to `project.pbxproj` are in the way, that's your signing team, and your bundle identifier if you changed it. Write the identifier down first. Then put the file back and pull:

```bash
git restore PhotoPlanetarium.xcodeproj/project.pbxproj
git pull
```

Pick your team again, and type in the same identifier. A different one gets you a second Photo Planetarium, without the photos you've hung.

> [!NOTE]
> **If yours is still called MindVision**
> That's this app's old name. Put back `MindVision.xcodeproj/project.pbxproj` instead, pull, then open `PhotoPlanetarium.xcodeproj`. It installs as a new app, and the photos you've hung stay behind in the old one.

Stuck? Go to [When something's wrong](trouble.md).
