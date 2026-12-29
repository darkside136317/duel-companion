# Duel Companion

App cho người chơi Yu-Gi-Oh!: tra card text, xem ruling, tìm kiếm, xem set theo
foil, build deck TCG/OCG/AE, tính LP, tung xúc xắc và đồng xu. Giao diện tiếng Việt
và tiếng Anh.

- **Android 7 trở lên:** file APK.
- **iPhone, iPad, máy tính:** bản web ở
  https://darkside136317.github.io/duel-companion/. Trên iPhone, mở bằng Safari,
  bấm Chia sẻ, chọn "Thêm vào MH chính" rồi mở bằng icon mới.
- **iOS 14 trở lên:** bản IPA, mới thử trên iPhone giả lập và chưa ký.

Tính năng, lịch sử phiên bản và việc còn lại: [PROGRESS.md](PROGRESS.md).

## Chạy và build

```powershell
flutter pub get
flutter test
flutter build apk --release
```

File APK nằm ở `build/app/outputs/flutter-apk/app-release.apk`.

APK đang được ký bằng debug key của máy build. Android chỉ cho cập nhật đè khi
hai APK dùng cùng một key, nên hãy tạo keystore riêng trước khi chia sẻ rộng.

### iOS

Build iOS cần máy Mac có Xcode, nên repo dùng máy Mac của GitHub Actions
(`.github/workflows/ios.yml`). Tác vụ chạy khi đẩy lên nhánh `ios`, hoặc bấm tay ở
tab Actions. Nó mở app thật trên iPhone giả lập, đi qua từng màn hình
(`integration_test/tour_test.dart`), rồi build `DuelCompanion-unsigned.ipa`. Ảnh
chụp và file IPA nằm trong mục Artifacts của lượt chạy.

IPA này chưa ký nên chưa cài lên iPhone được. Muốn cài phải ký bằng một tài khoản
Apple.

### Web

```powershell
python tools/build_web.py --folder duel-companion
```

Kết quả nằm ở `build/web`. `--folder` là thư mục trong địa chỉ trang, bỏ đi nếu trang
nằm ở gốc. Đẩy lên `master` hoặc `web` thì `.github/workflows/web.yml` chạy test,
build rồi đăng lên GitHub Pages. Riêng nhánh `web` còn được thử trên Màn hình chính
của iPhone giả lập (`tools/web_phone`), ảnh chụp nằm trong mục Artifacts. Phần thử
này không chặn việc đăng.

Trình duyệt không có file nên `lib/data/storage_web.dart` làm lại phần `dart:io` mà
app dùng, lưu vào IndexedDB. `web/sw.js` giữ chính app để mở được khi mất mạng.

## Dữ liệu

| Dữ liệu | Nguồn | Lưu trên máy |
|---|---|---|
| Bài, banlist | YGOPRODeck | Toàn bộ, tải lại khi có phiên bản mới |
| Bài vừa lộ, YGOPRODeck chưa có | YAML Yugi | Từng lá, chỉ tải khi có thay đổi |
| Mã bài, foil, ngày của set | Danh sách kèm app; mã mới từ YAML Yugi và YGOResources | Chỉ tải phần mới |
| Banlist AE | YAML Yugi | Kèm app, kiểm tra lại mỗi 6 giờ |
| Kho bài AE | YGOResources | Kèm app, chỉ tải set vừa đổi |
| Ảnh bài, ảnh set | YGOPRODeck | Từng ảnh, tải một lần; bài mới được hỏi lại mỗi tuần |
| Ảnh bài YGOPRODeck chưa có | Yugipedia, tối đa một ảnh mỗi giây | Xóa khi YGOPRODeck có ảnh |
| Ruling | YGOResources | Từng mục đã mở, làm mới khi nguồn thay đổi |

### Lấy dữ liệu bài từ GitHub (không bắt buộc)

`.github/workflows/data.yml` chạy mỗi ngày và đăng `cards.json.gz` cùng
`version.json` lên release tên `data`. Repo phải để public. Build app với:

```powershell
flutter build apk --release --dart-define=DATA_URL=https://github.com/TEN/REPO/releases/download/data
```

App tự chuyển về YGOPRODeck khi không tải được từ GitHub.

## Mã nguồn

- `lib/logic`: tìm kiếm, luật deck, `.ydk`, LP. Không phụ thuộc giao diện.
- `lib/data`: tải và lưu dữ liệu. File `*_device.dart` dùng cho Android và iOS,
  `*_web.dart` dùng cho trình duyệt.
- `lib/screens`, `lib/widgets`: giao diện.
- `lib/l10n/*.arb`: chuỗi giao diện. Chạy `flutter gen-l10n` sau khi sửa.
- `tools/ios_tour.sh`: chạy thử trên iPhone giả lập và chụp màn hình (máy Mac).
- `tools/web_phone/run.sh`: thử bản web trên iPhone giả lập (máy Mac).
- `tools/build_data.py`: tạo dữ liệu cho GitHub, phải khớp với `slimFromApi`
  trong `lib/models/card.dart`.
- `tools/fetch_sets.py`: ghi `tools/set_facts.json`, gồm set AE và ngày phát hành
  mà YAML Yugi không có. Foil AE lấy từ YGOJSON, dự án này dừng từ 10/2025 nên set
  AE mới hơn chưa có foil.
- `tools/build_codes.py`: từ YAML Yugi và file trên, tạo `assets/card_codes.json.gz`
  (mã, foil, ngày của set) và `assets/card_extras.json.gz` (thứ tự công bố, kho bài
  và banlist AE).

Chạy lại hai công cụ `fetch_sets.py` và `build_codes.py` trước khi build bản mới.

App không chính thức. Yu-Gi-Oh!, card text và ảnh bài thuộc về Konami.
