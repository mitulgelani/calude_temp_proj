# Calculator — premium Flutter calculator

Zero third-party packages. No internet, no permissions, no ads, no data collected.

## Features
- Dark & light themes (follows the system theme, with a toggle at the top)
- Live result preview while you type
- Phone-style percent: `200 + 10%` = 220
- ± sign, decimals, operator replacement, divide-by-zero handling
- History sheet (tap an entry to reuse it)
- Swipe the display to delete · long-press ⌫ to clear · long-press the display to copy
- Haptics, press animations, tabular digits, adaptive launcher icon

## 1. Create the project (run once, inside this folder)
```bash
flutter create --org com.mitulgelani --project-name premium_calculator --platforms android .
flutter pub get
flutter test      # runs the engine tests
flutter run
```
`flutter create` keeps the files already here (main.dart, tests, manifest, icons)
and only adds the missing Android/Gradle files.
Package ID will be `com.mitulgelani.premium_calculator` — change `--org` if you want another.

## 2. Sign & build for Play
```bash
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Create `android/key.properties`:
```
storePassword=YOUR_PASSWORD
keyPassword=YOUR_PASSWORD
keyAlias=upload
storeFile=/absolute/path/to/upload-keystore.jks
```
In `android/app/build.gradle.kts` add the signing config (above `android {`, and inside it):
```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) load(FileInputStream(f))
}

android {
    // ...existing config...
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```
Then:
```bash
flutter build appbundle --release
# → build/app/outputs/bundle/release/app-release.aab
```

## 3. Play Console answers
- **App icon:** `store_assets/play_icon_512.png`
- **Feature graphic:** `store_assets/feature_graphic_1024x500.png`
- **Category:** Tools · **Contains ads:** No · **In-app purchases:** No
- **Data safety:** "No data collected" and "No data shared"
- **Content rating:** answer No to everything → Everyone / 3+
- **Target audience:** 18+ (avoids the Families policy review)
- **Privacy policy URL:** host `PRIVACY_POLICY.md` (GitHub Pages / Notion public page)

### Store listing copy
**App name:** Calculator – Simple & Clean
**Short description (80):** A beautifully simple calculator with live results, history and dark mode.
**Full description:**
A calculator that gets out of your way.

• Live results as you type
• Clean dark and light themes
• Smart percent: 200 + 10% = 220
• History of your recent calculations
• Swipe to delete, long-press to copy
• No ads. No tracking. No internet. No permissions.

Fast, private and designed to feel great to use.
