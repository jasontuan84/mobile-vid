# Changelog

All notable changes to MobileVID are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.4.0] - 2026-12-14

### Added

- **Online library:** Add media has a Library source to search, filter by tag, preview and download audio and video into the project, from https://mobilevid.tuanquynh.com by default. Another address can be set in Settings, Library address.

## [1.3.0] - 2026-12-14

### Added

- **Select many files in the browser:** long-press a tile to start selecting, then tap to add or remove files. The top bar shows how many are selected and their size, with Select all for every file of the current filter.
- **Act on the selection** from a bar along the bottom:
  - Copy, Move and Delete for good, for photos, videos and sounds. Copies never overwrite: a name already taken becomes "name (2)".
  - Extract audio and Extract frames, for the videos among the selected files, with a count of them on each button.
- **Frames from many videos at once:** find frames evenly spaced (4 to 48 per video) or at scene changes, then pick the ones to save from all videos on one screen, grouped by video.
- **Progress for long batches:** shows the file at work and a Stop button. A failed file does not stop the rest, and the summary lists what failed and why.
- **Copy, Move and Delete in the preview** of any file.

### Changed

- Sounds and videos in the preview no longer play on their own; tap play to start.
- On Android 11 and later, deleting and moving other apps' files asks through the system's own dialog.

### Fixed

- The frame picker no longer shows frames of the video picked before it.
- Video thumbnails in the browser are made again when a file is replaced under the same name.

## [1.2.0] - 2026-12-13

### Added

- **Effects channel:** a new "Effects" tool adds an effect clip that changes every channel below it for as long as it lasts. Trim, move, split and duplicate it like any clip, set its intensity, or hide its channel.
- **30 effects in four groups**, picked from tabs:
  - Retro: Old film, B&W film, 8mm, VHS, Retro TV, Noir, Instant photo.
  - Glitch: RGB split, Glitch, Shake, Earthquake, Pixelate, 8-bit.
  - Stylize: Invert, Pop art, Mirror, Mirror vertical, Kaleidoscope, Cyberpunk, Night vision, Disco, Strobe, Dreamy.
  - Particles & light: Snow, Rain, Fireflies, Bubbles, Hearts, Confetti, Light leak.
- **20 more filters**, 30 in all: Bright, Moody, Matte, Teal & Orange, Golden, Rose, Lavender, Mint, Ocean, Sunset, Forest, Desert, Frost, Silver, Sepia, Cross, Retro 80s, Pastel, Punch and Analog.
- **20 more transitions**, 30 in all: wipes right, up and down, slide down, soft wipes in four directions, Iris, Box, Spot, Clock, Diagonal, Blinds, Bars, Open, Split, Squeeze, Pinch and Gray fade. The transition picker now scrolls.

### Fixed

- Exported videos now show filter colors as the preview does; bright filters no longer lose their highlights.
- Every transition in the preview now matches the exported video frame for frame.
- Effects export on Android: they use only filters the app's FFmpeg build includes.

## [1.1.0] - 2026-12-13

### Added

- **Media file browser (Android):** a folder button on the home screen opens a file manager for photos, videos and sounds.
  - Opens in the folder browsed last, or in Download when that folder is gone.
  - A path bar to go up, a row of subfolders to go down, and a button to choose any folder.
  - Filters for all files, images, videos and audio, each with its count.
  - A three-column grid that loads as it scrolls, with video thumbnails made only for tiles on screen.
- **Preview with tools:** tap a file to preview it.
  - Sounds play over their waveform; tap or drag the wave to seek. Split vocal and music into two files.
  - Videos play with a scrubber. Extract their sound, or pick frames and save them as photos.
  - Sounds are saved to Music/MobileVID and photos to the MobileVID album.

### Fixed

- The export progress screen is centered instead of leaning to the left.
- Light mode now reaches every page: the editor, timeline, export, project settings, cover editor, frame picker and file browser no longer stay dark.

## [1.0.0] - 2026-12-13

The first release of MobileVID, a multi-track video editor for Android and iOS.

### Editing

- **Timeline:**
  - any number of video, photo, text and audio channels, stacked like layers;
  - hide, mute and reorder channels from their labels;
  - a centered playhead, snapping to clip edges and the playhead, and trim handles;
  - zoom with a pinch or the − / fit / + buttons, down to single frames.
- **Clips:**
  - split, duplicate and delete;
  - speed from 0.25× to 4×, volume, and fade in and out;
  - transitions: fade, wipe, blur and circle.
- **Free transform:** move, scale, rotate, stretch and flip photos and videos on the preview.
- **Chroma key:**
  - green and blue screens keyed live on the GPU;
  - the key color found automatically, or picked with an eyedropper;
  - strength, soft edge and spill removal, and a matte view.
- **Filters:** 10 color filters (Vivid, Warm, Cool, Mono, Noir, Vintage, Film, Fade, Cinematic and Dreamy), each with a strength slider.
- **Text:** text clips with their own size, color and backdrop.
- **Audio:**
  - extract a video's sound to its own channel;
  - split a song into vocals and music;
  - pick photos from a video's frames.
- **Undo and redo:** every edit, including a whole sheet or drag, undoes as one step.

### Cover

- **Cover channel:** the first row of the timeline, above the channels that play in time.
- **Cover editor:**
  - pick a frame of the project, or use a photo and move and zoom it;
  - add a styled title and a color filter;
  - a safe zone shows where TikTok and Reels put their buttons and captions.
- **On export:**
  - the cover can be the video's first frame, which most platforms take as the default cover;
  - it can also be stored in the MP4 as its picture;
  - it can be saved to the gallery as a JPEG.
- **Home screen:** a project with a cover shows it on its card.

### Projects

- **Settings:**
  - six aspect ratios: 9:16, 16:9, 1:1, 4:5, 4:3 and 21:9;
  - fit, fill or blurred-backdrop fit modes;
  - 24, 30 or 60 fps, and audio from 96 to 320 kbps.
- **Saving:** every project saves itself while you edit.
- **Home screen:**
  - 9:16 cards showing each project's length and ratio, loaded a page at a time;
  - tags on projects;
  - a side panel to search by name or tag, accents ignored.

### Export

- **Whole project:** MP4 (H.264 and AAC) in 720p or 1080p. The hardware encoder is tried first, then software. Save to the gallery or share.
- **Single clip:**
  - video as MP4;
  - photo as JPG, or as PNG with transparency when keyed;
  - sound as M4A, saved to a folder you choose.

### Other

- English and Vietnamese.
- Light and dark themes, with Material You colors.

[Unreleased]: https://github.com/jasontuan84/mobile-vid/compare/1.4.0...HEAD
[1.4.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.4.0
[1.3.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.3.0
[1.2.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.2.0
[1.1.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.1.0
[1.0.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.0.0
