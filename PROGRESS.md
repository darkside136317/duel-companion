# Duel Companion: thông tin và tiến độ

Cập nhật: 29/12/2026. Mã nguồn: **1.5.0** (build 8). APK Android mới nhất: **1.4.1**. iPhone
dùng **bản web**, thêm vào Màn hình chính từ Safari:
https://darkside136317.github.io/duel-companion/. Bản IPA cho iOS đã chạy được trên
iPhone và iPad giả lập, chưa ký.

Cách build, nguồn dữ liệu và sơ đồ mã nguồn nằm trong [README.md](README.md).
File này ghi app làm được gì, đã đi tới đâu và còn thiếu gì.

## Thông tin app

| Mục | Giá trị |
|---|---|
| Android | Android 7 trở lên (minSdk 24, targetSdk 36), gồm Android 10 |
| iOS | iOS 14 trở lên, iPhone và iPad |
| Web | Trình duyệt mới; trên iPhone nên dùng iOS 17 trở lên |
| Mã app | `dev.duelcompanion.duel_companion` (Android), `dev.duelcompanion.duelCompanion` (iOS) |
| Công nghệ | Flutter 3.38.3, Dart 3.10.1 |
| Ngôn ngữ | Tiếng Việt, tiếng Anh |
| Cài đặt | Android: file APK, khoảng 54 MB. iOS: IPA khoảng 9 MB, chưa ký. Web: không cần cài |
| Quyền | Chỉ cần Internet |
| Máy chủ riêng | Không có, app lấy dữ liệu thẳng từ các nguồn công khai |
| Test tự động | 175, 7 test lưu trữ chạy trong trình duyệt, cùng bài chạy thử trên iPhone và iPad giả lập |

## Chức năng đã có

**Tìm bài**
- Tìm theo tên hoặc nội dung hiệu ứng, gõ sai chính tả vẫn ra tên gần giống.
- Cùng một ô nhận cả mã bài (`LOB-001`, `PASO`) và passcode. Chữ vừa có trong tên
  vừa là đầu mã thì app hiện dòng để chuyển qua lại.
- Chọn nhanh Monster, Spell, Trap; mỗi bộ lọc đang bật là một chip có nút bỏ.
- Trang bộ lọc báo trước số lá sẽ hiện. Kết quả xem dạng danh sách hoặc lưới.
- Lọc theo loại bài, Attribute, chủng loại, Archetype, Level/Rank/Link, banlist.
- Sắp xếp theo Mới công bố (mặc định), Mới phát hành, khớp nhất, tên, ATK, DEF,
  Level.

**Trang lá bài**
- Card text, banlist của TCG, OCG và AE, ngày phát hành.
- Mọi mã bài từng in ở ba vùng, kèm foil. Bấm vào tên set để mở set.
- Ruling và hỏi đáp, bấm được vào tên bài trong ruling.

**Set**
- Tìm set theo tên hoặc mã, lọc TCG/OCG/AE, chia sắp phát hành và đã phát hành.
- Xem bài theo foil hoặc theo số, dạng lưới hoặc danh sách, lọc Mới/Reprint.
- Set chưa công bố đủ hiện ô "?" ở các số còn thiếu.

**Deck**
- Main, Extra, Side; kiểm tra luật và banlist theo TCG, OCG hoặc AE.
- Nhập, lưu và chia sẻ file `.ydk`; thử rút bài đầu trận.

**Duel**
- Tính LP cho hai người, có lịch sử, hoàn tác và đồng hồ.
- Tung tối đa 6 xúc xắc và 10 đồng xu.

**Cài đặt**
- Ngôn ngữ, giao diện sáng/tối, format mặc định.
- Tải ảnh offline, kiểm tra cập nhật, xóa ảnh và ruling đã lưu.

**Bố cục theo màn hình**
- Dưới 600 px: thanh điều hướng ở dưới. Từ 600 px: thanh ở cạnh trái, từ 1200 px có
  tên ở bên cạnh icon.
- Khi phần nội dung rộng từ 840 px: danh sách bên trái, lá bài, set hoặc deck đang mở
  ở bên phải; bộ lọc mở thành khung bên phải.
- Màn hình ngang: phần LP của hai người nằm cạnh nhau.

## App tự cập nhật thế nào

Có bài mới thì không cần cài lại app, chỉ cần có mạng.

