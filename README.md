<div align="center">

<img src="docs/icon-app.png" alt="MobileVID icon" width="128" height="128" />

# MobileVID

**A multi-track video editor for phones, built with Flutter.**

Cut, layer, key out green screens, grade, add text and transitions, then export in 720p or 1080p. Everything runs on the device.

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS-3DDC84)
![Android](https://img.shields.io/badge/Android-7.0%2B%20(API%2024)-3DDC84?logo=android&logoColor=white)
![FFmpeg](https://img.shields.io/badge/render-FFmpeg-007808?logo=ffmpeg&logoColor=white)
![Version](https://img.shields.io/badge/version-1.0.0-F07B6A)

</div>

---

<table>
<tr>
<td width="320" valign="top">

<img src="docs/Screenshot_1.png" alt="The MobileVID editor: preview, transport and a multi-channel timeline" width="300" />

</td>
<td valign="top">

### At a glance

- 🎞️ **Multi-channel timeline** for video, photos, text and audio, with snapping, trimming and frame-accurate zoom
- 🟩 **Chroma key** for green and blue screens, previewed live on the GPU
- ✂️ **Split, speed, volume and fades** for every clip
- 🎨 **10 color filters** with adjustable strength
- 🔀 **Transitions:** fade, wipe, blur and circle
- 📐 **Free transform:** move, scale, rotate and flip any photo or video
- 🎤 **Vocal and music separation** from any stereo track
- 📤 **Export** the whole project in 720p or 1080p, or any single clip as a photo, video or sound
- 🏷️ **Projects with tags**, search and paged lists
- 🌐 **English and Vietnamese**, light and dark themes

</td>
</tr>
</table>

## Contents

- [Features](#features)
- [How it works](#how-it-works)
- [Getting started](#getting-started)
- [Project structure](#project-structure)
- [Dependencies](#dependencies)
- [Testing](#testing)
- [Author](#author)

## Features

### Editing

| | |
|---|---|
| **Channels** | Any number of video, photo, text and audio channels, stacked like layers. Hide, mute and reorder them from the channel label. |
| **Timeline** | A centered playhead, snapping to clip edges and the playhead, and trim handles. Zoom with a pinch or the − / fit / + buttons, down to single frames. The ruler reads seconds and frames. |
| **Clips** | Split, duplicate and delete clips. Set the speed (0.25× to 4×), volume and fade in or out. |
| **Free transform** | Corner handles scale and rotate a clip, and edge handles stretch it. Two fingers scale it in proportion. Fit, fill, rotate 90° and flip are one tap each. |
| **Chroma key** | Turn it on and the key color is detected from the frame's edges. Set strength, soft edge and spill removal, or pick the color with a magnifying eyedropper. A matte view shows what is kept. |
| **Filters** | Vivid, Warm, Cool, Mono, Noir, Vintage, Film, Fade, Cinematic and Dreamy, each with a strength slider. |
| **Text** | Text clips with their own style, placed over the video. |
| **Audio** | Extract a video's sound to its own channel. Split a song into vocals and music. |
| **Undo / redo** | Every edit, including a whole sheet session or gesture, undoes as one step. |

### Projects

- **Six aspect ratios:** 9:16, 16:9, 1:1, 4:5, 4:3 and 21:9.
- **Fit modes:** fit, fill, or a blurred backdrop for media that does not match.
- **Frame rate and audio bitrate:** 24, 30 or 60 fps, and 96 to 320 kbps.
- **Autosave:** every project saves itself as you edit.
- **Home screen:**
  - 9:16 covers showing each project's length and ratio;
  - lists that load a page at a time;
  - a side panel to search by name or tag, accents ignored.

### Export

- **Whole project:** MP4 (H.264 + AAC) in **720p** or **1080p**. Uses the hardware encoder and falls back to software. Save to the gallery or share.
- **Single clip:**
  - **Video:** MP4; a keyed video gets a black backdrop.
  - **Photo:** JPG, or PNG with transparency when keyed.
  - **Sound:** M4A, saved to a folder of your choice.

  Choose between the clip as edited and the original file.

## How it works

```
            ┌─────────────┐      edits      ┌──────────────────┐
  touch ──► │   Editor    │ ──────────────► │  Project (JSON)  │ ──► autosave
            │ Controller  │ ◄── undo/redo ──│  tracks · clips  │
            └─────┬───────┘                 └────────┬─────────┘
                  │                                  │
          live preview                         export
                  ▼                                  ▼
   Flutter widgets + video_player       buildExport() ─► one FFmpeg
   + GLSL chroma key shader (Impeller)  filter graph ─► MP4 / PNG / M4A
```

- **One source of truth.** A project is plain JSON. The preview and the export both read it, and both use the same math: the chroma key shader matches FFmpeg's `chromakey` and `despill` filters, and color filters are the same 4×5 matrix on both sides. Tests run real FFmpeg to check that the two agree pixel by pixel.
- **One FFmpeg command per export.** Channels are laid over a black canvas from the bottom up. Clips joined by transitions become a single `xfade` stream, with frozen-frame padding so nothing shifts in time. Audio is cut, sped up, faded, delayed and mixed over a silent bed.
- **A small index for the home screen.** `projects/index.json` keeps each project's last edit, name and tags. Sorting, counting and searching never open a project file.

## Getting started

### Requirements

- Flutter **3.47** or newer (Dart **3.13**)
- Android SDK with API **24+**, or Xcode for iOS
- Optional: `ffmpeg` and `ffprobe` on your `PATH` (for example `brew install ffmpeg`), to run the real-FFmpeg tests

### Run

```bash
git clone git@github.com:jasontuan84/mobile-vid.git
cd mobile-vid
flutter pub get
flutter run
```

> The chroma key preview uses a fragment shader through `ImageFilter.shader`, which needs the **Impeller** renderer. Impeller is the default on Android and iOS. Where it is not available, the app says so and exports are keyed anyway.

### Build

```bash
flutter build apk --release        # Android APK
flutter build appbundle --release  # Android App Bundle
flutter build ipa --release        # iOS
```

### Regenerate translations and icons

```bash
flutter gen-l10n                   # after editing lib/l10n/app_*.arb
dart run flutter_launcher_icons    # after changing docs/icon-app.png
```

## Project structure

```
lib/
├── app.dart, main.dart       App setup, theme, localization
├── core/                     Services, settings, theme, app info
├── data/                     ProjectStore: folders, JSON and the home index
├── domain/                   Pure Dart model and logic
│   ├── project.dart          Project, Track, Clip
│   ├── timeline_ops.dart     Split, trim, move, snap, transitions
│   ├── chroma_key.dart       Key math shared with the shader and FFmpeg
│   ├── color_effect.dart     Filter matrices
│   └── tags.dart             Tags and accent-insensitive search
├── media/                    FFmpeg export, clip export, import, stems
├── features/
│   ├── home/                 Project grid, filter panel, project actions
│   ├── editor/               Editor page, timeline, preview, sheets
│   └── settings/             Settings and About
└── l10n/                     English and Vietnamese strings
shaders/chroma_key.frag       GPU chroma key for the live preview
test/                         Unit, widget and real-FFmpeg tests
```

## Dependencies

### Runtime

| Package | Version | Used for |
|---|---|---|
| [`ffmpeg_kit_flutter_new_full`](https://pub.dev/packages/ffmpeg_kit_flutter_new_full) | ^3.0.0 | Rendering exports, thumbnails, waveforms and audio extraction |
| [`video_player`](https://pub.dev/packages/video_player) | ^2.14.1 | Video playback in the preview |
| [`audioplayers`](https://pub.dev/packages/audioplayers) | ^6.8.1 | Audio playback in the preview |
| [`file_picker`](https://pub.dev/packages/file_picker) | ^13.6.1 | Importing media; saving sounds to a folder |
| [`gal`](https://pub.dev/packages/gal) | ^3.0.1 | Saving photos and videos to the gallery |
| [`share_plus`](https://pub.dev/packages/share_plus) | ^13.3.1 | Sharing exported videos |
| [`path_provider`](https://pub.dev/packages/path_provider) | ^2.1.6 | App storage folders |
| [`shared_preferences`](https://pub.dev/packages/shared_preferences) | ^2.5.6 | Settings (language, theme) |
| [`dynamic_color`](https://pub.dev/packages/dynamic_color) | ^2.1.0 | Material You colors from the wallpaper |
| [`material_ui`](https://pub.dev/packages/material_ui) | ^1.13.0 | Material widgets |
| [`cupertino_ui`](https://pub.dev/packages/cupertino_ui) | ^1.1.8 | Cupertino widgets |
| [`package_info_plus`](https://pub.dev/packages/package_info_plus) | ^10.2.2 | Version shown on the About page |
| [`url_launcher`](https://pub.dev/packages/url_launcher) | ^6.3.3 | Links on the About page |
| [`intl`](https://pub.dev/packages/intl) | any | Localized dates and numbers |
| `flutter_localizations` | SDK | Localization support |

### Development

| Package | Version | Used for |
|---|---|---|
| `flutter_test` | SDK | Unit and widget tests |
| [`flutter_lints`](https://pub.dev/packages/flutter_lints) | ^6.0.0 | Lint rules |
| [`flutter_launcher_icons`](https://pub.dev/packages/flutter_launcher_icons) | ^0.14.4 | App icons for Android and iOS |

## Testing

```bash
flutter analyze
flutter test
```

The suite covers:
- **Timeline and project logic:** edits, snapping, transforms, chroma key math, tags and search, zoom limits.
- **Storage and pages:** the project index and paging, the settings page, and renaming from the home page.
- **Real FFmpeg:** whole-project exports in every fit mode, transitions, keyed photos and videos, and single-clip exports.

The real-FFmpeg tests are skipped when `ffmpeg` is not installed.

## Author

<table>
<tr>
<td>

**Jason Tuan**

✉️ [jasontuan.dev@gmail.com](mailto:jasontuan.dev@gmail.com)<br />
🌐 [tuanquynh.com](https://tuanquynh.com)<br />
🐙 [github.com/jasontuan84](https://github.com/jasontuan84)

</td>
</tr>
</table>

<div align="center">
<sub>Made with Flutter and FFmpeg.</sub>
</div>
