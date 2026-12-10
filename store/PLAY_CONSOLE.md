# Google Play Console — TurtleVault

Everything Play Console asks for, with the answers that match the code.
Listing texts are in `fastlane/metadata/android/{en-US,ru-RU}/`;
graphics in `store/graphics/`.

## App setup

| Field | Value |
|---|---|
| App name | TurtleVault: Password Manager |
| Package | `dev.nn80nn.turtlevault` |
| Default language | English (United States); add Russian translation |
| App or game | App |
| Free or paid | Free |
| Category | Tools (alternative: Productivity) |
| Tags | Password manager, Security, Privacy |
| Contact email | **required, shown publicly** — e.g. a mailbox on nn80nn.dev |
| Website | https://nn80nn.github.io/MultiVault/ |
| Privacy policy | https://nn80nn.github.io/MultiVault/privacy-policy.html |

## Signing

* Use **Play App Signing** (default). Google generates and keeps the app signing key.
* Upload key: `turtlevault-upload.jks`, kept offline outside the repository
  (password and fingerprints in the `README.txt` stored next to it).
* Upload `build/app/outputs/bundle/release/app-release.aab`.
* Note: the APK on GitHub Releases is signed with the **upload** key, the Play
  version with Google's **app signing** key, so a user cannot update one with the other.
  That is normal; say so in the README.

## App content

### Privacy policy
URL above.

### Ads
No, the app contains no ads.

### App access
All functionality is available without special access — the user creates a
local master password on first launch. (No login credentials needed for review.)

### Content rating (IARC questionnaire)
Category **Utility, Productivity, Communication or Other**. Answer **No** to every
question (no violence, sexual content, profanity, drugs, gambling, user
interaction/sharing, location sharing, purchases). Expected rating: Everyone / PEGI 3 / 0+.

### Target audience
18+ (choosing only adult age groups avoids the Families policy requirements).
Not designed for children.

### News app
No.

### Data safety

* **Does your app collect or share any of the required user data types?** — **No.**
  The vault is stored only on the device; Play's definition of *collection*
  covers data sent off the device.
  * Website icons: only the site host name goes to Google's favicon
    service and nothing is stored by the app → not "collected" under Play's definitions.
    (If you prefer to be conservative: declare *App activity → Other actions*,
    "shared", purpose *App functionality*, not linked to identity, ephemeral.)
  * Have I Been Pwned: 5-char hash prefix, k-anonymous → not user data.
* **Is all user data encrypted in transit?** — Yes (HTTPS only).
* **Do you provide a way for users to request deletion?** — Data is never collected;
  users delete everything by resetting the vault or uninstalling.
* Security practices you can tick: *Data is encrypted in transit*; independent security
  review — No.

### Government apps / financial features / health
No / None / No.

### Permissions declarations
* `BIND_AUTOFILL_SERVICE` — the app is an Autofill service. No extra declaration form,
  but the listing must make clear it is a password manager (it does).
* No `QUERY_ALL_PACKAGES`, no SMS/Call log, no location, no accessibility service.

## Store listing graphics

| Asset | Size | File |
|---|---|---|
| App icon | 512×512 PNG, 32-bit | `store/graphics/icon-512.png` |
| Feature graphic | 1024×500 PNG/JPG | `store/graphics/feature-graphic.png` |
| Phone screenshots | 2–8, 1080×2400 | `store/screenshots/phone/*.png` |

## Testing track (new personal developer accounts)

Personal accounts created after Nov 2023 must run a **closed test with at least
12 testers for 14 continuous days** before they can apply for production access.
Plan: upload the AAB to *Closed testing*, add testers by email list or Google Group,
share the opt-in link, wait 14 days, then apply for production.

## Release checklist

1. Bump `version:` in `pubspec.yaml` (`X.Y.Z+N`, N must grow every upload).
2. `flutter build appbundle --release` → upload to Play.
3. `git tag vX.Y.Z && git push origin vX.Y.Z` → GitHub Actions builds the signed APK
   and publishes a **draft** GitHub Release; review and publish it.
