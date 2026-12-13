# Changelog

All notable changes to MobileVID are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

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

[1.0.0]: https://github.com/jasontuan84/mobile-vid/releases/tag/1.0.0
