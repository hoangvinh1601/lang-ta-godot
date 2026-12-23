# Quy trình làm, kiểm và phát hành

Hai repo (web và Godot) đi cùng một đường. File này giống nhau ở cả hai repo.

```
nhánh riêng → chốt tự động → gộp vào main → link thử /thu/ → chủ dự án xem ảnh, đồng ý một lần → link chính
                                                                                    rollback ← có lỗi
```

## Chủ dự án chỉ trả lời một lần mỗi vòng
Một vòng là một đợt việc, từ lúc nhận góp ý tới lúc lên link chính. Đội làm xong hết rồi mới hỏi, đúng một câu, kèm ảnh của kết quả cuối ở cả hai bản. Lời đồng ý đó gồm cả việc đưa **đúng bản trong ảnh** lên link chính.

| Đội tự quyết, không hỏi | Hỏi chủ dự án |
|---|---|
| cách làm, mã, kiểm thử, độ nặng, lỗi, gộp nhánh, link thử, thứ tự việc, phát hiện an ninh và cách sửa | ảnh kết quả và phát hành, chung một câu |
| quay lại bản cũ khi bản mới lỗi (báo sau) | bản vá an ninh gấp không đổi hình: một câu riêng, vì nó đi trước vòng đang làm |
| | tiền, giấy phép, điều chỉ chủ dự án làm được trên tài khoản của mình: gom vào cùng câu đó |

- Chỉ hỏi khi mọi chốt đã xanh và đội đã tự soi ảnh. Còn thấy lỗi thì sửa, không gửi.
- Tin gửi: ảnh, đã sửa gì theo lời góp ý (kể từng dòng trong `owed.json`), điều gì **chưa** có trong bản này, rồi một câu hỏi. Không gửi báo cáo kỹ thuật.
- Bản đổi sau khi đã đồng ý, dù một dòng, thì cần ảnh mới và một câu mới. Máy giữ luật này: `release` chỉ nhận đúng mã bản đã duyệt. Vì vậy trong lúc chờ trả lời không gộp thay đổi nào của game vào `main` (sửa ghi chú, bài kiểm thì bản web giữ nguyên mã).

## 1. Làm trên nhánh riêng
Lấy `main` mới nhất, làm trên nhánh, đẩy lên. Sửa lỗi thì viết bài kiểm đỏ vì đúng lỗi đó trước khi sửa.

## 2. Chốt tự động (`.github/workflows/ci.yml`)
| Chốt | Đỏ khi |
|---|---|
| rules | luật chơi, dữ liệu lưu, máy chủ sai; tầng code gọi ngược; có dòng lỗi trong log |
| pictures + look | đồ vật bị cắt mất một phần, nhân vật bị che, chữ hoặc nút lòi ra ngoài hay bị đè, màn hình trống, vẽ quá nặng, hoặc hình khác ảnh đã duyệt |
| package (Godot) | không xuất được, hoặc gói xuất ra không mở được |
| smooth | 60 giây đi quanh làng trên máy yếu giả lập bị khựng. Bản khựng vẫn lên được link thử nhưng **không phát hành được** |
| scan | đi quanh từng nhà ở ba hướng camera: mái, tường hay lá phía trước che quá 30% màn hình. Lên được link thử, **không phát hành được** |
| nặng lên (`tests/perf/play.mjs`) | số lệnh vẽ, tam giác, shader biên dịch lúc đi, lần chờ card tăng quá mức, đo ở mức nhẹ (máy yếu) và mức cao nhất |

Mức cho phép nằm ở `tests/visual/budget.json`, các chỗ đi chụp ở `tests/visual/tour.json`. Không nới mức để cho qua; mức sai thì sửa ở một commit riêng có ghi lý do. Có lỗi hình mới ở chỗ chưa ai chụp thì thêm chỗ đó vào `tour.json`.

**Cố ý đổi hình:** tải `sheet.jpg` ở mục Artifacts của lần chạy (trái: ảnh đã duyệt, phải: bây giờ). Đúng ý thì đẩy một commit có chữ `[ảnh mới]` lên nhánh: máy chụp lại, lưu ảnh duyệt mới và GitHub hiện trước/sau. Ảnh có lỗi khác thì không được duyệt. Trên `main` không duyệt được.

**Đẹp hay xấu thì chủ dự án quyết**, ở lần hỏi duy nhất của vòng, trước khi lên link chính. Máy và Claude chỉ thấy lỗi. Điều chủ dự án đã chê nằm ở `tests/visual/owed.json`: đọc trước khi làm hình, kể lại khi gửi ảnh, xoá dòng sau khi bản sửa nó đã được đồng ý và phát hành.

## 3. Link thử
`main` xanh thì bản đó tự lên `/thu/`. `/thu/anh.jpg` là bảng ảnh, `/thu/ban.json` ghi mã bản và điều còn vướng. Link chính chưa đổi. Lấy ảnh gửi chủ dự án từ đúng bản này.

## 4. Phát hành và quay lại
- **Phát hành:** Actions → release → số phiên bản, mã bản đã duyệt, đánh dấu đồng ý. Link chính trỏ tới đúng các file vừa thử, không dựng lại. Gói được cất vào Releases.
- **Quay lại:** Actions → rollback (để trống là bản liền trước, hoặc nhập số phiên bản). Quay lại trước, tìm nguyên nhân sau.
- Số phiên bản hiện trong Cài đặt của game.
- Bản nào không chứa bản đang ở link chính thì không lên được link thử hay link chính: nhờ vậy một bản vá không bao giờ bị bản sau đè mất.

### Vá an ninh không đổi hình
Lỗ hổng không phải chờ kiểu dáng mới được duyệt (`owed.json`), nhưng **lần nào cũng cần chủ dự án đồng ý**.
1. Tách nhánh từ đúng bản đang ở link chính (mã nằm ở `ban.json` của link chính), chỉ sửa lỗ hổng, kèm bài kiểm. Không ghi lỗ hổng là gì vào tên nhánh, commit hay ghi chú: repo này công khai.
2. Đẩy lên, chờ chốt xanh. Ảnh được so với ảnh đã duyệt của chính bản đang chạy.
3. Chủ dự án đồng ý → Actions → va-an-ninh → tên nhánh, số phiên bản, đánh dấu đồng ý. Máy từ chối nếu nhánh đổi hình, đồ vật, chốt kiểm hoặc chưa xanh.
4. Các bản cũ còn lỗ hổng bị gỡ khỏi trang, kể cả link thử, vì ai biết địa chỉ vẫn mở được. Vì vậy sau bản vá không quay lại bản cũ được, trừ khi nhập rõ số phiên bản; bản vá có lỗi thì vá tiếp.
5. Gộp ngay nhánh đó vào `main` (gộp thường, không squash). Chưa gộp thì `main` báo đỏ ở bước lên link thử.

## 5. Luật an toàn
- Không mở game trên máy hay trình duyệt của chủ dự án khi họ chưa đồng ý cho đúng lần đó.
- Không có gì lên link chính khi chủ dự án chưa đồng ý với ảnh của đúng bản đó.
- Máy ảo không thay được máy thật: trước bản lớn, thử trên một điện thoại và một máy tính thật, ghi vào `docs/PLAYTEST.md` của bản web.
