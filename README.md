<p align="center">
  <img src="assets/brand/mockareel-icon.png" width="96" height="96" alt="Mockareel film-reel fish icon">
</p>
<h1 align="center">Mockareel</h1>
<p align="center">Create mock app reels from your photos and videos.</p>
<p align="center">
  <a href="https://github.com/jc-tanedo/mockareel/actions/workflows/android-debug.yml"><img src="https://github.com/jc-tanedo/mockareel/actions/workflows/android-debug.yml/badge.svg?branch=main" alt="Android build"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL 3.0 license"></a>
  <img src="https://img.shields.io/badge/platform-Android-3DDC84" alt="Android">
</p>
<p align="center">
  <a href="https://github.com/jc-tanedo/mockareel/releases">Releases</a> ·
  <a href="docs/user-guide.md">User guide</a> ·
  <a href="#development">Development</a> ·
  <a href="docs/android-ci.md">Build & release</a> ·
  <a href="SECURITY.md">Security</a>
</p>

Mockareel is a Flutter editor for 9:16 videos that recreate familiar app interfaces. Choose a template, add your media, customize the UI, and export a reel. Projects save locally and can be shared as portable backups.

> **New in 0.18.1** — A compact editor with an expandable preview, drag-to-reorder thumbnails, collapsible clip properties, and square input fields for precise editing. [Releases](https://github.com/jc-tanedo/mockareel/releases).

## Templates

| Template | What you can make |
| --- | --- |
| **Maps place story** | A map or photo header, editable place details and buttons, horizontal media cards, movable text, optional featured review, and light/dark output. |
| **TikTok FYP scroll** | Typed search or a home-screen opening, editable posts and engagement counts, timed vertical swipes, and an optional app-close ending. |
| **[Streetview journey](docs/streetview.md)** | A captured Maps opening, per-media locations and Street View overlays, directional movement or return-to-Maps transitions, and an optional map ending. |
| **[Streetview 3D](docs/streetview.md#streetview-3d)** | Interactive 3D building orbits from Google Photorealistic 3D Tiles or open building footprints, distinct same-pin walls with tap-to-pick and shuffle controls, photo depth walkthroughs, and aerial cross-pin flights. |

All templates support photos, trimmed video, animated GIFs with timing/loop controls, framing controls and optional background music. The FYP home screen includes iPhone, Android, Pixel and Samsung One UI presets, plus controls for using a supplied screenshot without duplicate overlays. Each preset uses its own layout and editable app artwork based on home-screen references.

## Get started

1. [Install Mockareel with Obtainium][obtainium] for release updates, or [download the signed APK from the latest release](https://github.com/jc-tanedo/mockareel/releases/latest). Debug APKs are available in the run summary of each [Android debug build](https://github.com/jc-tanedo/mockareel/actions/workflows/android-debug.yml). Earlier previews remain on [`apk-preview`](https://github.com/jc-tanedo/mockareel/tree/apk-preview).
2. Select **New project**, choose a template, and add your photos or videos.
3. Arrange your media in **Clips**, preview the result, then select **Export → Export video**.

[obtainium]: https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522dev.mockareel.mockareel%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252Fjc-tanedo%252Fmockareel%2522%252C%2522author%2522%253A%2522jc-tanedo%2522%252C%2522name%2522%253A%2522Mockareel%2522%252C%2522additionalSettings%2522%253A%2522%257B%255C%2522apkFilterRegEx%255C%2522%253A%255C%2522%2528%255E%257C%252F%2529mockareel-%255B0-9%255D%252B%255B.%255D%255B0-9%255D%252B%255B.%255D%255B0-9%255D%252B-release%255B.%255Dapk%2524%255C%2522%252C%255C%2522autoApkFilterByArch%255C%2522%253Afalse%257D%2522%257D

[Full user guide →](docs/user-guide.md)

- **Output:** 1080 × 1920 MP4 at 60 fps with Material 3 Expressive motion; Maps also exports transparent/full PNG stills.
- **Audio:** choose background music from your device with volume, start offset, loop, and end fade-out; optionally mix original video clip audio with per-clip mute.
- **Projects:** autosave on device; `.mockareel` backups include media and editable settings.
- **Maps:** Browser search and map-header capture need no API key. Optional API access is under **Advanced · Google Maps**. [Configure Maps →](docs/google-maps.md)

## Development

Requires **Flutter 3.47.7**, **JDK 21** and **Android SDK 36**. Install the Android NDK/CMake versions listed in the [development guide](docs/development.md).

```sh
git clone --single-branch --branch main https://github.com/jc-tanedo/mockareel.git
cd mockareel
flutter pub get --enforce-lockfile
bash tool/ci/check_android.sh
bash tool/ci/build_apk.sh debug
```

The app uses Dart for editing, models and storage, with Android Media3 for video export. Android is the current export target; other platforms are not yet configured.

[Architecture & testing](docs/development.md) · [CI & release signing](docs/android-ci.md) · [Brand assets](assets/brand/)

## Status

Mockareel is an early preview. Automated checks cover models, editor interactions, project backups and rendered UI surfaces. Device testing has covered Maps lookup/header capture, GIF playback and MP4 export. Browser lookup depends on Google's page layout; manual editing, uploaded headers and optional API access remain available. App launch/close exports render live video inside the opening and closing window on OS home-screen presets (custom video wallpapers retain a post still inside the window).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup and contribution guidelines. Report security issues privately using [SECURITY.md](SECURITY.md).

## License

[GNU General Public License v3.0](LICENSE). Mockareel is an independent project; the interface templates are not affiliated with Google, TikTok, Apple or Samsung.
