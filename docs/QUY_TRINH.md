# Quy trình làm, kiểm và phát hành

Hai repo (web và Godot) đi cùng một đường. File này giống nhau ở cả hai repo.

```
rà mã → lỗi gốc → sửa từ gốc → kiểm → chạy máy chủ → rà lại → các nhóm soát → sửa và cải tiến từ gốc
     → kiểm ba lượt → chủ dự án xem ảnh, đồng ý một lần → link chính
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
- Tin gửi: ảnh, từng lỗi đã báo do đâu và đã hết chưa (kể cả các dòng trong `owed.json`), số đo trước và sau, điều gì **chưa** có trong bản này, rồi một câu hỏi. Không gửi báo cáo kỹ thuật.
- Bản đổi sau khi đã đồng ý, dù một dòng, thì cần ảnh mới và một câu mới. Máy giữ luật này: `release` chỉ nhận đúng mã bản đã duyệt. Vì vậy trong lúc chờ trả lời không gộp thay đổi nào của game vào `main` (sửa ghi chú, bài kiểm thì bản web giữ nguyên mã).

## 1. Một vòng sửa hoặc nâng cấp, theo đúng thứ tự
Làm trên nhánh riêng, lấy `main` mới nhất. Bước sau chỉ bắt đầu khi bước trước xong. Cách làm từng bước: skill `game-root-fix`.

**Chọn cỡ trước** (chủ dự án, 24/12): bước 2 và 3 lúc nào cũng làm. Việc nhỏ chỉ chạy bài kiểm của phần đó. Việc vừa thêm một lượt toàn bộ bài kiểm và một nhóm soát. Chỉ việc lớn hoặc mới (viết lại phần lõi, đổi cảnh cả game, chơi mạng, dữ liệu lưu, gộp nhiều nhánh) mới đi đủ 11 bước, và kiểm ba lượt đúng một lần ở cuối.

| Bước | Làm gì | Xong khi |
|---|---|---|
| 1. Rà mã | đọc hết đường đi của phần bị lỗi, từ dữ liệu tới hình; ghi mã thừa, mã trùng, bản vá cũ còn sót | có danh sách và số đo trước khi sửa |
| 2. Tìm lỗi gốc | làm lỗi hiện lại, hỏi vì sao tới khi không hỏi tiếp được, thử bác bỏ điều mình đoán | nói được một câu: lỗi do đâu, vì sao lần sửa trước không hết; có bài kiểm đỏ vì đúng lỗi đó |
| 3. Sửa từ gốc | sửa ở chỗ sinh ra lỗi, rồi sửa lên các phần dựa vào nó; xoá bản vá cũ trong cùng lần sửa | bài kiểm xanh, mã cũ không còn |
| 4. Kiểm | chốt tự động (mục 2) | xanh |
| 5. Chạy thử máy chủ | `npm run loadtest -- 1000 40 10` ở bản web, có người vào ra giữa ván | không rớt, không sai lượt |
| 6. Rà lại lần nữa | người không viết đoạn mã đó đọc lại toàn bộ thay đổi | không còn mã thừa, đúng tầng trong `KIEN_TRUC.md` |
| 7. Các nhóm soát | thiết kế, độ mượt, trải nghiệm, an ninh, bug, mỗi nhóm trên cùng một bản | mỗi nhóm trả lời Đạt hoặc Không đạt, có bằng chứng |
| 8. Đánh giá, góp ý | điều phối gom lại, bỏ ý trùng, xếp theo hại nhiều hay ít | một danh sách việc |
| 9. Sửa và cải tiến | từng việc quay lại bước 2, vẫn sửa từ gốc | không còn việc phải sửa; sau 3 lượt vẫn còn thì hỏi chủ dự án giữa hai hướng đi |
| 10. Kiểm ba lượt | **lượt 1** chức năng: toàn bộ bài kiểm, từng trò, mọi góp ý cũ; **lượt 2** hình và độ mượt trên máy yếu nhất; **lượt 3** như người chơi thật: đúng gói sẽ phát hành, 10 phút đầu. Làm ở cả hai bản | ba lượt đều đạt. Lượt đỏ mà chỗ sửa nhỏ thì chạy lại lượt đó và phần nó chạm tới; chạm phần lõi thì chạy lại cả ba |
| 11. Chủ dự án duyệt | một câu hỏi, như mục trên | đồng ý thì phát hành |

**Không vá chồng lên.** Dấu hiệu đang vá: thêm điều kiện riêng cho một nhà hay một cây; thêm cờ, thêm hẹn giờ để né lỗi; thêm phần thứ hai làm cùng việc với phần cũ; nới mức cho phép; giữ mã cũ "phòng khi cần". Gặp một dấu hiệu thì dừng, về bước 2.

- Bản sửa **thay** đoạn cũ. Số dòng mã (`git diff --stat`), lệnh vẽ, tam giác và dung lượng tải sau khi sửa không được tăng; phải tăng thì ghi lý do ở `docs/nhom/dieu-phoi.md`.
- Một lỗi bị nhắc lần thứ hai: dừng, tìm lại gốc và thêm bài kiểm cho chỗ đã để lọt. Phần đã sửa 3 lần vẫn lỗi thì viết lại phần đó.

## 2. Chốt tự động (`.github/workflows/ci.yml`)
| Chốt | Đỏ khi |
|---|---|
| rules | luật chơi, dữ liệu lưu, máy chủ sai; tầng code gọi ngược; có dòng lỗi trong log |
| pictures + look | đồ vật bị cắt mất một phần, nhân vật bị che, chữ hoặc nút lòi ra ngoài hay bị đè, màn hình trống, vẽ quá nặng, hoặc hình khác ảnh đã duyệt |
| package (Godot) | không xuất được, hoặc gói xuất ra không mở được |
| smooth | 60 giây đi quanh làng trên máy yếu giả lập bị khựng. Bản khựng vẫn lên được link thử nhưng **không phát hành được** |
| scan | đi quanh từng nhà ở ba hướng camera: mái, tường hay lá phía trước che quá 30% màn hình. Lên được link thử, **không phát hành được** |
| từng trò (Godot, `tests/perf/games.mjs`) | mở trò nào mà đứng hình quá 100 ms (tính cả việc làm ngay lúc bấm) hay còn biên dịch shader, trong ván bị khựng hay nặng quá mức, đi lâu mà bộ nhớ tăng, tiếng trễ quá 50 ms, bài nhạc không chạy |
| nặng lên (`tests/perf/play.mjs`) | số lệnh vẽ, tam giác, shader biên dịch lúc đi, lần chờ card tăng quá mức, đo ở mức nhẹ (máy yếu) và mức cao nhất |

Mức cho phép nằm ở `tests/visual/budget.json`, các chỗ đi chụp ở `tests/visual/tour.json`. Không nới mức để cho qua; mức sai thì sửa ở một commit riêng có ghi lý do. Có lỗi hình mới ở chỗ chưa ai chụp thì thêm chỗ đó vào `tour.json`.

**Cố ý đổi hình:** tải `sheet.jpg` ở mục Artifacts của lần chạy (trái: ảnh đã duyệt, phải: bây giờ). Đúng ý thì đẩy một commit có chữ `[ảnh mới]` lên nhánh: máy chụp lại, lưu ảnh duyệt mới và GitHub hiện trước/sau. Ảnh có lỗi khác thì không được duyệt. Trên `main` không duyệt được.

**Đẹp hay xấu thì chủ dự án quyết**, ở lần hỏi duy nhất của vòng, trước khi lên link chính. Máy và Claude chỉ thấy lỗi. Điều chủ dự án đã chê nằm ở `tests/visual/owed.json`: đọc trước khi làm hình, kể lại khi gửi ảnh, xoá dòng sau khi bản sửa nó đã được đồng ý và phát hành.

## 3. Link thử
`main` xanh thì bản đó tự lên `/thu/`. `/thu/anh.jpg` là bảng ảnh, `/thu/ban.json` ghi mã bản và điều còn vướng. Link chính chưa đổi. Lấy ảnh gửi chủ dự án từ đúng bản này.

## 4. Phát hành và quay lại
- **Phát hành:** Actions → release → số phiên bản, mã bản đã duyệt, đánh dấu đồng ý. Link chính trỏ tới đúng các file vừa thử, không dựng lại. Gói được cất vào Releases.
- **Quay lại:** Actions → rollback (để trống là bản liền trước, hoặc nhập số phiên bản). Quay lại trước, rồi đi từ bước 1.
- Số phiên bản hiện trong Cài đặt của game.
- Bản nào không chứa bản đang ở link chính thì không lên được link thử hay link chính: nhờ vậy một bản vá không bao giờ bị bản sau đè mất.

### Vá an ninh không đổi hình
Lỗ hổng không phải chờ kiểu dáng mới được duyệt (`owed.json`), nhưng **lần nào cũng cần chủ dự án đồng ý**.
1. Tách nhánh từ đúng bản đang ở link chính (mã nằm ở `ban.json` của link chính), chỉ sửa lỗ hổng, kèm bài kiểm. Không ghi lỗ hổng là gì vào tên nhánh, commit hay ghi chú: repo này công khai.
2. Đẩy lên, chờ chốt xanh. Ảnh được so với ảnh đã duyệt của chính bản đang chạy.
3. Chủ dự án đồng ý → Actions → va-an-ninh → tên nhánh, số phiên bản, đánh dấu đồng ý. Máy từ chối nếu nhánh đổi hình, đồ vật, chốt kiểm hoặc chưa xanh.
4. Các bản cũ còn lỗ hổng bị gỡ khỏi trang, kể cả link thử, vì ai biết địa chỉ vẫn mở được. Vì vậy sau bản vá không quay lại bản cũ được, trừ khi nhập rõ số phiên bản; bản vá có lỗi thì làm bản vá mới.
5. Gộp ngay nhánh đó vào `main` (gộp thường, không squash). Chưa gộp thì `main` báo đỏ ở bước lên link thử. Bản vá gấp chỉ bịt lỗ; nguyên nhân gốc đi vào vòng đang làm.

## 5. Luật an toàn
- Không mở game trên máy hay trình duyệt của chủ dự án khi họ chưa đồng ý cho đúng lần đó.
- Không có gì lên link chính khi chủ dự án chưa đồng ý với ảnh của đúng bản đó.
- Máy ảo không thay được máy thật: trước bản lớn, thử trên một điện thoại và một máy tính thật, ghi vào `docs/PLAYTEST.md` của bản web.
