// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'MobileVID';

  @override
  String get homeWelcome => 'Welcome to MobileVID';

  @override
  String get homeHint => 'Open Settings to change the language or theme.';

  @override
  String get settings => 'Settings';

  @override
  String get sectionGeneral => 'General';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionInformation => 'Information';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystemDescription => 'Follow the device setting';

  @override
  String get dynamicColor => 'Dynamic color';

  @override
  String get dynamicColorDescription => 'Use colors from your wallpaper';

  @override
  String get about => 'About';

  @override
  String get aboutSubtitle => 'Version, author and licenses';

  @override
  String get appDescription =>
      'A video editor for phones: cut, mix, add text, filters and transitions, then export in 720p or 1080p.';

  @override
  String version(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get author => 'Author';

  @override
  String get email => 'Email';

  @override
  String get website => 'Website';

  @override
  String get licenses => 'Open source licenses';

  @override
  String copyright(String year, String author) {
    return '© $year $author. All rights reserved.';
  }

  @override
  String get linkOpenFailed => 'Could not open the link';

  @override
  String get newProject => 'New Project';

  @override
  String get newProjectSubtitle => 'Start with a blank project';

  @override
  String projectsCount(int count) {
    return 'Projects · $count';
  }

  @override
  String get noProjects => 'No projects yet';

  @override
  String get noProjectsHint =>
      'Tap New Project and pick videos or photos to start editing.';

  @override
  String get editedJustNow => 'Edited just now';

  @override
  String editedMinutes(int n) {
    return 'Edited $n min ago';
  }

  @override
  String editedHours(int n) {
    return 'Edited ${n}h ago';
  }

  @override
  String editedDays(int n) {
    return 'Edited ${n}d ago';
  }

  @override
  String get rename => 'Rename';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get done => 'Done';

  @override
  String deleteProjectTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get deleteProjectBody =>
      'The project and its imported media are removed from this device. This cannot be undone.';

  @override
  String copyName(String name) {
    return '$name copy';
  }

  @override
  String get projectName => 'Name';

  @override
  String get untitledProject => 'Untitled project';

  @override
  String get importing => 'Importing media…';

  @override
  String get importFailed => 'Some files could not be imported';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String get export => 'Export';

  @override
  String get projectSettings => 'Project settings';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get jumpStart => 'Jump to start';

  @override
  String get jumpEnd => 'Jump to end';

  @override
  String get addChannel => 'Add channel';

  @override
  String get channelVideo => 'Video';

  @override
  String get channelImage => 'Photo';

  @override
  String get channelAudio => 'Audio';

  @override
  String get channelText => 'Text';

  @override
  String get channelEffect => 'Effect';

  @override
  String get toolVisualEffects => 'Effects';

  @override
  String get visualEffects => 'Effects';

  @override
  String get effectOldFilm => 'Old film';

  @override
  String get effectBwFilm => 'B&W film';

  @override
  String get effectFilm8mm => '8mm';

  @override
  String get effectVhs => 'VHS';

  @override
  String get effectRetroTv => 'Retro TV';

  @override
  String get effectNoir => 'Noir';

  @override
  String get effectInstant => 'Instant photo';

  @override
  String get effectRgbSplit => 'RGB split';

  @override
  String get effectGlitch => 'Glitch';

  @override
  String get effectShake => 'Shake';

  @override
  String get effectEarthquake => 'Earthquake';

  @override
  String get effectPixelate => 'Pixelate';

  @override
  String get effectEightBit => '8-bit';

  @override
  String get effectInvert => 'Invert';

  @override
  String get effectPopArt => 'Pop art';

  @override
  String get effectMirror => 'Mirror';

  @override
  String get effectMirrorVertical => 'Mirror vertical';

  @override
  String get effectKaleidoscope => 'Kaleidoscope';

  @override
  String get effectCyberpunk => 'Cyberpunk';

  @override
  String get effectNightVision => 'Night vision';

  @override
  String get effectDisco => 'Disco';

  @override
  String get effectStrobe => 'Strobe';

  @override
  String get effectDreamy => 'Dreamy';

  @override
  String get effectSnow => 'Snow';

  @override
  String get effectRain => 'Rain';

  @override
  String get effectFireflies => 'Fireflies';

  @override
  String get effectBubbles => 'Bubbles';

  @override
  String get effectHearts => 'Hearts';

  @override
  String get effectConfetti => 'Confetti';

  @override
  String get effectLightLeak => 'Light leak';

  @override
  String get effectCategoryRetro => 'Retro';

  @override
  String get effectCategoryGlitch => 'Glitch';

  @override
  String get effectCategoryStylize => 'Stylize';

  @override
  String get effectCategoryParticles => 'Particles & light';

  @override
  String get showChannel => 'Show channel';

  @override
  String get hideChannel => 'Hide channel';

  @override
  String get muteChannel => 'Mute channel';

  @override
  String get unmuteChannel => 'Unmute channel';

  @override
  String get deleteChannel => 'Delete channel';

  @override
  String get toolMedia => 'Media';

  @override
  String get toolAudio => 'Audio';

  @override
  String get toolText => 'Text';

  @override
  String get toolEffects => 'Filter';

  @override
  String get toolRatio => 'Ratio';

  @override
  String get toolSplit => 'Split';

  @override
  String get toolVolume => 'Volume';

  @override
  String get toolSpeed => 'Speed';

  @override
  String get toolExtract => 'Extract';

  @override
  String get toolMute => 'Mute';

  @override
  String get toolUnmute => 'Unmute';

  @override
  String get toolEditText => 'Edit';

  @override
  String get addToProject => 'Add to project';

  @override
  String get addVideo => 'Video';

  @override
  String get addVideoHint => 'From gallery';

  @override
  String get addPhoto => 'Photo';

  @override
  String get addPhotoHint => '3s each, adjustable';

  @override
  String get addAudio => 'Audio file';

  @override
  String get addAudioHint => 'Music, sound effects';

  @override
  String get addText => 'Text';

  @override
  String get addTextHint => 'Title, caption';

  @override
  String get addExtract => 'Extract audio';

  @override
  String get addExtractHint => 'Sound from a video';

  @override
  String get supportedAudio => 'Supported audio';

  @override
  String get addedAtPlayhead =>
      'Added at the playhead. If the channel is busy there, a new channel of that type is created.';

  @override
  String get defaultText => 'Your text';

  @override
  String get effects => 'Filter';

  @override
  String get effectsNeedClip => 'Select a photo or video clip to add a filter.';

  @override
  String get intensity => 'Intensity';

  @override
  String get holdToCompare => 'Hold to compare';

  @override
  String get transition => 'Transition';

  @override
  String get noTransition => 'None';

  @override
  String get duration => 'Duration';

  @override
  String get applyToAll => 'Apply to all transitions';

  @override
  String get volume => 'Volume';

  @override
  String get fadeIn => 'Fade in';

  @override
  String get fadeOut => 'Fade out';

  @override
  String get speed => 'Speed';

  @override
  String get text => 'Text';

  @override
  String get textSize => 'Size';

  @override
  String get textColor => 'Color';

  @override
  String get textBackground => 'Background';

  @override
  String get textDragHint => 'Drag the text on the preview to move it.';

  @override
  String get extracting => 'Extracting audio…';

  @override
  String get noAudioInVideo => 'This video has no sound';

  @override
  String get splitUnavailable =>
      'Move the playhead inside the clip to split it';

  @override
  String get deleteClipTitle => 'Delete this clip?';

  @override
  String get deleteClipBody =>
      'The clip is removed from the timeline. You can undo this.';

  @override
  String get clipDeleted => 'Clip deleted';

  @override
  String get aspectRatio => 'Aspect ratio';

  @override
  String get whenMediaDoesntMatch => 'When media doesn\'t match';

  @override
  String get fitFit => 'Fit';

  @override
  String get fitFill => 'Fill';

  @override
  String get fitBlur => 'Blur fill';

  @override
  String get audioBitrate => 'Audio bitrate';

  @override
  String get audioBitrateHint =>
      'kbps · higher sounds better and makes a bigger file. 192 suits music.';

  @override
  String get frameRate => 'Frame rate';

  @override
  String get resolution => 'Resolution';

  @override
  String estimatedSize(String size) {
    return '≈ $size';
  }

  @override
  String get exportVideo => 'Export video';

  @override
  String exportingAt(String label) {
    return 'Exporting $label…';
  }

  @override
  String get exportKeepOpen => 'Keep the app open until the export finishes.';

  @override
  String get exportDone => 'Your video is ready';

  @override
  String get saveToGallery => 'Save to gallery';

  @override
  String get share => 'Share';

  @override
  String get savedToGallery => 'Saved to gallery';

  @override
  String get exportFailed => 'Export failed';

  @override
  String get exportEmpty => 'Add a clip before exporting';

  @override
  String get tryAgain => 'Try again';

  @override
  String get emptyTimeline => 'Tap Media to add videos, photos or music.';

  @override
  String get missingMedia => 'Media file missing';

  @override
  String get toolSeparate => 'Separate';

  @override
  String get separateTitle => 'Separate vocals & music';

  @override
  String get separateHint =>
      'Works best on stereo songs with the singer mixed in the center. The original clip is muted, not removed.';

  @override
  String get stemVocals => 'Vocals only';

  @override
  String get stemVocalsHint => 'Keep the voice, drop the band';

  @override
  String get stemMusic => 'Music only';

  @override
  String get stemMusicHint => 'Karaoke: drop the lead vocal';

  @override
  String get stemBoth => 'Both';

  @override
  String get stemBothHint => 'Vocals and music on two channels';

  @override
  String get separating => 'Separating vocals…';

  @override
  String get notStereo =>
      'This sound is mono, so the vocals can\'t be told apart from the music.';

  @override
  String get separateFailed => 'Couldn\'t separate this sound';

  @override
  String get addFrames => 'Frames';

  @override
  String get addFramesHint => 'Photos from a video\'s frames';

  @override
  String get pickFrames => 'Pick frames';

  @override
  String get addThisFrame => 'Add this frame';

  @override
  String get framesHint =>
      'Tap frames to select them. Scrub the preview to pick an exact moment.';

  @override
  String importFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return 'Add $_temp0';
  }

  @override
  String get loadingFrames => 'Reading frames…';

  @override
  String get moveChannelUp => 'Move up';

  @override
  String get moveChannelDown => 'Move down';

  @override
  String get toolTransform => 'Transform';

  @override
  String get transformReset => 'Reset';

  @override
  String get transformRotate => 'Rotate 90°';

  @override
  String get flipHorizontal => 'Flip H';

  @override
  String get flipVertical => 'Flip V';

  @override
  String get toolChromaKey => 'Chroma key';

  @override
  String get chromaKey => 'Chroma key';

  @override
  String get keyGreen => 'Green';

  @override
  String get keyBlue => 'Blue';

  @override
  String get pickColor => 'Pick';

  @override
  String get keyStrength => 'Strength';

  @override
  String get keySoftness => 'Soft edge';

  @override
  String get keyDespill => 'Remove spill';

  @override
  String get showMask => 'Matte';

  @override
  String get keyBottomHint =>
      'Cleared parts show black here. Put this clip above another channel to see a new background.';

  @override
  String get keyNoPreview =>
      'This device can\'t preview the key. The exported video still has it.';

  @override
  String get pickHint => 'Touch and drag onto the backdrop';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get zoomFit => 'Fit project';

  @override
  String zoomTick(String span) {
    return '1 tick = $span';
  }

  @override
  String spanFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count frames',
      one: '1 frame',
    );
    return '$_temp0';
  }

  @override
  String spanSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String spanMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get tags => 'Tags';

  @override
  String get addTag => 'Add tag';

  @override
  String get tagHint => 'Type a tag, then Enter';

  @override
  String get usedTags => 'Used in other projects';

  @override
  String tagsFull(int count) {
    return 'Up to $count tags';
  }

  @override
  String removeTag(String tag) {
    return 'Remove #$tag';
  }

  @override
  String get searchProjects => 'Search by name or tag';

  @override
  String get noMatches => 'No projects match';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get toolExport => 'Export';

  @override
  String get exportClip => 'Export clip';

  @override
  String get exportAsVideo => 'Video';

  @override
  String get exportAsAudio => 'Audio only';

  @override
  String get applyEdits => 'Apply edits';

  @override
  String get applyEditsOn =>
      'The part in the project, with its speed, filter, chroma key and volume';

  @override
  String get applyEditsOff => 'The original file, whole';

  @override
  String get exportPngTransparent => 'PNG with a transparent background';

  @override
  String get audioSaveHint =>
      'The gallery takes no sound: pick a folder to save it in.';

  @override
  String get savedFile => 'Saved';

  @override
  String get filterProjects => 'Filter';

  @override
  String get clearFilters => 'Clear all';

  @override
  String showProjects(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count projects',
      one: 'Show 1 project',
      zero: 'No projects',
    );
    return '$_temp0';
  }

  @override
  String get cover => 'Cover';

  @override
  String get coverAdd => 'Add a cover';

  @override
  String get coverAddHint => 'Shown before the video plays';

  @override
  String coverFromFrameAt(String time) {
    return 'Frame at $time';
  }

  @override
  String get coverFromVideo => 'From video';

  @override
  String get coverFromPhoto => 'From photo';

  @override
  String get coverPicture => 'Picture';

  @override
  String get coverTitle => 'Title';

  @override
  String get coverTitlePlaceholder => 'Add a title';

  @override
  String get coverFrameHint => 'Slide along the frames to pick the best one.';

  @override
  String get coverPhotoHint => 'Drag to move the photo, pinch to zoom.';

  @override
  String get coverTitleHint => 'Drag the title to move it.';

  @override
  String get coverZoom => 'Zoom';

  @override
  String get coverChangePhoto => 'Change';

  @override
  String get coverSafeZone => 'Safe zone';

  @override
  String get coverSafeZoneHint =>
      'Areas TikTok and Reels cover with buttons and captions';

  @override
  String get coverSaveImage => 'Save cover to gallery';

  @override
  String get coverSaved => 'Cover saved to the gallery';

  @override
  String get coverSaveFailed => 'Couldn\'t save the cover';

  @override
  String get coverRemove => 'Remove cover';

  @override
  String get coverDiscardTitle => 'Discard changes?';

  @override
  String get coverDiscardBody => 'Your changes to the cover will be lost.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discard => 'Discard';

  @override
  String get close => 'Close';

  @override
  String get more => 'More';

  @override
  String get coverNoneHint =>
      'No cover yet. Add one in the Cover channel at the top of the timeline.';

  @override
  String get coverFirstFrame => 'Cover as first frame';

  @override
  String get coverFirstFrameHint =>
      'Platforms that use the first frame show your cover';

  @override
  String get coverEmbed => 'Store cover in the file';

  @override
  String get coverEmbedHint => 'Shown by file managers and some players';

  @override
  String get browseFiles => 'Browse files';

  @override
  String get browserTitle => 'Media files';

  @override
  String get browserAll => 'All';

  @override
  String get browserImages => 'Images';

  @override
  String get browserVideos => 'Videos';

  @override
  String get browserAudio => 'Audio';

  @override
  String get browserChooseFolder => 'Choose folder';

  @override
  String get browserStorageRoot => 'Internal storage';

  @override
  String get browserEmpty => 'No photos, videos or sounds in this folder';

  @override
  String get browserEmptyHint =>
      'Open a subfolder above, or choose another folder.';

  @override
  String get browserEmptyFilter => 'Nothing of this kind in this folder';

  @override
  String get browserUnreadable => 'This folder can\'t be read';

  @override
  String get browserAccessTitle => 'Let MobileVID see your media';

  @override
  String get browserAccessHint =>
      'To list the photos, videos and sounds in your folders, MobileVID needs access to them. Nothing leaves your phone.';

  @override
  String get browserAllowAccess => 'Allow access';

  @override
  String get browserOpenSettings => 'Open settings';

  @override
  String get browserAccessBlocked =>
      'Access was turned off. Allow Photos, videos and Music in the app\'s settings.';

  @override
  String browserFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
      zero: 'No files',
    );
    return '$_temp0';
  }

  @override
  String get splitVocalMusic => 'Split vocal & music';

  @override
  String get splitVocalMusicHint => 'Two files: the voice and the band';

  @override
  String get extractAudio => 'Extract audio';

  @override
  String get extractAudioHint => 'The sound of this video as M4A';

  @override
  String get extractKeyframes => 'Extract frames';

  @override
  String get extractKeyframesHint => 'Pick stills and save them as photos';

  @override
  String saveFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return 'Save $_temp0';
  }

  @override
  String get savingFrames => 'Saving photos…';

  @override
  String get savedToMusic => 'Saved to Music/MobileVID';

  @override
  String get savedStemsToMusic => 'Vocals and music saved to Music/MobileVID';

  @override
  String savedPhotosToGallery(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos saved',
      one: '1 photo saved',
    );
    return '$_temp0 to the MobileVID album';
  }

  @override
  String get extractFailed => 'Couldn\'t extract the audio';

  @override
  String get noSoundInVideo => 'This video has no sound';

  @override
  String get previewUnavailable => 'Can\'t play this file';

  @override
  String selectionTitle(int count, String size) {
    return '$count selected · $size';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String get exitSelection => 'Cancel selection';

  @override
  String get copyTo => 'Copy';

  @override
  String get copyToHint => 'Copy to a folder';

  @override
  String get moveTo => 'Move';

  @override
  String get moveToHint => 'Move to a folder';

  @override
  String get deleteShort => 'Delete';

  @override
  String get deleteForeverHint => 'Delete for good';

  @override
  String get extractAudioShort => 'Audio';

  @override
  String get extractFramesShort => 'Frames';

  @override
  String videosOnlyHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'For the $count selected videos',
      one: 'For the 1 selected video',
      zero: 'Select a video first',
    );
    return '$_temp0';
  }

  @override
  String videosOnlyOf(int videos, int total) {
    return 'Only videos: $videos of $total files';
  }

  @override
  String deleteFilesTitle(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count files ($size) for good?',
      one: 'Delete 1 file ($size) for good?',
    );
    return '$_temp0';
  }

  @override
  String get deleteFilesBody =>
      'This can\'t be undone. Files don\'t go to a trash.';

  @override
  String get deleteForever => 'Delete for good';

  @override
  String get copyingFiles => 'Copying';

  @override
  String get movingFiles => 'Moving';

  @override
  String get deletingFiles => 'Deleting';

  @override
  String get extractingAudio => 'Extracting audio';

  @override
  String get savingPhotos => 'Saving photos';

  @override
  String get batchStop => 'Stop';

  @override
  String get batchStopping => 'Stopping after this file…';

  @override
  String copiedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files copied',
      one: '1 file copied',
    );
    return '$_temp0';
  }

  @override
  String movedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files moved',
      one: '1 file moved',
    );
    return '$_temp0';
  }

  @override
  String deletedFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files deleted',
      one: '1 file deleted',
    );
    return '$_temp0';
  }

  @override
  String savedAudioFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sounds saved',
      one: '1 sound saved',
    );
    return '$_temp0 to Music/MobileVID';
  }

  @override
  String batchFailed(int count) {
    return '$count failed';
  }

  @override
  String get batchStopped => 'Stopped';

  @override
  String get batchDetails => 'Details';

  @override
  String get batchErrorsTitle => 'Not done';

  @override
  String get openFolder => 'Open';

  @override
  String get fileOpFailed => 'Couldn\'t do this';

  @override
  String framesFromVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Frames from $count videos',
      one: 'Frames from 1 video',
    );
    return '$_temp0';
  }

  @override
  String get framesEvenly => 'Evenly spaced';

  @override
  String get framesScenes => 'Scene changes';

  @override
  String framesPerVideo(int count) {
    return '$count frames per video';
  }

  @override
  String framesEstimate(int count) {
    return 'About $count photos to choose from';
  }

  @override
  String get framesScenesHint =>
      'Finds where the shot changes, up to 48 per video. Long videos take longer.';

  @override
  String get continueAction => 'Continue';

  @override
  String framesSelectedOf(int selected, int total) {
    return '$selected of $total selected';
  }

  @override
  String findingFrames(int done, int total) {
    return 'Getting frames: video $done of $total…';
  }

  @override
  String get noFramesFound => 'No frames could be read from this video';

  @override
  String get moveKeptOriginal => 'Copied; the original could not be removed';

  @override
  String get libraryTitle => 'Online library';

  @override
  String get libraryHint => 'Videos and sounds ready to download';

  @override
  String get librarySearch => 'Search by name or tag';

  @override
  String get librarySortNewest => 'Newest';

  @override
  String get librarySortPopular => 'Most downloaded';

  @override
  String get librarySortTitle => 'By name';

  @override
  String get librarySortDuration => 'Shortest';

  @override
  String get librarySort => 'Sort';

  @override
  String get libraryEmpty => 'Nothing here yet';

  @override
  String get libraryNoMatch => 'Nothing matches';

  @override
  String get libraryNoMatchHint => 'Try other words or fewer tags.';

  @override
  String get libraryOffline => 'Can\'t reach the library';

  @override
  String get libraryOfflineHint =>
      'Check your connection, or the library address in Settings.';

  @override
  String get libraryRetry => 'Try again';

  @override
  String libraryDownloadAdd(String size) {
    return 'Download and add · $size';
  }

  @override
  String get libraryAdd => 'Add to project';

  @override
  String get libraryDownloaded => 'Downloaded';

  @override
  String libraryDownloading(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get libraryDownloadFailed => 'Download failed. Try again.';

  @override
  String libraryDownloads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads',
      one: '1 download',
    );
    return '$_temp0';
  }

  @override
  String libraryResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get libraryAddress => 'Library address';

  @override
  String libraryAddressHint(String url) {
    return 'Leave empty for the default: $url';
  }

  @override
  String get libraryCheck => 'Check';

  @override
  String get libraryReachable => 'Connected';

  @override
  String get libraryUnreachable => 'Can\'t connect';

  @override
  String get librarySave => 'Save';
}
