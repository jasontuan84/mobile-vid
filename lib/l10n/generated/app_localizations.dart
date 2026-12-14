import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'MobileVID'**
  String get appTitle;

  /// No description provided for @homeWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to MobileVID'**
  String get homeWelcome;

  /// No description provided for @homeHint.
  ///
  /// In en, this message translates to:
  /// **'Open Settings to change the language or theme.'**
  String get homeHint;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @sectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get sectionGeneral;

  /// No description provided for @sectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get sectionAppearance;

  /// No description provided for @sectionInformation.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get sectionInformation;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystemDescription.
  ///
  /// In en, this message translates to:
  /// **'Follow the device setting'**
  String get themeSystemDescription;

  /// No description provided for @dynamicColor.
  ///
  /// In en, this message translates to:
  /// **'Dynamic color'**
  String get dynamicColor;

  /// No description provided for @dynamicColorDescription.
  ///
  /// In en, this message translates to:
  /// **'Use colors from your wallpaper'**
  String get dynamicColorDescription;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version, author and licenses'**
  String get aboutSubtitle;

  /// No description provided for @appDescription.
  ///
  /// In en, this message translates to:
  /// **'A video editor for phones: cut, mix, add text, filters and transitions, then export in 720p or 1080p.'**
  String get appDescription;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String version(String version, String build);

  /// No description provided for @author.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get author;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get licenses;

  /// No description provided for @copyright.
  ///
  /// In en, this message translates to:
  /// **'© {year} {author}. All rights reserved.'**
  String copyright(String year, String author);

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get linkOpenFailed;

  /// No description provided for @newProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get newProject;

  /// No description provided for @newProjectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start with a blank project'**
  String get newProjectSubtitle;

  /// No description provided for @projectsCount.
  ///
  /// In en, this message translates to:
  /// **'Projects · {count}'**
  String projectsCount(int count);

  /// No description provided for @noProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects yet'**
  String get noProjects;

  /// No description provided for @noProjectsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap New Project and pick videos or photos to start editing.'**
  String get noProjectsHint;

  /// No description provided for @editedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Edited just now'**
  String get editedJustNow;

  /// No description provided for @editedMinutes.
  ///
  /// In en, this message translates to:
  /// **'Edited {n} min ago'**
  String editedMinutes(int n);

  /// No description provided for @editedHours.
  ///
  /// In en, this message translates to:
  /// **'Edited {n}h ago'**
  String editedHours(int n);

  /// No description provided for @editedDays.
  ///
  /// In en, this message translates to:
  /// **'Edited {n}d ago'**
  String editedDays(int n);

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @deleteProjectTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteProjectTitle(String name);

  /// No description provided for @deleteProjectBody.
  ///
  /// In en, this message translates to:
  /// **'The project and its imported media are removed from this device. This cannot be undone.'**
  String get deleteProjectBody;

  /// No description provided for @copyName.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String copyName(String name);

  /// No description provided for @projectName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get projectName;

  /// No description provided for @untitledProject.
  ///
  /// In en, this message translates to:
  /// **'Untitled project'**
  String get untitledProject;

  /// No description provided for @importing.
  ///
  /// In en, this message translates to:
  /// **'Importing media…'**
  String get importing;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Some files could not be imported'**
  String get importFailed;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @redo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redo;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @projectSettings.
  ///
  /// In en, this message translates to:
  /// **'Project settings'**
  String get projectSettings;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @jumpStart.
  ///
  /// In en, this message translates to:
  /// **'Jump to start'**
  String get jumpStart;

  /// No description provided for @jumpEnd.
  ///
  /// In en, this message translates to:
  /// **'Jump to end'**
  String get jumpEnd;

  /// No description provided for @addChannel.
  ///
  /// In en, this message translates to:
  /// **'Add channel'**
  String get addChannel;

  /// No description provided for @channelVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get channelVideo;

  /// No description provided for @channelImage.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get channelImage;

  /// No description provided for @channelAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get channelAudio;

  /// No description provided for @channelText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get channelText;

  /// No description provided for @channelEffect.
  ///
  /// In en, this message translates to:
  /// **'Effect'**
  String get channelEffect;

  /// No description provided for @toolVisualEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get toolVisualEffects;

  /// No description provided for @visualEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get visualEffects;

  /// No description provided for @effectOldFilm.
  ///
  /// In en, this message translates to:
  /// **'Old film'**
  String get effectOldFilm;

  /// No description provided for @effectBwFilm.
  ///
  /// In en, this message translates to:
  /// **'B&W film'**
  String get effectBwFilm;

  /// No description provided for @effectFilm8mm.
  ///
  /// In en, this message translates to:
  /// **'8mm'**
  String get effectFilm8mm;

  /// No description provided for @effectVhs.
  ///
  /// In en, this message translates to:
  /// **'VHS'**
  String get effectVhs;

  /// No description provided for @effectRetroTv.
  ///
  /// In en, this message translates to:
  /// **'Retro TV'**
  String get effectRetroTv;

  /// No description provided for @effectNoir.
  ///
  /// In en, this message translates to:
  /// **'Noir'**
  String get effectNoir;

  /// No description provided for @effectInstant.
  ///
  /// In en, this message translates to:
  /// **'Instant photo'**
  String get effectInstant;

  /// No description provided for @effectRgbSplit.
  ///
  /// In en, this message translates to:
  /// **'RGB split'**
  String get effectRgbSplit;

  /// No description provided for @effectGlitch.
  ///
  /// In en, this message translates to:
  /// **'Glitch'**
  String get effectGlitch;

  /// No description provided for @effectShake.
  ///
  /// In en, this message translates to:
  /// **'Shake'**
  String get effectShake;

  /// No description provided for @effectEarthquake.
  ///
  /// In en, this message translates to:
  /// **'Earthquake'**
  String get effectEarthquake;

  /// No description provided for @effectPixelate.
  ///
  /// In en, this message translates to:
  /// **'Pixelate'**
  String get effectPixelate;

  /// No description provided for @effectEightBit.
  ///
  /// In en, this message translates to:
  /// **'8-bit'**
  String get effectEightBit;

  /// No description provided for @effectInvert.
  ///
  /// In en, this message translates to:
  /// **'Invert'**
  String get effectInvert;

  /// No description provided for @effectPopArt.
  ///
  /// In en, this message translates to:
  /// **'Pop art'**
  String get effectPopArt;

  /// No description provided for @effectMirror.
  ///
  /// In en, this message translates to:
  /// **'Mirror'**
  String get effectMirror;

  /// No description provided for @effectMirrorVertical.
  ///
  /// In en, this message translates to:
  /// **'Mirror vertical'**
  String get effectMirrorVertical;

  /// No description provided for @effectKaleidoscope.
  ///
  /// In en, this message translates to:
  /// **'Kaleidoscope'**
  String get effectKaleidoscope;

  /// No description provided for @effectCyberpunk.
  ///
  /// In en, this message translates to:
  /// **'Cyberpunk'**
  String get effectCyberpunk;

  /// No description provided for @effectNightVision.
  ///
  /// In en, this message translates to:
  /// **'Night vision'**
  String get effectNightVision;

  /// No description provided for @effectDisco.
  ///
  /// In en, this message translates to:
  /// **'Disco'**
  String get effectDisco;

  /// No description provided for @effectStrobe.
  ///
  /// In en, this message translates to:
  /// **'Strobe'**
  String get effectStrobe;

  /// No description provided for @effectDreamy.
  ///
  /// In en, this message translates to:
  /// **'Dreamy'**
  String get effectDreamy;

  /// No description provided for @effectSnow.
  ///
  /// In en, this message translates to:
  /// **'Snow'**
  String get effectSnow;

  /// No description provided for @effectRain.
  ///
  /// In en, this message translates to:
  /// **'Rain'**
  String get effectRain;

  /// No description provided for @effectFireflies.
  ///
  /// In en, this message translates to:
  /// **'Fireflies'**
  String get effectFireflies;

  /// No description provided for @effectBubbles.
  ///
  /// In en, this message translates to:
  /// **'Bubbles'**
  String get effectBubbles;

  /// No description provided for @effectHearts.
  ///
  /// In en, this message translates to:
  /// **'Hearts'**
  String get effectHearts;

  /// No description provided for @effectConfetti.
  ///
  /// In en, this message translates to:
  /// **'Confetti'**
  String get effectConfetti;

  /// No description provided for @effectLightLeak.
  ///
  /// In en, this message translates to:
  /// **'Light leak'**
  String get effectLightLeak;

  /// No description provided for @effectCategoryRetro.
  ///
  /// In en, this message translates to:
  /// **'Retro'**
  String get effectCategoryRetro;

  /// No description provided for @effectCategoryGlitch.
  ///
  /// In en, this message translates to:
  /// **'Glitch'**
  String get effectCategoryGlitch;

  /// No description provided for @effectCategoryStylize.
  ///
  /// In en, this message translates to:
  /// **'Stylize'**
  String get effectCategoryStylize;

  /// No description provided for @effectCategoryParticles.
  ///
  /// In en, this message translates to:
  /// **'Particles & light'**
  String get effectCategoryParticles;

  /// No description provided for @showChannel.
  ///
  /// In en, this message translates to:
  /// **'Show channel'**
  String get showChannel;

  /// No description provided for @hideChannel.
  ///
  /// In en, this message translates to:
  /// **'Hide channel'**
  String get hideChannel;

  /// No description provided for @muteChannel.
  ///
  /// In en, this message translates to:
  /// **'Mute channel'**
  String get muteChannel;

  /// No description provided for @unmuteChannel.
  ///
  /// In en, this message translates to:
  /// **'Unmute channel'**
  String get unmuteChannel;

  /// No description provided for @deleteChannel.
  ///
  /// In en, this message translates to:
  /// **'Delete channel'**
  String get deleteChannel;

  /// No description provided for @toolMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get toolMedia;

  /// No description provided for @toolAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get toolAudio;

  /// No description provided for @toolText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get toolText;

  /// No description provided for @toolEffects.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get toolEffects;

  /// No description provided for @toolRatio.
  ///
  /// In en, this message translates to:
  /// **'Ratio'**
  String get toolRatio;

  /// No description provided for @toolSplit.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get toolSplit;

  /// No description provided for @toolVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get toolVolume;

  /// No description provided for @toolSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get toolSpeed;

  /// No description provided for @toolExtract.
  ///
  /// In en, this message translates to:
  /// **'Extract'**
  String get toolExtract;

  /// No description provided for @toolMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get toolMute;

  /// No description provided for @toolUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get toolUnmute;

  /// No description provided for @toolEditText.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get toolEditText;

  /// No description provided for @addToProject.
  ///
  /// In en, this message translates to:
  /// **'Add to project'**
  String get addToProject;

  /// No description provided for @addVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get addVideo;

  /// No description provided for @addVideoHint.
  ///
  /// In en, this message translates to:
  /// **'From gallery'**
  String get addVideoHint;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get addPhoto;

  /// No description provided for @addPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'3s each, adjustable'**
  String get addPhotoHint;

  /// No description provided for @addAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio file'**
  String get addAudio;

  /// No description provided for @addAudioHint.
  ///
  /// In en, this message translates to:
  /// **'Music, sound effects'**
  String get addAudioHint;

  /// No description provided for @addText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get addText;

  /// No description provided for @addTextHint.
  ///
  /// In en, this message translates to:
  /// **'Title, caption'**
  String get addTextHint;

  /// No description provided for @addExtract.
  ///
  /// In en, this message translates to:
  /// **'Extract audio'**
  String get addExtract;

  /// No description provided for @addExtractHint.
  ///
  /// In en, this message translates to:
  /// **'Sound from a video'**
  String get addExtractHint;

  /// No description provided for @supportedAudio.
  ///
  /// In en, this message translates to:
  /// **'Supported audio'**
  String get supportedAudio;

  /// No description provided for @addedAtPlayhead.
  ///
  /// In en, this message translates to:
  /// **'Added at the playhead. If the channel is busy there, a new channel of that type is created.'**
  String get addedAtPlayhead;

  /// No description provided for @defaultText.
  ///
  /// In en, this message translates to:
  /// **'Your text'**
  String get defaultText;

  /// No description provided for @effects.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get effects;

  /// No description provided for @effectsNeedClip.
  ///
  /// In en, this message translates to:
  /// **'Select a photo or video clip to add a filter.'**
  String get effectsNeedClip;

  /// No description provided for @intensity.
  ///
  /// In en, this message translates to:
  /// **'Intensity'**
  String get intensity;

  /// No description provided for @holdToCompare.
  ///
  /// In en, this message translates to:
  /// **'Hold to compare'**
  String get holdToCompare;

  /// No description provided for @transition.
  ///
  /// In en, this message translates to:
  /// **'Transition'**
  String get transition;

  /// No description provided for @noTransition.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noTransition;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @applyToAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all transitions'**
  String get applyToAll;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @fadeIn.
  ///
  /// In en, this message translates to:
  /// **'Fade in'**
  String get fadeIn;

  /// No description provided for @fadeOut.
  ///
  /// In en, this message translates to:
  /// **'Fade out'**
  String get fadeOut;

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get textSize;

  /// No description provided for @textColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get textColor;

  /// No description provided for @textBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get textBackground;

  /// No description provided for @textDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the text on the preview to move it.'**
  String get textDragHint;

  /// No description provided for @extracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting audio…'**
  String get extracting;

  /// No description provided for @noAudioInVideo.
  ///
  /// In en, this message translates to:
  /// **'This video has no sound'**
  String get noAudioInVideo;

  /// No description provided for @splitUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Move the playhead inside the clip to split it'**
  String get splitUnavailable;

  /// No description provided for @deleteClipTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this clip?'**
  String get deleteClipTitle;

  /// No description provided for @deleteClipBody.
  ///
  /// In en, this message translates to:
  /// **'The clip is removed from the timeline. You can undo this.'**
  String get deleteClipBody;

  /// No description provided for @clipDeleted.
  ///
  /// In en, this message translates to:
  /// **'Clip deleted'**
  String get clipDeleted;

  /// No description provided for @aspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Aspect ratio'**
  String get aspectRatio;

  /// No description provided for @whenMediaDoesntMatch.
  ///
  /// In en, this message translates to:
  /// **'When media doesn\'t match'**
  String get whenMediaDoesntMatch;

  /// No description provided for @fitFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get fitFit;

  /// No description provided for @fitFill.
  ///
  /// In en, this message translates to:
  /// **'Fill'**
  String get fitFill;

  /// No description provided for @fitBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur fill'**
  String get fitBlur;

  /// No description provided for @audioBitrate.
  ///
  /// In en, this message translates to:
  /// **'Audio bitrate'**
  String get audioBitrate;

  /// No description provided for @audioBitrateHint.
  ///
  /// In en, this message translates to:
  /// **'kbps · higher sounds better and makes a bigger file. 192 suits music.'**
  String get audioBitrateHint;

  /// No description provided for @frameRate.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get frameRate;

  /// No description provided for @resolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get resolution;

  /// No description provided for @estimatedSize.
  ///
  /// In en, this message translates to:
  /// **'≈ {size}'**
  String estimatedSize(String size);

  /// No description provided for @exportVideo.
  ///
  /// In en, this message translates to:
  /// **'Export video'**
  String get exportVideo;

  /// No description provided for @exportingAt.
  ///
  /// In en, this message translates to:
  /// **'Exporting {label}…'**
  String exportingAt(String label);

  /// No description provided for @exportKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep the app open until the export finishes.'**
  String get exportKeepOpen;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'Your video is ready'**
  String get exportDone;

  /// No description provided for @saveToGallery.
  ///
  /// In en, this message translates to:
  /// **'Save to gallery'**
  String get saveToGallery;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @savedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved to gallery'**
  String get savedToGallery;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed'**
  String get exportFailed;

  /// No description provided for @exportEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a clip before exporting'**
  String get exportEmpty;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @emptyTimeline.
  ///
  /// In en, this message translates to:
  /// **'Tap Media to add videos, photos or music.'**
  String get emptyTimeline;

  /// No description provided for @missingMedia.
  ///
  /// In en, this message translates to:
  /// **'Media file missing'**
  String get missingMedia;

  /// No description provided for @toolSeparate.
  ///
  /// In en, this message translates to:
  /// **'Separate'**
  String get toolSeparate;

  /// No description provided for @separateTitle.
  ///
  /// In en, this message translates to:
  /// **'Separate vocals & music'**
  String get separateTitle;

  /// No description provided for @separateHint.
  ///
  /// In en, this message translates to:
  /// **'Works best on stereo songs with the singer mixed in the center. The original clip is muted, not removed.'**
  String get separateHint;

  /// No description provided for @stemVocals.
  ///
  /// In en, this message translates to:
  /// **'Vocals only'**
  String get stemVocals;

  /// No description provided for @stemVocalsHint.
  ///
  /// In en, this message translates to:
  /// **'Keep the voice, drop the band'**
  String get stemVocalsHint;

  /// No description provided for @stemMusic.
  ///
  /// In en, this message translates to:
  /// **'Music only'**
  String get stemMusic;

  /// No description provided for @stemMusicHint.
  ///
  /// In en, this message translates to:
  /// **'Karaoke: drop the lead vocal'**
  String get stemMusicHint;

  /// No description provided for @stemBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get stemBoth;

  /// No description provided for @stemBothHint.
  ///
  /// In en, this message translates to:
  /// **'Vocals and music on two channels'**
  String get stemBothHint;

  /// No description provided for @separating.
  ///
  /// In en, this message translates to:
  /// **'Separating vocals…'**
  String get separating;

  /// No description provided for @notStereo.
  ///
  /// In en, this message translates to:
  /// **'This sound is mono, so the vocals can\'t be told apart from the music.'**
  String get notStereo;

  /// No description provided for @separateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t separate this sound'**
  String get separateFailed;

  /// No description provided for @addFrames.
  ///
  /// In en, this message translates to:
  /// **'Frames'**
  String get addFrames;

  /// No description provided for @addFramesHint.
  ///
  /// In en, this message translates to:
  /// **'Photos from a video\'s frames'**
  String get addFramesHint;

  /// No description provided for @pickFrames.
  ///
  /// In en, this message translates to:
  /// **'Pick frames'**
  String get pickFrames;

  /// No description provided for @addThisFrame.
  ///
  /// In en, this message translates to:
  /// **'Add this frame'**
  String get addThisFrame;

  /// No description provided for @framesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap frames to select them. Scrub the preview to pick an exact moment.'**
  String get framesHint;

  /// No description provided for @importFrames.
  ///
  /// In en, this message translates to:
  /// **'Add {count, plural, =1{1 photo} other{{count} photos}}'**
  String importFrames(int count);

  /// No description provided for @loadingFrames.
  ///
  /// In en, this message translates to:
  /// **'Reading frames…'**
  String get loadingFrames;

  /// No description provided for @moveChannelUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveChannelUp;

  /// No description provided for @moveChannelDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveChannelDown;

  /// No description provided for @toolTransform.
  ///
  /// In en, this message translates to:
  /// **'Transform'**
  String get toolTransform;

  /// No description provided for @transformReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get transformReset;

  /// No description provided for @transformRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate 90°'**
  String get transformRotate;

  /// No description provided for @flipHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Flip H'**
  String get flipHorizontal;

  /// No description provided for @flipVertical.
  ///
  /// In en, this message translates to:
  /// **'Flip V'**
  String get flipVertical;

  /// No description provided for @toolChromaKey.
  ///
  /// In en, this message translates to:
  /// **'Chroma key'**
  String get toolChromaKey;

  /// No description provided for @chromaKey.
  ///
  /// In en, this message translates to:
  /// **'Chroma key'**
  String get chromaKey;

  /// No description provided for @keyGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get keyGreen;

  /// No description provided for @keyBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get keyBlue;

  /// No description provided for @pickColor.
  ///
  /// In en, this message translates to:
  /// **'Pick'**
  String get pickColor;

  /// No description provided for @keyStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get keyStrength;

  /// No description provided for @keySoftness.
  ///
  /// In en, this message translates to:
  /// **'Soft edge'**
  String get keySoftness;

  /// No description provided for @keyDespill.
  ///
  /// In en, this message translates to:
  /// **'Remove spill'**
  String get keyDespill;

  /// No description provided for @showMask.
  ///
  /// In en, this message translates to:
  /// **'Matte'**
  String get showMask;

  /// No description provided for @keyBottomHint.
  ///
  /// In en, this message translates to:
  /// **'Cleared parts show black here. Put this clip above another channel to see a new background.'**
  String get keyBottomHint;

  /// No description provided for @keyNoPreview.
  ///
  /// In en, this message translates to:
  /// **'This device can\'t preview the key. The exported video still has it.'**
  String get keyNoPreview;

  /// No description provided for @pickHint.
  ///
  /// In en, this message translates to:
  /// **'Touch and drag onto the backdrop'**
  String get pickHint;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @zoomFit.
  ///
  /// In en, this message translates to:
  /// **'Fit project'**
  String get zoomFit;

  /// No description provided for @zoomTick.
  ///
  /// In en, this message translates to:
  /// **'1 tick = {span}'**
  String zoomTick(String span);

  /// No description provided for @spanFrames.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 frame} other{{count} frames}}'**
  String spanFrames(int count);

  /// No description provided for @spanSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second} other{{count} seconds}}'**
  String spanSeconds(int count);

  /// No description provided for @spanMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String spanMinutes(int count);

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @addTag.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get addTag;

  /// No description provided for @tagHint.
  ///
  /// In en, this message translates to:
  /// **'Type a tag, then Enter'**
  String get tagHint;

  /// No description provided for @usedTags.
  ///
  /// In en, this message translates to:
  /// **'Used in other projects'**
  String get usedTags;

  /// No description provided for @tagsFull.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} tags'**
  String tagsFull(int count);

  /// No description provided for @removeTag.
  ///
  /// In en, this message translates to:
  /// **'Remove #{tag}'**
  String removeTag(String tag);

  /// No description provided for @searchProjects.
  ///
  /// In en, this message translates to:
  /// **'Search by name or tag'**
  String get searchProjects;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No projects match'**
  String get noMatches;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @toolExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get toolExport;

  /// No description provided for @exportClip.
  ///
  /// In en, this message translates to:
  /// **'Export clip'**
  String get exportClip;

  /// No description provided for @exportAsVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get exportAsVideo;

  /// No description provided for @exportAsAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio only'**
  String get exportAsAudio;

  /// No description provided for @applyEdits.
  ///
  /// In en, this message translates to:
  /// **'Apply edits'**
  String get applyEdits;

  /// No description provided for @applyEditsOn.
  ///
  /// In en, this message translates to:
  /// **'The part in the project, with its speed, filter, chroma key and volume'**
  String get applyEditsOn;

  /// No description provided for @applyEditsOff.
  ///
  /// In en, this message translates to:
  /// **'The original file, whole'**
  String get applyEditsOff;

  /// No description provided for @exportPngTransparent.
  ///
  /// In en, this message translates to:
  /// **'PNG with a transparent background'**
  String get exportPngTransparent;

  /// No description provided for @audioSaveHint.
  ///
  /// In en, this message translates to:
  /// **'The gallery takes no sound: pick a folder to save it in.'**
  String get audioSaveHint;

  /// No description provided for @savedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedFile;

  /// No description provided for @filterProjects.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filterProjects;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearFilters;

  /// No description provided for @showProjects.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No projects} =1{Show 1 project} other{Show {count} projects}}'**
  String showProjects(int count);

  /// No description provided for @cover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get cover;

  /// No description provided for @coverAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a cover'**
  String get coverAdd;

  /// No description provided for @coverAddHint.
  ///
  /// In en, this message translates to:
  /// **'Shown before the video plays'**
  String get coverAddHint;

  /// No description provided for @coverFromFrameAt.
  ///
  /// In en, this message translates to:
  /// **'Frame at {time}'**
  String coverFromFrameAt(String time);

  /// No description provided for @coverFromVideo.
  ///
  /// In en, this message translates to:
  /// **'From video'**
  String get coverFromVideo;

  /// No description provided for @coverFromPhoto.
  ///
  /// In en, this message translates to:
  /// **'From photo'**
  String get coverFromPhoto;

  /// No description provided for @coverPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get coverPicture;

  /// No description provided for @coverTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get coverTitle;

  /// No description provided for @coverTitlePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Add a title'**
  String get coverTitlePlaceholder;

  /// No description provided for @coverFrameHint.
  ///
  /// In en, this message translates to:
  /// **'Slide along the frames to pick the best one.'**
  String get coverFrameHint;

  /// No description provided for @coverPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to move the photo, pinch to zoom.'**
  String get coverPhotoHint;

  /// No description provided for @coverTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the title to move it.'**
  String get coverTitleHint;

  /// No description provided for @coverZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get coverZoom;

  /// No description provided for @coverChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get coverChangePhoto;

  /// No description provided for @coverSafeZone.
  ///
  /// In en, this message translates to:
  /// **'Safe zone'**
  String get coverSafeZone;

  /// No description provided for @coverSafeZoneHint.
  ///
  /// In en, this message translates to:
  /// **'Areas TikTok and Reels cover with buttons and captions'**
  String get coverSafeZoneHint;

  /// No description provided for @coverSaveImage.
  ///
  /// In en, this message translates to:
  /// **'Save cover to gallery'**
  String get coverSaveImage;

  /// No description provided for @coverSaved.
  ///
  /// In en, this message translates to:
  /// **'Cover saved to the gallery'**
  String get coverSaved;

  /// No description provided for @coverSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the cover'**
  String get coverSaveFailed;

  /// No description provided for @coverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove cover'**
  String get coverRemove;

  /// No description provided for @coverDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get coverDiscardTitle;

  /// No description provided for @coverDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'Your changes to the cover will be lost.'**
  String get coverDiscardBody;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @coverNoneHint.
  ///
  /// In en, this message translates to:
  /// **'No cover yet. Add one in the Cover channel at the top of the timeline.'**
  String get coverNoneHint;

  /// No description provided for @coverFirstFrame.
  ///
  /// In en, this message translates to:
  /// **'Cover as first frame'**
  String get coverFirstFrame;

  /// No description provided for @coverFirstFrameHint.
  ///
  /// In en, this message translates to:
  /// **'Platforms that use the first frame show your cover'**
  String get coverFirstFrameHint;

  /// No description provided for @coverEmbed.
  ///
  /// In en, this message translates to:
  /// **'Store cover in the file'**
  String get coverEmbed;

  /// No description provided for @coverEmbedHint.
  ///
  /// In en, this message translates to:
  /// **'Shown by file managers and some players'**
  String get coverEmbedHint;

  /// No description provided for @browseFiles.
  ///
  /// In en, this message translates to:
  /// **'Browse files'**
  String get browseFiles;

  /// No description provided for @browserTitle.
  ///
  /// In en, this message translates to:
  /// **'Media files'**
  String get browserTitle;

  /// No description provided for @browserAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get browserAll;

  /// No description provided for @browserImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get browserImages;

  /// No description provided for @browserVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get browserVideos;

  /// No description provided for @browserAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get browserAudio;

  /// No description provided for @browserChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get browserChooseFolder;

  /// No description provided for @browserStorageRoot.
  ///
  /// In en, this message translates to:
  /// **'Internal storage'**
  String get browserStorageRoot;

  /// No description provided for @browserEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photos, videos or sounds in this folder'**
  String get browserEmpty;

  /// No description provided for @browserEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Open a subfolder above, or choose another folder.'**
  String get browserEmptyHint;

  /// No description provided for @browserEmptyFilter.
  ///
  /// In en, this message translates to:
  /// **'Nothing of this kind in this folder'**
  String get browserEmptyFilter;

  /// No description provided for @browserUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This folder can\'t be read'**
  String get browserUnreadable;

  /// No description provided for @browserAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Let MobileVID see your media'**
  String get browserAccessTitle;

  /// No description provided for @browserAccessHint.
  ///
  /// In en, this message translates to:
  /// **'To list the photos, videos and sounds in your folders, MobileVID needs access to them. Nothing leaves your phone.'**
  String get browserAccessHint;

  /// No description provided for @browserAllowAccess.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get browserAllowAccess;

  /// No description provided for @browserOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get browserOpenSettings;

  /// No description provided for @browserAccessBlocked.
  ///
  /// In en, this message translates to:
  /// **'Access was turned off. Allow Photos, videos and Music in the app\'s settings.'**
  String get browserAccessBlocked;

  /// No description provided for @browserFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No files} =1{1 file} other{{count} files}}'**
  String browserFileCount(int count);

  /// No description provided for @splitVocalMusic.
  ///
  /// In en, this message translates to:
  /// **'Split vocal & music'**
  String get splitVocalMusic;

  /// No description provided for @splitVocalMusicHint.
  ///
  /// In en, this message translates to:
  /// **'Two files: the voice and the band'**
  String get splitVocalMusicHint;

  /// No description provided for @extractAudio.
  ///
  /// In en, this message translates to:
  /// **'Extract audio'**
  String get extractAudio;

  /// No description provided for @extractAudioHint.
  ///
  /// In en, this message translates to:
  /// **'The sound of this video as M4A'**
  String get extractAudioHint;

  /// No description provided for @extractKeyframes.
  ///
  /// In en, this message translates to:
  /// **'Extract frames'**
  String get extractKeyframes;

  /// No description provided for @extractKeyframesHint.
  ///
  /// In en, this message translates to:
  /// **'Pick stills and save them as photos'**
  String get extractKeyframesHint;

  /// No description provided for @saveFrames.
  ///
  /// In en, this message translates to:
  /// **'Save {count, plural, =1{1 photo} other{{count} photos}}'**
  String saveFrames(int count);

  /// No description provided for @savingFrames.
  ///
  /// In en, this message translates to:
  /// **'Saving photos…'**
  String get savingFrames;

  /// No description provided for @savedToMusic.
  ///
  /// In en, this message translates to:
  /// **'Saved to Music/MobileVID'**
  String get savedToMusic;

  /// No description provided for @savedStemsToMusic.
  ///
  /// In en, this message translates to:
  /// **'Vocals and music saved to Music/MobileVID'**
  String get savedStemsToMusic;

  /// No description provided for @savedPhotosToGallery.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo saved} other{{count} photos saved}} to the MobileVID album'**
  String savedPhotosToGallery(int count);

  /// No description provided for @extractFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t extract the audio'**
  String get extractFailed;

  /// No description provided for @noSoundInVideo.
  ///
  /// In en, this message translates to:
  /// **'This video has no sound'**
  String get noSoundInVideo;

  /// No description provided for @previewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t play this file'**
  String get previewUnavailable;

  /// No description provided for @selectionTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} selected · {size}'**
  String selectionTitle(int count, String size);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAll;

  /// No description provided for @exitSelection.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get exitSelection;

  /// No description provided for @copyTo.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyTo;

  /// No description provided for @copyToHint.
  ///
  /// In en, this message translates to:
  /// **'Copy to a folder'**
  String get copyToHint;

  /// No description provided for @moveTo.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveTo;

  /// No description provided for @moveToHint.
  ///
  /// In en, this message translates to:
  /// **'Move to a folder'**
  String get moveToHint;

  /// No description provided for @deleteShort.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteShort;

  /// No description provided for @deleteForeverHint.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get deleteForeverHint;

  /// No description provided for @extractAudioShort.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get extractAudioShort;

  /// No description provided for @extractFramesShort.
  ///
  /// In en, this message translates to:
  /// **'Frames'**
  String get extractFramesShort;

  /// No description provided for @videosOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Select a video first} =1{For the 1 selected video} other{For the {count} selected videos}}'**
  String videosOnlyHint(int count);

  /// No description provided for @videosOnlyOf.
  ///
  /// In en, this message translates to:
  /// **'Only videos: {videos} of {total} files'**
  String videosOnlyOf(int videos, int total);

  /// No description provided for @deleteFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 file ({size}) for good?} other{Delete {count} files ({size}) for good?}}'**
  String deleteFilesTitle(int count, String size);

  /// No description provided for @deleteFilesBody.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone. Files don\'t go to a trash.'**
  String get deleteFilesBody;

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get deleteForever;

  /// No description provided for @copyingFiles.
  ///
  /// In en, this message translates to:
  /// **'Copying'**
  String get copyingFiles;

  /// No description provided for @movingFiles.
  ///
  /// In en, this message translates to:
  /// **'Moving'**
  String get movingFiles;

  /// No description provided for @deletingFiles.
  ///
  /// In en, this message translates to:
  /// **'Deleting'**
  String get deletingFiles;

  /// No description provided for @extractingAudio.
  ///
  /// In en, this message translates to:
  /// **'Extracting audio'**
  String get extractingAudio;

  /// No description provided for @savingPhotos.
  ///
  /// In en, this message translates to:
  /// **'Saving photos'**
  String get savingPhotos;

  /// No description provided for @batchStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get batchStop;

  /// No description provided for @batchStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping after this file…'**
  String get batchStopping;

  /// No description provided for @copiedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file copied} other{{count} files copied}}'**
  String copiedFiles(int count);

  /// No description provided for @movedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file moved} other{{count} files moved}}'**
  String movedFiles(int count);

  /// No description provided for @deletedFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file deleted} other{{count} files deleted}}'**
  String deletedFiles(int count);

  /// No description provided for @savedAudioFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sound saved} other{{count} sounds saved}} to Music/MobileVID'**
  String savedAudioFiles(int count);

  /// No description provided for @batchFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String batchFailed(int count);

  /// No description provided for @batchStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get batchStopped;

  /// No description provided for @batchDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get batchDetails;

  /// No description provided for @batchErrorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Not done'**
  String get batchErrorsTitle;

  /// No description provided for @openFolder.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openFolder;

  /// No description provided for @fileOpFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t do this'**
  String get fileOpFailed;

  /// No description provided for @framesFromVideos.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Frames from 1 video} other{Frames from {count} videos}}'**
  String framesFromVideos(int count);

  /// No description provided for @framesEvenly.
  ///
  /// In en, this message translates to:
  /// **'Evenly spaced'**
  String get framesEvenly;

  /// No description provided for @framesScenes.
  ///
  /// In en, this message translates to:
  /// **'Scene changes'**
  String get framesScenes;

  /// No description provided for @framesPerVideo.
  ///
  /// In en, this message translates to:
  /// **'{count} frames per video'**
  String framesPerVideo(int count);

  /// No description provided for @framesEstimate.
  ///
  /// In en, this message translates to:
  /// **'About {count} photos to choose from'**
  String framesEstimate(int count);

  /// No description provided for @framesScenesHint.
  ///
  /// In en, this message translates to:
  /// **'Finds where the shot changes, up to 48 per video. Long videos take longer.'**
  String get framesScenesHint;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @framesSelectedOf.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String framesSelectedOf(int selected, int total);

  /// No description provided for @findingFrames.
  ///
  /// In en, this message translates to:
  /// **'Getting frames: video {done} of {total}…'**
  String findingFrames(int done, int total);

  /// No description provided for @noFramesFound.
  ///
  /// In en, this message translates to:
  /// **'No frames could be read from this video'**
  String get noFramesFound;

  /// No description provided for @moveKeptOriginal.
  ///
  /// In en, this message translates to:
  /// **'Copied; the original could not be removed'**
  String get moveKeptOriginal;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Online library'**
  String get libraryTitle;

  /// No description provided for @libraryHint.
  ///
  /// In en, this message translates to:
  /// **'Videos and sounds ready to download'**
  String get libraryHint;

  /// No description provided for @librarySearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name or tag'**
  String get librarySearch;

  /// No description provided for @librarySortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get librarySortNewest;

  /// No description provided for @librarySortPopular.
  ///
  /// In en, this message translates to:
  /// **'Most downloaded'**
  String get librarySortPopular;

  /// No description provided for @librarySortTitle.
  ///
  /// In en, this message translates to:
  /// **'By name'**
  String get librarySortTitle;

  /// No description provided for @librarySortDuration.
  ///
  /// In en, this message translates to:
  /// **'Shortest'**
  String get librarySortDuration;

  /// No description provided for @librarySort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get librarySort;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get libraryEmpty;

  /// No description provided for @libraryNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches'**
  String get libraryNoMatch;

  /// No description provided for @libraryNoMatchHint.
  ///
  /// In en, this message translates to:
  /// **'Try other words or fewer tags.'**
  String get libraryNoMatchHint;

  /// No description provided for @libraryOffline.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the library'**
  String get libraryOffline;

  /// No description provided for @libraryOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Check your connection, or the library address in Settings.'**
  String get libraryOfflineHint;

  /// No description provided for @libraryRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get libraryRetry;

  /// No description provided for @libraryDownloadAdd.
  ///
  /// In en, this message translates to:
  /// **'Download and add · {size}'**
  String libraryDownloadAdd(String size);

  /// No description provided for @libraryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to project'**
  String get libraryAdd;

  /// No description provided for @libraryDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get libraryDownloaded;

  /// No description provided for @libraryDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String libraryDownloading(int percent);

  /// No description provided for @libraryDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Try again.'**
  String get libraryDownloadFailed;

  /// No description provided for @libraryDownloads.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 download} other{{count} downloads}}'**
  String libraryDownloads(int count);

  /// No description provided for @libraryResults.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String libraryResults(int count);

  /// No description provided for @libraryAddress.
  ///
  /// In en, this message translates to:
  /// **'Library address'**
  String get libraryAddress;

  /// No description provided for @libraryAddressHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for the default: {url}'**
  String libraryAddressHint(String url);

  /// No description provided for @libraryCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get libraryCheck;

  /// No description provided for @libraryReachable.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get libraryReachable;

  /// No description provided for @libraryUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect'**
  String get libraryUnreachable;

  /// No description provided for @librarySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get librarySave;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