- **Bài và banlist:** app tự kiểm tra khi mở hoặc quay lại, cách nhau ít nhất một
  giờ. Kéo danh sách xuống để kiểm tra ngay.
- **Bài vừa lộ:** lấy từ YAML Yugi khi YGOPRODeck chưa có, rồi tự chuyển sang bản
  YGOPRODeck. Deck đang dùng lá đó vẫn giữ đúng lá.
- **Hình của bài vừa lộ:** lấy từ Yugipedia, tối đa một ảnh mỗi giây. Khi
  YGOPRODeck có hình, app chuyển sang hình đó và xóa hình tạm.
- **Hình "SAMPLE":** với bài ra trong 120 ngày, app hỏi lại mỗi tuần.

## Lịch sử phiên bản

| Bản | Ngày | Nội dung chính | Test |
|---|---|---|---|
| 1.0.0 | 22/12/2026 | Tra bài, ruling, deck, LP, xúc xắc, đồng xu, song ngữ | 47 |
| 1.0.0 (sửa) | 25/12/2026 | Chạy được trên BlueStacks; sửa lỗi đứng app khi gõ tìm kiếm | 52 |
| 1.1.0 | 25/12/2026 | Bài mới nhất đứng đầu, tự cập nhật dữ liệu | 57 |
| 1.2.0 | 25/12/2026 | Tải ảnh offline, tìm gõ sai, mã bài TCG/OCG | |
| 1.3.0 | 25/12/2026 | Bài vừa lộ từ YAML Yugi | 108 |
| 1.3.1 | 25/12/2026 | Sửa tên gói bị thiếu ở tab Mã bài | 110 |
| 1.4.0 | 25/12/2026 | Xếp theo ngày công bố, tab Set, format AE | 139 |
| 1.4.1 | 26/12/2026 | Tự lấy hình cho bài mới, hiện bài chưa có hiệu ứng, sửa số đếm của set chưa lộ hết | 158 |
| 1.5.0 | 29/12/2026 | Bố cục mới cho màn hình rộng, làm lại phần tìm kiếm và bộ lọc | 175 |

## Bản iOS

Dùng chung toàn bộ giao diện và dữ liệu với bản Android. Phần làm riêng cho iOS:

- Ảnh, dữ liệu bài và ruling không vào bản sao lưu iCloud vì tải lại được; deck và
  cài đặt thì có (`ios/Runner/AppDelegate.swift`).
- Bàn phím số của iPhone không có nút đóng, nên chạm ra ngoài ô là bàn phím đóng.
- App chỉ hiển thị màn hình dọc.

Repo để public nên GitHub không tính tiền các lượt chạy trên máy Mac. Một lượt thử
đầy đủ mất khoảng 15 phút.

## Bản web

Dùng chung giao diện và dữ liệu với bản Android. Những điểm khác:

- **Dữ liệu nằm trong trình duyệt.** App mở bằng icon ở Màn hình chính có dữ liệu
  riêng, không dùng chung deck với Safari. Trang chỉ mở trong Safari có thể bị xóa
  dữ liệu sau 7 ngày không dùng, nên app có dòng nhắc thêm vào Màn hình chính.
- **Tự cập nhật.** Bản mới được tải ngầm khi mở app, lần mở sau sẽ dùng.
- **Tải ảnh offline** chỉ hiện trên Safari. Chrome tính mỗi ảnh khoảng 8 MB vào dung
  lượng của trang nên sẽ hết chỗ; Safari chỉ tính khoảng 0,1 MB.
- **Chữ Nhật trong ruling** cần tải font lần đầu, vài giây đầu có thể hiện ô vuông.
- **Ảnh ngừng được lưu khi đã dùng 80% dung lượng**, để deck luôn còn chỗ lưu.

## Đã kiểm tra tới đâu

| Nơi thử | Kết quả |
|---|---|
| Test tự động | 175 test đạt, thêm 7 test lưu trữ của bản web trong Chrome |
| iPhone 17, iPad Air (giả lập, iOS 26.5) | Đi qua mọi tab với dữ liệu thật, đều đạt |
| Bản web trên Chrome | Đi qua mọi tab, cỡ iPhone 17 và iPhone SE, cả khi mất mạng; đã thử lại trên địa chỉ thật |
| Bản web trên Safari (iPhone 17 giả lập) | Trang mở được, thêm được icon vào Màn hình chính; chưa đi qua các màn hình |
| BlueStacks (Android 9) | Bản 1.4.1 chạy tốt, không văng |
| realme 5s (Android 10) | Mới thử bản 1.0.0 đầu tiên; các bản sau chưa thử |

