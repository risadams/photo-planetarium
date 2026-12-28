# Getting Photo Planetarium onto the App Store

The steps that need your paid Apple Developer Program membership, in order. The text and pictures to paste are in [`listing.md`](listing.md).

Checked against Apple's help pages on December 28, 2026. Apple moves things around, so if a button isn't where this says, search [App Store Connect Help](https://developer.apple.com/help/app-store-connect/).

## Settle these first

They're hard or impossible to change later.

- **The name.** An app name can only be used once on the App Store. No app in the US store had this one on December 28, 2026, but only App Store Connect can tell you for sure that it's free, when you create the app.
- **The bundle ID.** It's `com.risadams.photoplanetarium`. Once you upload a build it can't be changed, and it can't be used again if you delete the app.
- **The site's address.** The app opens the privacy policy and the help at `risadams.github.io/photo-planetarium`. Renaming the GitHub repository changes that address, and GitHub doesn't send people on from the old one, so don't rename it once a build is uploaded.
- **The seller's name.** With an individual membership, it's your legal name, and everyone can see it.
- **A contact address.** Apple wants an easy way to reach you, both in the app and on the support page. Get help in the app opens [`docs/trouble.md`](../docs/trouble.md), which only offers a public GitHub issue. Add an email address there and to the end of [`docs/privacy.md`](../docs/privacy.md).
- **The pages App Review reads.** They open the privacy policy and the help on [the site](https://risadams.github.io/photo-planetarium/privacy), not in this folder. Push `docs/` to `main`, wait for the Docs workflow, and check that both pages have changed.

## 1. Create the app

1. Sign in to [App Store Connect](https://appstoreconnect.apple.com). If there's a new agreement under **Business**, accept it. You can't add an app until you do.
2. While you're in **Business**, open **Agreements** and answer the Digital Services Act question about being a trader. You have to answer even if you don't sell in the EU. If you're a trader, your address, phone number and email are shown to people there, and Apple asks for proof of your address and a payment account.
3. Go to **Apps**, press **+**, then **New App**. Pick visionOS, the name, English and the bundle ID. If the bundle ID isn't in the list, [register it](https://developer.apple.com/help/account/identifiers/register-an-app-id/) first, as an explicit App ID.
4. The SKU is a private label only you see, like `photo-planetarium-visionos`. It can't be changed.

## 2. Send a build

1. In Xcode, pick your team under **Signing & Capabilities**, and **Any visionOS Device** as the destination.
2. Choose **Product > Archive**.
3. In the window that opens, press **Validate App** and fix anything it finds.
4. Press **Distribute App**, choose **App Store Connect**, then **Distribute**. Don't choose TestFlight Internal Only, because those builds can never go to anyone else.
5. Wait for Apple's email saying the build is ready.

Every upload needs a new build number. Raise `CURRENT_PROJECT_VERSION`, or let Xcode do it when you upload.

## 3. Try it through TestFlight

1. Open the **TestFlight** tab, press **+** next to **Internal Testing**, and add yourself and the build. There's no review for this.
2. Delete the copy that Xcode put on your Apple Vision Pro, so it asks for photo access again. That also forgets where you've hung photos. One from before the new name is a separate app called MindVision, so delete that too. Then install TestFlight, and get Photo Planetarium from there. That's the version people will get.
3. Try these first, then [what to try](../docs/testing-on-your-vision-pro.md#what-to-try) in the testing guide:
   - Refuse photo access, look around with the made-up photos, then turn access on in Settings
   - Share only a few photos, then add more in Settings
   - VoiceOver, from the first screen to an open photo and back out
   - Your whole library, for as long as you'd really use it
4. For testers outside your account, make a group under **External Testing**. The first build needs a review, and Apple asks for a description, a feedback address and your contact details.

A build stops working for testers after 90 days.

## 4. Fill in the listing

Press **Save**, at the top right, before you leave each page.

1. Open the visionOS version and paste what it asks for from [`listing.md`](listing.md).
2. Drag in the five screenshots. They can't be changed while the app's waiting for review.
3. Press **Set Up** under **App Motion Information**.
4. Add your name, email and phone number for App Review. The phone number needs its country code. No sign-in is needed.
5. In **App Information**, add the subtitle, then set the category, the age rating and content rights. The subtitle can't be added later without a new version.
6. In **App Privacy**, add the policy's address, answer the question, and press **Publish**.
7. In **Pricing and Availability**, set a price and the countries, even if it's free. A free app needs no bank or tax details, unless you're a trader.

## 5. Send it for review

1. In the **Build** section, press **+** and choose the build you tested.
2. Choose **Manually release this version**, so it doesn't go out while you're asleep, and press **Save**.
3. Press **Add for Review**. That only makes a draft.
4. Open the draft and press **Submit for Review**.

Apple aims to answer half of these within a day and nine in ten within two. A first app can take longer. If it's refused, the reason names a guideline, and you can reply right there.

## 6. On the day it's released

Once it's approved, open the visionOS version, press **Release This Version**, then **Confirm**. It can take up to 24 hours to show up.

These pages say Photo Planetarium isn't on the App Store. Change them once its App Store link opens, not before.

| File | Change |
| :--- | :--- |
| `docs/getting-it.md` | Put the App Store link first, and the Xcode steps under “Build it yourself” |
| `docs/limits.md` | Take out the App Store row. Take out the one about testing once it's no longer true. |
| `docs/testing-on-your-vision-pro.md` | The line about one real headset, once it's no longer true |
| `docs/comfort.md` | The note that VoiceOver hasn't been tried, once it has |
| `docs/README.md` and `docs-site/src/map.js` | The line about Getting it |
| `docs-site/src/front/Front.js` | The Get it running button |
| `README.md` | Add the App Store link, and drop the line about testing once it's no longer true |

You can't go back to an earlier version. To fix something, send a new one. If it can't wait, **Remove App From Sale**, at the bottom of **Pricing and Availability**, takes it off the App Store within a day. People who already have it keep it.
