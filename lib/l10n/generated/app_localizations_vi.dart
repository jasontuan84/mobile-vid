// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'MobileVID';

  @override
  String get homeWelcome => 'Chào mừng đến với MobileVID';

  @override
  String get homeHint => 'Mở Cài đặt để đổi ngôn ngữ hoặc giao diện.';

  @override
  String get settings => 'Cài đặt';

  @override
  String get sectionGeneral => 'Chung';

  @override
  String get sectionAppearance => 'Giao diện';

  @override
  String get sectionInformation => 'Thông tin';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get theme => 'Chủ đề';

  @override
  String get themeSystem => 'Theo hệ thống';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeDark => 'Tối';

  @override
  String get themeSystemDescription => 'Dùng theo cài đặt của thiết bị';

  @override
  String get dynamicColor => 'Màu động';

  @override
  String get dynamicColorDescription => 'Dùng màu theo hình nền của bạn';

  @override
  String get about => 'Giới thiệu';

  @override
  String get aboutSubtitle => 'Phiên bản, tác giả và giấy phép';

  @override
  String get appDescription =>
      'Trình biên tập video cho điện thoại: cắt ghép, phối nhạc, thêm chữ, bộ lọc, chuyển cảnh và xuất video 720p hoặc 1080p.';

  @override
  String version(String version, String build) {
    return 'Phiên bản $version ($build)';
  }

  @override
  String get author => 'Tác giả';

  @override
  String get email => 'Email';

  @override
  String get website => 'Website';

  @override
  String get licenses => 'Giấy phép mã nguồn mở';

  @override
  String copyright(String year, String author) {
    return '© $year $author. Bảo lưu mọi quyền.';
  }

  @override
  String get linkOpenFailed => 'Không mở được liên kết';

  @override
  String get newProject => 'Dự án mới';

  @override
  String get newProjectSubtitle => 'Bắt đầu với một dự án trống';

  @override
  String projectsCount(int count) {
    return 'Dự án · $count';
  }

  @override
  String get noProjects => 'Chưa có dự án nào';

  @override
  String get noProjectsHint =>
      'Chạm Dự án mới và chọn video hoặc ảnh để bắt đầu.';

  @override
  String get editedJustNow => 'Vừa chỉnh sửa';

  @override
  String editedMinutes(int n) {
    return 'Sửa $n phút trước';
  }

  @override
  String editedHours(int n) {
    return 'Sửa $n giờ trước';
  }

  @override
  String editedDays(int n) {
    return 'Sửa $n ngày trước';
  }

  @override
  String get rename => 'Đổi tên';

  @override
  String get duplicate => 'Nhân bản';

  @override
  String get delete => 'Xoá';

  @override
  String get cancel => 'Huỷ';

  @override
  String get save => 'Lưu';

  @override
  String get done => 'Xong';

  @override
  String deleteProjectTitle(String name) {
    return 'Xoá \"$name\"?';
  }

  @override
  String get deleteProjectBody =>
      'Dự án và media đã nhập sẽ bị xoá khỏi máy. Không thể hoàn tác.';

  @override
  String copyName(String name) {
    return '$name (bản sao)';
  }

  @override
  String get projectName => 'Tên';

  @override
  String get untitledProject => 'Dự án chưa đặt tên';

  @override
  String get importing => 'Đang nhập media…';

  @override
  String get importFailed => 'Một số tệp không nhập được';

  @override
  String get undo => 'Hoàn tác';

  @override
  String get redo => 'Làm lại';

  @override
  String get export => 'Xuất';

  @override
  String get projectSettings => 'Cài đặt dự án';

  @override
  String get play => 'Phát';

  @override
  String get pause => 'Tạm dừng';

  @override
  String get jumpStart => 'Về đầu';

  @override
  String get jumpEnd => 'Đến cuối';

  @override
  String get addChannel => 'Thêm kênh';

  @override
  String get channelVideo => 'Video';

  @override
  String get channelImage => 'Ảnh';

  @override
  String get channelAudio => 'Âm thanh';

  @override
  String get channelText => 'Chữ';

  @override
  String get channelEffect => 'Hiệu ứng';

  @override
  String get toolVisualEffects => 'Hiệu ứng';

  @override
  String get visualEffects => 'Hiệu ứng';

  @override
  String get effectOldFilm => 'Phim cũ';

  @override
  String get effectBwFilm => 'Phim đen trắng';

  @override
  String get effectFilm8mm => 'Phim 8mm';

  @override
  String get effectVhs => 'VHS';

  @override
  String get effectRetroTv => 'TV cổ';

  @override
  String get effectNoir => 'Noir';

  @override
  String get effectInstant => 'Ảnh lấy liền';

  @override
  String get effectRgbSplit => 'Tách màu';

  @override
  String get effectGlitch => 'Nhiễu sóng';

  @override
  String get effectShake => 'Rung';

  @override
  String get effectEarthquake => 'Động đất';

  @override
  String get effectPixelate => 'Pixel';

  @override
  String get effectEightBit => '8-bit';

  @override
  String get effectInvert => 'Âm bản';

  @override
  String get effectPopArt => 'Pop art';

  @override
  String get effectMirror => 'Gương';

  @override
  String get effectMirrorVertical => 'Gương dọc';

  @override
  String get effectKaleidoscope => 'Vạn hoa';

  @override
  String get effectCyberpunk => 'Cyberpunk';

  @override
  String get effectNightVision => 'Nhìn đêm';

  @override
  String get effectDisco => 'Disco';

  @override
  String get effectStrobe => 'Chớp nháy';

  @override
  String get effectDreamy => 'Mơ màng';

  @override
  String get effectSnow => 'Tuyết rơi';

  @override
  String get effectRain => 'Mưa';

  @override
  String get effectFireflies => 'Đom đóm';

  @override
  String get effectBubbles => 'Bong bóng';

  @override
  String get effectHearts => 'Trái tim';

  @override
  String get effectConfetti => 'Pháo giấy';

  @override
  String get effectLightLeak => 'Lóa sáng';

  @override
  String get effectCategoryRetro => 'Hoài cổ';

  @override
  String get effectCategoryGlitch => 'Glitch';

  @override
  String get effectCategoryStylize => 'Phong cách';

  @override
  String get effectCategoryParticles => 'Hạt & ánh sáng';

  @override
  String get showChannel => 'Hiện kênh';

  @override
  String get hideChannel => 'Ẩn kênh';

  @override
  String get muteChannel => 'Tắt tiếng kênh';

  @override
  String get unmuteChannel => 'Bật tiếng kênh';

  @override
  String get deleteChannel => 'Xoá kênh';

  @override
  String get toolMedia => 'Media';

  @override
  String get toolAudio => 'Âm thanh';

  @override
  String get toolText => 'Chữ';

  @override
  String get toolEffects => 'Bộ lọc';

  @override
  String get toolRatio => 'Tỷ lệ';

  @override
  String get toolSplit => 'Tách';

  @override
  String get toolVolume => 'Âm lượng';

  @override
  String get toolSpeed => 'Tốc độ';

  @override
  String get toolExtract => 'Tách audio';

  @override
  String get toolMute => 'Tắt tiếng';

  @override
  String get toolUnmute => 'Bật tiếng';

  @override
  String get toolEditText => 'Sửa';

  @override
  String get addToProject => 'Thêm vào dự án';

  @override
  String get addVideo => 'Video';

  @override
  String get addVideoHint => 'Từ thư viện';

  @override
  String get addPhoto => 'Ảnh';

  @override
  String get addPhotoHint => '3 giây mỗi ảnh, chỉnh được';

  @override
  String get addAudio => 'Tệp âm thanh';

  @override
  String get addAudioHint => 'Nhạc, hiệu ứng âm thanh';

  @override
  String get addText => 'Chữ';

  @override
  String get addTextHint => 'Tiêu đề, chú thích';

  @override
  String get addExtract => 'Tách audio';

  @override
  String get addExtractHint => 'Âm thanh từ một video';

  @override
  String get supportedAudio => 'Định dạng âm thanh hỗ trợ';

  @override
  String get addedAtPlayhead =>
      'Thêm tại thanh dóng. Nếu kênh đã có clip ở đó, một kênh mới cùng loại sẽ được tạo.';

  @override
  String get defaultText => 'Chữ của bạn';

  @override
  String get effects => 'Bộ lọc';

  @override
  String get effectsNeedClip =>
      'Hãy chọn một clip ảnh hoặc video để thêm bộ lọc.';

  @override
  String get intensity => 'Cường độ';

  @override
  String get holdToCompare => 'Giữ để so sánh';

  @override
  String get transition => 'Chuyển cảnh';

  @override
  String get noTransition => 'Không';

  @override
  String get duration => 'Thời lượng';

  @override
  String get applyToAll => 'Áp dụng cho mọi chuyển cảnh';

  @override
  String get volume => 'Âm lượng';

  @override
  String get fadeIn => 'Tăng dần';

  @override
  String get fadeOut => 'Giảm dần';

  @override
  String get speed => 'Tốc độ';

  @override
  String get text => 'Chữ';

  @override
  String get textSize => 'Cỡ chữ';

  @override
  String get textColor => 'Màu';

  @override
  String get textBackground => 'Nền chữ';

  @override
  String get textDragHint => 'Kéo chữ trên khung xem trước để di chuyển.';

  @override
  String get extracting => 'Đang tách audio…';

  @override
  String get noAudioInVideo => 'Video này không có âm thanh';

  @override
  String get splitUnavailable => 'Đưa thanh dóng vào trong clip để tách';

  @override
  String get deleteClipTitle => 'Xoá clip này?';

  @override
  String get deleteClipBody =>
      'Clip sẽ bị gỡ khỏi timeline. Bạn có thể hoàn tác sau.';

  @override
  String get clipDeleted => 'Đã xoá clip';

  @override
  String get aspectRatio => 'Tỷ lệ khung hình';

  @override
  String get whenMediaDoesntMatch => 'Khi media khác tỷ lệ';

  @override
  String get fitFit => 'Vừa khung';

  @override
  String get fitFill => 'Lấp đầy';

  @override
  String get fitBlur => 'Nền mờ';

  @override
  String get audioBitrate => 'Bitrate âm thanh';

  @override
  String get audioBitrateHint =>
      'kbps · cao hơn thì tiếng hay hơn và tệp lớn hơn. 192 phù hợp cho nhạc.';

  @override
  String get frameRate => 'Tốc độ khung hình';

  @override
  String get resolution => 'Độ phân giải';

  @override
  String estimatedSize(String size) {
    return '≈ $size';
  }

  @override
  String get exportVideo => 'Xuất video';

  @override
  String exportingAt(String label) {
    return 'Đang xuất $label…';
  }

  @override
  String get exportKeepOpen => 'Giữ ứng dụng mở cho tới khi xuất xong.';

  @override
  String get exportDone => 'Video đã sẵn sàng';

  @override
  String get saveToGallery => 'Lưu vào thư viện';

  @override
  String get share => 'Chia sẻ';

  @override
  String get savedToGallery => 'Đã lưu vào thư viện';

  @override
  String get exportFailed => 'Xuất video thất bại';

  @override
  String get exportEmpty => 'Hãy thêm clip trước khi xuất';

  @override
  String get tryAgain => 'Thử lại';

  @override
  String get emptyTimeline => 'Chạm Media để thêm video, ảnh hoặc nhạc.';

  @override
  String get missingMedia => 'Thiếu tệp media';

  @override
  String get toolSeparate => 'Tách giọng';

  @override
  String get separateTitle => 'Tách giọng hát và nhạc';

  @override
  String get separateHint =>
      'Hiệu quả nhất với bài hát stereo có giọng hát ở giữa. Clip gốc được tắt tiếng, không bị xoá.';

  @override
  String get stemVocals => 'Chỉ giọng hát';

  @override
  String get stemVocalsHint => 'Giữ giọng, bỏ nhạc đệm';

  @override
  String get stemMusic => 'Chỉ nhạc';

  @override
  String get stemMusicHint => 'Karaoke: bỏ giọng hát chính';

  @override
  String get stemBoth => 'Cả hai';

  @override
  String get stemBothHint => 'Giọng hát và nhạc trên 2 kênh';

  @override
  String get separating => 'Đang tách giọng…';

  @override
  String get notStereo =>
      'Âm thanh này là mono nên không thể tách giọng khỏi nhạc.';

  @override
  String get separateFailed => 'Không tách được âm thanh này';

  @override
  String get addFrames => 'Khung hình';

  @override
  String get addFramesHint => 'Ảnh từ các khung hình của video';

  @override
  String get pickFrames => 'Chọn khung hình';

  @override
  String get addThisFrame => 'Thêm khung này';

  @override
  String get framesHint =>
      'Chạm vào khung hình để chọn. Kéo thanh xem trước để chọn đúng khoảnh khắc.';

  @override
  String importFrames(int count) {
    return 'Thêm $count ảnh';
  }

  @override
  String get loadingFrames => 'Đang đọc khung hình…';

  @override
  String get moveChannelUp => 'Lên trên';

  @override
  String get moveChannelDown => 'Xuống dưới';

  @override
  String get toolTransform => 'Biến đổi';

  @override
  String get transformReset => 'Đặt lại';

  @override
  String get transformRotate => 'Xoay 90°';

  @override
  String get flipHorizontal => 'Lật ngang';

  @override
  String get flipVertical => 'Lật dọc';

  @override
  String get toolChromaKey => 'Xoá phông';

  @override
  String get chromaKey => 'Xoá phông';

  @override
  String get keyGreen => 'Xanh lá';

  @override
  String get keyBlue => 'Xanh dương';

  @override
  String get pickColor => 'Chọn màu';

  @override
  String get keyStrength => 'Độ mạnh';

  @override
  String get keySoftness => 'Làm mịn viền';

  @override
  String get keyDespill => 'Khử ám màu';

  @override
  String get showMask => 'Xem mặt nạ';

  @override
  String get keyBottomHint =>
      'Phần bị xoá sẽ hiện màu đen. Đặt clip này lên trên một channel khác để thấy nền mới.';

  @override
  String get keyNoPreview =>
      'Thiết bị không hỗ trợ xem trước xoá phông. Video xuất ra vẫn được xoá phông.';

  @override
  String get pickHint => 'Chạm và kéo đến màu nền';

  @override
  String get zoomIn => 'Phóng to';

  @override
  String get zoomOut => 'Thu nhỏ';

  @override
  String get zoomFit => 'Vừa cả project';

  @override
  String zoomTick(String span) {
    return '1 vạch = $span';
  }

  @override
  String spanFrames(int count) {
    return '$count khung hình';
  }

  @override
  String spanSeconds(int count) {
    return '$count giây';
  }

  @override
  String spanMinutes(int count) {
    return '$count phút';
  }

  @override
  String get tags => 'Tag';

  @override
  String get addTag => 'Thêm tag';

  @override
  String get tagHint => 'Gõ tag rồi nhấn Enter';

  @override
  String get usedTags => 'Đã dùng ở project khác';

  @override
  String tagsFull(int count) {
    return 'Tối đa $count tag';
  }

  @override
  String removeTag(String tag) {
    return 'Bỏ #$tag';
  }

  @override
  String get searchProjects => 'Tìm theo tên hoặc tag';

  @override
  String get noMatches => 'Không có project nào khớp';

  @override
  String get clearSearch => 'Xoá tìm kiếm';

  @override
  String get toolExport => 'Xuất';

  @override
  String get exportClip => 'Xuất clip';

  @override
  String get exportAsVideo => 'Video';

  @override
  String get exportAsAudio => 'Chỉ âm thanh';

  @override
  String get applyEdits => 'Áp dụng chỉnh sửa';

  @override
  String get applyEditsOn =>
      'Đoạn đang dùng trong project, kèm tốc độ, bộ lọc, xoá phông và âm lượng';

  @override
  String get applyEditsOff => 'File gốc, nguyên vẹn';

  @override
  String get exportPngTransparent => 'PNG nền trong suốt';

  @override
  String get audioSaveHint =>
      'Thư viện ảnh không lưu âm thanh: hãy chọn thư mục để lưu.';

  @override
  String get savedFile => 'Đã lưu';

  @override
  String get filterProjects => 'Lọc';

  @override
  String get clearFilters => 'Xoá lọc';

  @override
  String showProjects(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Xem $count project',
      zero: 'Không có project',
    );
    return '$_temp0';
  }

  @override
  String get cover => 'Ảnh bìa';

  @override
  String get coverAdd => 'Thêm ảnh bìa';

  @override
  String get coverAddHint => 'Hiện trước khi video phát';

  @override
  String coverFromFrameAt(String time) {
    return 'Khung hình lúc $time';
  }

  @override
  String get coverFromVideo => 'Từ video';

  @override
  String get coverFromPhoto => 'Từ ảnh';

  @override
  String get coverPicture => 'Hình';

  @override
  String get coverTitle => 'Tiêu đề';

  @override
  String get coverTitlePlaceholder => 'Thêm tiêu đề';

  @override
  String get coverFrameHint => 'Kéo dọc dải khung hình để chọn khung đẹp nhất.';

  @override
  String get coverPhotoHint => 'Kéo để di chuyển ảnh, chụm để phóng to.';

  @override
  String get coverTitleHint => 'Kéo tiêu đề để di chuyển.';

  @override
  String get coverZoom => 'Phóng to';

  @override
  String get coverChangePhoto => 'Đổi ảnh';

  @override
  String get coverSafeZone => 'Vùng an toàn';

  @override
  String get coverSafeZoneHint =>
      'Vùng TikTok và Reels che bằng nút và chú thích';

  @override
  String get coverSaveImage => 'Lưu ảnh bìa vào thư viện';

  @override
  String get coverSaved => 'Đã lưu ảnh bìa vào thư viện';

  @override
  String get coverSaveFailed => 'Không lưu được ảnh bìa';

  @override
  String get coverRemove => 'Xoá ảnh bìa';

  @override
  String get coverDiscardTitle => 'Bỏ thay đổi?';

  @override
  String get coverDiscardBody => 'Những thay đổi của ảnh bìa sẽ mất.';

  @override
  String get keepEditing => 'Tiếp tục sửa';

  @override
  String get discard => 'Bỏ';

  @override
  String get close => 'Đóng';

  @override
  String get more => 'Thêm';

  @override
  String get coverNoneHint =>
      'Chưa có ảnh bìa. Thêm ở channel Bìa trên cùng của timeline.';

  @override
  String get coverFirstFrame => 'Ảnh bìa làm khung hình đầu';

  @override
  String get coverFirstFrameHint =>
      'Nền tảng lấy khung hình đầu làm bìa sẽ hiện ảnh bìa của bạn';

  @override
  String get coverEmbed => 'Lưu ảnh bìa trong file';

  @override
  String get coverEmbedHint =>
      'Trình quản lý file và một số trình phát sẽ hiện ảnh này';

  @override
  String get browseFiles => 'Duyệt file';

  @override
  String get browserTitle => 'File media';

  @override
  String get browserAll => 'Tất cả';

  @override
  String get browserImages => 'Ảnh';

  @override
  String get browserVideos => 'Video';

  @override
  String get browserAudio => 'Âm thanh';

  @override
  String get browserChooseFolder => 'Chọn thư mục';

  @override
  String get browserStorageRoot => 'Bộ nhớ trong';

  @override
  String get browserEmpty => 'Thư mục này không có ảnh, video hay âm thanh';

  @override
  String get browserEmptyHint =>
      'Mở một thư mục con ở trên, hoặc chọn thư mục khác.';

  @override
  String get browserEmptyFilter => 'Thư mục này không có file loại này';

  @override
  String get browserUnreadable => 'Không đọc được thư mục này';

  @override
  String get browserAccessTitle => 'Cho MobileVID xem media của bạn';

  @override
  String get browserAccessHint =>
      'Để liệt kê ảnh, video và âm thanh trong các thư mục, MobileVID cần quyền truy cập. Không có gì rời khỏi điện thoại của bạn.';

  @override
  String get browserAllowAccess => 'Cho phép truy cập';

  @override
  String get browserOpenSettings => 'Mở cài đặt';

  @override
  String get browserAccessBlocked =>
      'Quyền truy cập đang tắt. Hãy cho phép Ảnh, video và Nhạc trong cài đặt của ứng dụng.';

  @override
  String browserFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count file',
      zero: 'Không có file',
    );
    return '$_temp0';
  }

  @override
  String get splitVocalMusic => 'Tách vocal & nhạc';

  @override
  String get splitVocalMusicHint => 'Hai file: giọng hát và phần nhạc';

  @override
  String get extractAudio => 'Tách âm thanh';

  @override
  String get extractAudioHint => 'Âm thanh của video này, định dạng M4A';

  @override
  String get extractKeyframes => 'Trích khung hình';

  @override
  String get extractKeyframesHint => 'Chọn khung hình và lưu thành ảnh';

  @override
  String saveFrames(int count) {
    return 'Lưu $count ảnh';
  }

  @override
  String get savingFrames => 'Đang lưu ảnh…';

  @override
  String get savedToMusic => 'Đã lưu vào Music/MobileVID';

  @override
  String get savedStemsToMusic => 'Đã lưu vocal và nhạc vào Music/MobileVID';

  @override
  String savedPhotosToGallery(int count) {
    return 'Đã lưu $count ảnh vào album MobileVID';
  }

  @override
  String get extractFailed => 'Không tách được âm thanh';

  @override
  String get noSoundInVideo => 'Video này không có âm thanh';

  @override
  String get previewUnavailable => 'Không phát được file này';

  @override
  String selectionTitle(int count, String size) {
    return '$count đã chọn · $size';
  }

  @override
  String get selectAll => 'Chọn tất cả';

  @override
  String get deselectAll => 'Bỏ chọn tất cả';

  @override
  String get exitSelection => 'Hủy chọn';

  @override
  String get copyTo => 'Sao chép';

  @override
  String get copyToHint => 'Sao chép đến thư mục';

  @override
  String get moveTo => 'Di chuyển';

  @override
  String get moveToHint => 'Di chuyển đến thư mục';

  @override
  String get deleteShort => 'Xóa';

  @override
  String get deleteForeverHint => 'Xóa vĩnh viễn';

  @override
  String get extractAudioShort => 'Âm thanh';

  @override
  String get extractFramesShort => 'Khung hình';

  @override
  String videosOnlyHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cho $count video đã chọn',
      zero: 'Hãy chọn một video',
    );
    return '$_temp0';
  }

  @override
  String videosOnlyOf(int videos, int total) {
    return 'Chỉ áp dụng cho video: $videos/$total file';
  }

  @override
  String deleteFilesTitle(int count, String size) {
    return 'Xóa vĩnh viễn $count file ($size)?';
  }

  @override
  String get deleteFilesBody =>
      'Không thể hoàn tác. File sẽ không vào thùng rác.';

  @override
  String get deleteForever => 'Xóa vĩnh viễn';

  @override
  String get copyingFiles => 'Đang sao chép';

  @override
  String get movingFiles => 'Đang di chuyển';

  @override
  String get deletingFiles => 'Đang xóa';

  @override
  String get extractingAudio => 'Đang tách âm thanh';

  @override
  String get savingPhotos => 'Đang lưu ảnh';

  @override
  String get batchStop => 'Dừng';

  @override
  String get batchStopping => 'Sẽ dừng sau file này…';

  @override
  String copiedFiles(int count) {
    return 'Đã sao chép $count file';
  }

  @override
  String movedFiles(int count) {
    return 'Đã di chuyển $count file';
  }

  @override
  String deletedFiles(int count) {
    return 'Đã xóa $count file';
  }

  @override
  String savedAudioFiles(int count) {
    return 'Đã lưu $count file âm thanh vào Music/MobileVID';
  }

  @override
  String batchFailed(int count) {
    return '$count lỗi';
  }

  @override
  String get batchStopped => 'Đã dừng';

  @override
  String get batchDetails => 'Chi tiết';

  @override
  String get batchErrorsTitle => 'Chưa xong';

  @override
  String get openFolder => 'Mở';

  @override
  String get fileOpFailed => 'Không thực hiện được';

  @override
  String framesFromVideos(int count) {
    return 'Khung hình từ $count video';
  }

  @override
  String get framesEvenly => 'Chia đều';

  @override
  String get framesScenes => 'Khi đổi cảnh';

  @override
  String framesPerVideo(int count) {
    return '$count khung mỗi video';
  }

  @override
  String framesEstimate(int count) {
    return 'Khoảng $count ảnh để chọn';
  }

  @override
  String get framesScenesHint =>
      'Tự tìm chỗ chuyển cảnh, tối đa 48 khung mỗi video. Video dài sẽ mất thêm thời gian.';

  @override
  String get continueAction => 'Tiếp tục';

  @override
  String framesSelectedOf(int selected, int total) {
    return 'Đã chọn $selected/$total';
  }

  @override
  String findingFrames(int done, int total) {
    return 'Đang lấy khung hình: video $done/$total…';
  }

  @override
  String get noFramesFound => 'Không đọc được khung hình nào từ video này';

  @override
  String get moveKeptOriginal => 'Đã sao chép, nhưng không xóa được file gốc';

  @override
  String get libraryTitle => 'Thư viện online';

  @override
  String get libraryHint => 'Video và âm thanh có sẵn để tải';

  @override
  String get librarySearch => 'Tìm theo tên hoặc tag';

  @override
  String get librarySortNewest => 'Mới nhất';

  @override
  String get librarySortPopular => 'Tải nhiều nhất';

  @override
  String get librarySortTitle => 'Theo tên';

  @override
  String get librarySortDuration => 'Ngắn nhất';

  @override
  String get librarySort => 'Sắp xếp';

  @override
  String get libraryEmpty => 'Chưa có gì ở đây';

  @override
  String get libraryNoMatch => 'Không có kết quả phù hợp';

  @override
  String get libraryNoMatchHint => 'Thử từ khóa khác hoặc bớt tag.';

  @override
  String get libraryOffline => 'Không kết nối được thư viện';

  @override
  String get libraryOfflineHint =>
      'Kiểm tra kết nối mạng, hoặc địa chỉ thư viện trong Cài đặt.';

  @override
  String get libraryRetry => 'Thử lại';

  @override
  String libraryDownloadAdd(String size) {
    return 'Tải về và thêm vào dự án · $size';
  }

  @override
  String get libraryAdd => 'Thêm vào dự án';

  @override
  String get libraryDownloaded => 'Đã tải';

  @override
  String libraryDownloading(int percent) {
    return 'Đang tải… $percent%';
  }

  @override
  String get libraryDownloadFailed => 'Tải không thành công. Hãy thử lại.';

  @override
  String libraryDownloads(int count) {
    return '$count lượt tải';
  }

  @override
  String libraryResults(int count) {
    return '$count kết quả';
  }

  @override
  String get libraryAddress => 'Địa chỉ thư viện';

  @override
  String libraryAddressHint(String url) {
    return 'Để trống để dùng mặc định: $url';
  }

  @override
  String get libraryCheck => 'Kiểm tra';

  @override
  String get libraryReachable => 'Đã kết nối';

  @override
  String get libraryUnreachable => 'Không kết nối được';

  @override
  String get librarySave => 'Lưu';
}