**Chưa kiểm tra trên máy thật**
- Bản web trên iPhone: mở bằng icon, bàn phím, mất mạng, chia sẻ file `.ydk`.
- Mọi phần của bản iOS: iPhone giả lập chỉ chạy được bản debug, và chưa thử iOS cũ
  hơn 26.5, máy màn hình nhỏ, nhập file `.ydk` hay tải ảnh offline.
- Bản 1.1.0 trở đi trên Android 10, gồm cả phần sửa lỗi đứng app khi tìm kiếm.
- Tab Set và ảnh đã lưu khi mất mạng.
- Bố cục 1.5.0: mới thử trong Chromium với dữ liệu mẫu và bằng test tự động.
- Thay hình "SAMPLE" và chuyển từ hình tạm sang hình YGOPRODeck. Hai phần này mới
  chỉ có test tự động.

## Hạn chế đã biết

- **Foil của set AE:** set từ tháng 10/2025 chưa có dữ liệu, app ghi rõ điều này.
- **Tổng số lá của set chưa lộ hết** là ước tính.
- **Ảnh set:** nhiều set nhỏ và set AE không có ảnh; một số set dùng ảnh bản TCG.
- **Set AE mới:** app nhận ra qua một địa chỉ chưa có tài liệu của YGOResources.
  Nếu địa chỉ này đổi, dữ liệu có sẵn vẫn dùng được nhưng set mới không tự hiện.
- **Hình từ Yugipedia:** họ có thể chặn vì app chưa ghi thông tin liên hệ. Khi đó
  app ngừng hỏi 6 giờ và hiện ô màu có tên lá bài.
- **Ruling** là của OCG, ruling TCG có thể khác.

## Việc tiếp theo

- [ ] Build APK 1.5.0 rồi thử trên điện thoại Android 10, cả khi tắt mạng.
- [ ] Thử bản web trên iPhone thật.
- [ ] Tùy chọn: ký bản IPA bằng Apple ID miễn phí (phải cài lại mỗi 7 ngày) hoặc
      Apple Developer (99 USD mỗi năm, chia sẻ qua TestFlight).
- [ ] Tạo keystore riêng trước khi chia sẻ rộng. APK đang ký bằng debug key; đổi
      key sau này thì người dùng phải gỡ app cài lại và mất deck.
- [ ] Tìm nguồn foil cho set AE mới.
- [ ] Thêm thông tin liên hệ công khai vào `httpHeaders` khi có, để Yugipedia
      không chặn.
- [ ] Tùy chọn: lấy dữ liệu bài từ GitHub (`DATA_URL`).

## Lưu ý khi sửa code

- Giữ Flutter 3.38.3, chưa thử với bản mới hơn. Khi build iOS bằng Xcode 27 thì
  cần Flutter 3.41 trở lên hoặc tự chuyển sang `UIScene`, nếu không app không mở.
- Đổi dữ liệu lưu trong `slimFromApi` thì tăng `slimSchema`
  (`lib/models/card.dart`) và sửa `tools/build_data.py` cho khớp.
- Đổi dữ liệu lưu của bài vừa lộ thì tăng `_format`
  (`lib/data/early_card_source.dart`).
- Trang wiki và API của Yugipedia từ chối đọc tự động, chỉ dùng máy chủ ảnh.
- Không lấy dữ liệu từ MyCard (moecube.com, moenext.com): `robots.txt` của họ cấm.
- Repo là public: không đưa mật khẩu, khóa ký hay thông tin cá nhân vào.
- Không dùng `dart:io` trực tiếp trong `lib` (trừ file `*_device.dart`), hãy dùng
  `lib/data/files.dart` để bản web cũng chạy được.
- Việc nặng thì chạy trong `inBackground` và gọi `pause()` trong vòng lặp. Trình
  duyệt không có luồng riêng, thiếu nó thì màn hình bị khựng.
- Mở lá bài, set hoặc deck bằng `openPage` (`lib/widgets/two_pane.dart`) để màn hình
  rộng hiện nó cạnh danh sách.
- Không đưa email hay thông tin cá nhân vào `User-Agent`.
