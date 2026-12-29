// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Duel Companion';

  @override
  String get tabCards => 'Tìm bài';

  @override
  String get tabDecks => 'Deck';

  @override
  String get tabDuel => 'Duel';

  @override
  String get tabSettings => 'Cài đặt';

  @override
  String get cancel => 'Hủy';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Lưu';

  @override
  String get delete => 'Xóa';

  @override
  String get retry => 'Thử lại';

  @override
  String get clear => 'Xóa';

  @override
  String get setupTitle => 'Tải dữ liệu bài';

  @override
  String get setupBody =>
      'Chỉ cần tải một lần, tốn khoảng 4 MB dữ liệu mạng. Sau đó bạn tra bài, xây deck và tính LP được cả khi không có mạng.';

  @override
  String get setupButton => 'Tải xuống';

  @override
  String get setupBusyTitle => 'Đang chuẩn bị dữ liệu bài';

  @override
  String get setupBusyBody =>
      'Việc này chỉ làm một lần, có thể mất 1–2 phút. Hãy giữ app mở.';

  @override
  String get setupFailed =>
      'Chưa tải được dữ liệu. Hãy kiểm tra mạng rồi thử lại.';

  @override
  String get connecting => 'Đang kết nối tới máy chủ…';

  @override
  String downloading(int percent) {
    return 'Đang tải danh sách bài: $percent%';
  }

  @override
  String get processing => 'Đã tải xong, đang sắp xếp bài…';

  @override
  String get searchHint => 'Tên, hiệu ứng hoặc mã bài';

  @override
  String closeMatches(String query) {
    return 'Không có lá nào khớp đúng \"$query\". Đây là các tên gần giống:';
  }

  @override
  String get codes => 'Mã bài';

  @override
  String get noCodes =>
      'Chưa có mã bài nào cho lá này. Bài sắp ra thường có mã sau khi phát hành.';

  @override
  String get codesMayMiss =>
      'Danh sách đã lưu trong app. Khi có mạng, app sẽ bổ sung mã mới và ngày phát hành.';

  @override
  String get offlineImages => 'Ảnh offline';

  @override
  String get download => 'Tải';

  @override
  String get downloadImages => 'Tải ảnh offline';

  @override
  String get stopDownload => 'Dừng tải';

  @override
  String offlineProgress(String done, String total) {
    return '$done / $total ảnh';
  }

  @override
  String offlineLeft(String size) {
    return 'còn khoảng $size MB';
  }

  @override
  String offlineTime(String time) {
    return 'còn khoảng $time';
  }

  @override
  String minutes(int count) {
    return '$count phút';
  }

  @override
  String hoursMinutes(int hours, int minutes) {
    return '$hours giờ $minutes phút';
  }

  @override
  String get offlineComplete =>
      'Đã có đủ ảnh của mọi lá. Xem được khi không có mạng.';

  @override
  String offlineConfirm(String count, String size) {
    return 'App sẽ tải ảnh của $count lá còn thiếu, khoảng $size MB. Nên dùng Wi-Fi và giữ app mở. Bạn có thể dừng rồi tải tiếp lúc khác.';
  }

  @override
  String get offlineKeepOpen =>
      'Hãy giữ app mở. Bạn vẫn dùng được các phần khác của app.';

  @override
  String get offlineStopped => 'Đã dừng vì mất kết nối. Ảnh đã tải vẫn còn.';

  @override
  String get offlineBlocked =>
      'Máy chủ ảnh tạm thời từ chối tải. Hãy thử lại sau ít nhất một giờ.';

  @override
  String get offlineNoSpace =>
      'Không lưu được ảnh. Có thể máy đã hết dung lượng.';

  @override
  String offlineFailed(int count) {
    return '$count ảnh chưa tải được. Bấm tải để thử lại.';
  }

  @override
  String resultCount(int count) {
    return '$count lá';
  }

  @override
  String get noResults =>
      'Không có lá nào khớp. Hãy thử ít từ hơn hoặc xóa bộ lọc.';

  @override
  String get filters => 'Bộ lọc';

  @override
  String get apply => 'Xem kết quả';

  @override
  String get sortBy => 'Sắp xếp theo';

  @override
  String get sortNewest => 'Mới công bố';

  @override
  String upcoming(String date) {
    return 'Sắp ra $date';
  }

  @override
  String newCards(int count) {
    return 'Đã thêm $count lá mới.';
  }

  @override
  String dataDate(String date) {
    return 'Dữ liệu ngày $date';
  }

  @override
  String earlyCount(int count, String date) {
    return 'Kèm $count lá vừa lộ từ YAML Yugi (kiểm tra $date)';
  }

  @override
  String get earlyCard =>
      'Lá này vừa được công bố. Tên và hiệu ứng là bản dịch chưa chính thức nên có thể thay đổi. Hình lấy từ Yugipedia, nếu chưa có thì app tự thêm sau.';

  @override
  String get upcomingUndated => 'Sắp ra, chưa rõ ngày';

  @override
  String get sortRelevance => 'Khớp nhất';

  @override
  String get sortName => 'Tên';

  @override
  String get sortLevel => 'Level / Rank / Link';

  @override
  String get cardKind => 'Loại bài';

  @override
  String get all => 'Tất cả';

  @override
  String get monster => 'Monster';

  @override
  String get spell => 'Spell';

  @override
  String get trap => 'Trap';

  @override
  String get monsterFrame => 'Khung Monster';

  @override
  String get ability => 'Khả năng';

  @override
  String get spellTrapType => 'Loại Spell/Trap';

  @override
  String get attribute => 'Attribute';

  @override
  String get monsterRace => 'Chủng loại Monster';

  @override
  String get archetype => 'Archetype';

  @override
  String get levelRange => 'Level / Rank / Link';

  @override
  String get from => 'Từ';

  @override
  String get to => 'Đến';

  @override
  String get banStatus => 'Trạng thái banlist';

  @override
  String releasedOnly(String format) {
    return 'Chỉ bài đã phát hành ở $format';
  }

  @override
  String get forbidden => 'Forbidden';

  @override
  String get limited => 'Limited';

  @override
  String get semiLimited => 'Semi-Limited';

  @override
  String get unlimited => 'Không giới hạn';

  @override
  String get notReleased => 'Chưa phát hành';

  @override
  String get cardInfo => 'Thông tin';

  @override
  String get rulings => 'Ruling';

  @override
  String get passcode => 'Passcode';

  @override
  String treatedAs(String name) {
    return 'Luôn được coi là \"$name\"';
  }

  @override
  String get addToDeck => 'Thêm vào deck';

  @override
  String addedToDeck(String deck) {
    return 'Đã thêm vào $deck';
  }

  @override
  String alreadyThree(String deck) {
    return '$deck đã có đủ 3 lá';
  }

  @override
  String get copyText => 'Sao chép card text';

  @override
  String get copied => 'Đã sao chép';

  @override
  String get noRulingId => 'Lá bài này chưa có trong cơ sở dữ liệu ruling.';

  @override
  String get noRulings => 'Chưa có ruling nào cho lá bài này.';

  @override
  String get rulingsFailed =>
      'Không tải được ruling. Lần xem đầu tiên cần có mạng.';

  @override
  String get qaFailed => 'Không tải được câu hỏi này.';

  @override
  String get cardNotes => 'Ghi chú về lá bài';

  @override
  String qaTitle(int count) {
    return 'Hỏi đáp ($count)';
  }

  @override
  String get question => 'Hỏi';

  @override
  String get answer => 'Đáp';

  @override
  String get japaneseOnly => 'Chỉ có tiếng Nhật';

  @override
  String showMore(int count) {
    return 'Xem thêm (còn $count)';
  }

  @override
  String get rulingSource =>
      'Nguồn: YGOResources, từ cơ sở dữ liệu OCG chính thức. Ruling TCG có thể khác.';

  @override
  String get newDeck => 'Deck mới';

  @override
  String get deckName => 'Tên deck';

  @override
  String get importYdk => 'Nhập .ydk';

  @override
  String get noDecks => 'Chưa có deck nào. Hãy tạo mới hoặc nhập file .ydk.';

  @override
  String get rename => 'Đổi tên';

  @override
  String get duplicate => 'Nhân bản';

  @override
  String copyOf(String name) {
    return '$name (bản sao)';
  }

  @override
  String deleteDeckTitle(String name) {
    return 'Xóa \"$name\"?';
  }

  @override
  String get deleteDeckBody => 'Thao tác này không thể hoàn tác.';

  @override
  String get importEmpty => 'File này không chứa deck.';

  @override
  String importUnknown(int count) {
    return 'Đã bỏ qua $count lá không nhận ra.';
  }

  @override
  String get importFailed => 'Không đọc được file này.';

  @override
  String get exportFailed => 'Không xuất được deck.';

  @override
  String get shareYdk => 'Chia sẻ .ydk';

  @override
  String get saveYdk => 'Lưu .ydk vào máy';

  @override
  String get saved => 'Đã lưu';

  @override
  String get testHand => 'Thử rút bài';

  @override
  String get drawAgain => 'Rút lại';

  @override
  String get emptyMain => 'Hãy thêm bài vào Main Deck trước.';

  @override
  String get addCards => 'Thêm bài';

  @override
  String get addToMain => 'Main/Extra';

  @override
  String get addToSide => 'Side';

  @override
  String get moveToSide => 'Chuyển một lá sang Side';

  @override
  String get moveToMain => 'Chuyển một lá khỏi Side';

  @override
  String get viewCard => 'Xem lá bài';

  @override
  String get emptySection => 'Trống';

  @override
  String deckLegal(String format) {
    return 'Hợp lệ ở $format';
  }

  @override
  String deckIssues(int count, String format) {
    return '$count lỗi ở $format';
  }

  @override
  String issueMainSmall(int count, int limit) {
    return 'Main Deck có $count lá, cần ít nhất $limit';
  }

  @override
  String issueTooLarge(int count, int limit, String section) {
    return '$section Deck có $count lá, tối đa $limit';
  }

  @override
  String issueForbidden(String name) {
    return '$name bị Forbidden';
  }

  @override
  String issueCopies(int count, int limit, String name) {
    return '$name: $count lá, tối đa $limit';
  }

  @override
  String issueNotReleased(String name) {
    return '$name chưa phát hành ở format này';
  }

  @override
  String issueUnknown(String name) {
    return 'Không nhận ra lá $name';
  }

  @override
  String get you => 'Bạn';

  @override
  String get opponent => 'Đối thủ';

  @override
  String get undo => 'Hoàn tác';

  @override
  String get history => 'Lịch sử';

  @override
  String get noHistory => 'Chưa có thay đổi nào.';

  @override
  String get diceAndCoins => 'Xúc xắc và đồng xu';

  @override
  String newDuel(int lp) {
    return 'Duel mới ($lp LP)';
  }

  @override
  String get newDuelTitle => 'Bắt đầu duel mới?';

  @override
  String get newDuelBody => 'LP, lịch sử và đồng hồ sẽ được đặt lại.';

  @override
  String get start => 'Bắt đầu';

  @override
  String get flipOpponent => 'Xoay ngược phần của đối thủ';

  @override
  String get startClock => 'Chạy đồng hồ';

  @override
  String get pauseClock => 'Dừng đồng hồ';

  @override
  String get halve => 'Chia đôi LP';

  @override
  String get lose => 'Trừ LP';

  @override
  String get gain => 'Cộng LP';

  @override
  String get setLp => 'Đặt LP';

  @override
  String get backspace => 'Xóa số';

  @override
  String get dice => 'Xúc xắc';

  @override
  String get coins => 'Đồng xu';

  @override
  String get roll => 'Tung xúc xắc';

  @override
  String get flip => 'Tung đồng xu';

  @override
  String total(int count) {
    return 'Tổng: $count';
  }

  @override
  String headsTails(int heads, int tails) {
    return 'Ngửa $heads, sấp $tails';
  }

  @override
  String get heads => 'Ngửa';

  @override
  String get tails => 'Sấp';

  @override
  String get howMany => 'Số lượng';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get followPhone => 'Theo máy';

  @override
  String get theme => 'Giao diện';

  @override
  String get light => 'Sáng';

  @override
  String get dark => 'Tối';

  @override
  String get defaultFormat => 'Format mặc định';

  @override
  String get cardData => 'Dữ liệu bài';

  @override
  String dataVersion(int count, String version) {
    return 'Phiên bản $version, $count lá';
  }

  @override
  String get checkUpdate => 'Kiểm tra cập nhật';

  @override
  String get upToDate => 'Dữ liệu bài đã là mới nhất.';

  @override
  String get updated => 'Đã cập nhật dữ liệu bài.';

  @override
  String get updateFailed => 'Không cập nhật được. Hãy kiểm tra mạng.';

  @override
  String get storage => 'Dung lượng';

  @override
  String get images => 'Ảnh bài';

  @override
  String get savedRulings => 'Ruling đã lưu';

  @override
  String get clearTitle => 'Xóa dữ liệu này?';

  @override
  String get clearBody => 'App sẽ tải lại khi bạn cần.';

  @override
  String get about => 'Giới thiệu';

  @override
  String get credits =>
      'Dữ liệu và ảnh bài, ảnh set: YGOPRODeck. Ruling và bài của các set: YGOResources. Mã bài, foil, banlist AE và bài vừa lộ: YAML Yugi, Yugipedia. Ảnh bài vừa lộ: Yugipedia. Foil và ngày của các set cũ: YGOJSON.';

  @override
  String get disclaimer =>
      'App không chính thức do người hâm mộ làm. Yu-Gi-Oh!, card text và ảnh bài thuộc về Konami.';

  @override
  String get licenses => 'Giấy phép mã nguồn mở';

  @override
  String get tabSets => 'Set';

  @override
  String get sortReleased => 'Mới phát hành';

  @override
  String get setSearchHint => 'Tên hoặc mã set, ví dụ PASO';

  @override
  String get setsUpcoming => 'Sắp phát hành';

  @override
  String get setsUndated => 'Chưa rõ ngày phát hành';

  @override
  String get setsReleased => 'Đã phát hành';

  @override
  String setCount(int count) {
    return '$count set';
  }

  @override
  String get smallSets => 'Cả set 1–2 lá';

  @override
  String closeSets(String query) {
    return 'Không có set nào khớp đúng \"$query\". Đây là các tên gần giống:';
  }

  @override
  String get noSets =>
      'Không có set nào khớp. Hãy thử một phần của tên, hoặc mã như PASO.';

  @override
  String setProgress(int known, int total) {
    return 'Đã biết $known/$total lá (ước tính)';
  }

  @override
  String get setEstimate =>
      'Ô dấu ? là số chưa công bố. Tổng số lá là ước tính.';

  @override
  String get noRarities => 'Nguồn dữ liệu chưa có foil của set này.';

  @override
  String get rarityUnknown => 'Chưa rõ foil';

  @override
  String get notRevealed => 'Chưa công bố';

  @override
  String get allNumbers => 'Tất cả số';

  @override
  String get mainPart => 'Phần chính';

  @override
  String get numberUnknown => 'Chưa rõ số';

  @override
  String get effectUnknown => 'Hiệu ứng chưa được công bố.';

  @override
  String partOf(String part) {
    return 'Phần $part';
  }

  @override
  String get viewList => 'Xem dạng danh sách';

  @override
  String get viewGrid => 'Xem dạng lưới';

  @override
  String get newInSet => 'Mới';

  @override
  String get reprint => 'Reprint';

  @override
  String get byRarity => 'Theo foil';

  @override
  String get byNumber => 'Theo số';

  @override
  String newAndReprints(int fresh, String region, int reprints) {
    return '$fresh lá mới ở $region, $reprints reprint';
  }

  @override
  String banNext(String date, String status) {
    return 'Từ $date: $status';
  }

  @override
  String get formatHelp =>
      'AE là bản tiếng Anh dành cho châu Á, có banlist và kho bài riêng.';

  @override
  String get installHint =>
      'Để dùng như một app: bấm nút Chia sẻ, chọn “Thêm vào MH chính”, rồi mở bằng icon mới. Nếu chỉ mở trong Safari, deck đã lưu có thể bị xóa sau 7 ngày không dùng.';

  @override
  String get understood => 'Đã hiểu';

  @override
  String applyCount(int count) {
    return 'Xem $count lá';
  }

  @override
  String codeMatches(int count, String query) {
    return '$count lá có mã bắt đầu bằng \"$query\"';
  }

  @override
  String nameMatches(int count, String query) {
    return '$count lá có tên hoặc hiệu ứng chứa \"$query\"';
  }

  @override
  String get clearFilters => 'Xóa bộ lọc';

  @override
  String get pickCard => 'Chọn một lá bài để xem chi tiết ở đây.';

  @override
  String get pickSet => 'Chọn một set để xem các lá bài ở đây.';

  @override
  String get pickDeck => 'Chọn một deck để sửa ở đây.';
}
