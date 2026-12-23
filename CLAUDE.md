# Làng Ta, bản Godot

Đọc trước khi sửa: `docs/nhom/dieu-phoi.md` ở repo web (mục tiêu, việc đang làm), `docs/KIEN_TRUC.md` (file nào ở đâu), `docs/QUY_TRINH.md` (đường tới link chính).

- Làm trên nhánh riêng, lấy `main` mới nhất trước khi gộp. `main` xanh thì lên link thử `/thu/`, không lên link chính.
- Phát hành và quay lại chỉ qua workflow `release`, `rollback`, khi chủ dự án đồng ý. Không đẩy tay lên `gh-pages`.
- Kiểm trước khi đẩy: `tools/gate.sh rules`, `tools/gate.sh pictures 0/3 /tmp/anh` (rồi 1/3, 2/3, chạy song song), `tools/gate.sh look /tmp/anh`. Đụng tới hình hay vòng vẽ thì thêm `tools/gate.sh export /tmp/ban` và `tools/gate.sh play /tmp/ban /tmp/muot`. Đặt `GODOT` là đường dẫn Godot 4.3.
- Tự mở `sheet.jpg` ra nhìn. Cố ý đổi hình thì commit có chữ `[ảnh mới]` trên nhánh riêng.
- Sửa lỗi theo 11 bước ở `docs/QUY_TRINH.md`: rà mã, tìm lỗi gốc, sửa từ gốc và xoá bản vá cũ, không thêm điều kiện để né lỗi. Số dòng mã và độ nặng không tăng.
- Không hỏi chủ dự án giữa chừng. Mỗi vòng một câu, khi đã xong: ảnh kết quả và phát hành chung (`docs/QUY_TRINH.md`). `tests/visual/owed.json` là các điều chủ dự án đã chê, đọc trước khi làm hình.
- Không tắt bài kiểm, không nới `tests/visual/budget.json` để cho qua.
- Không mở game trên máy hay trình duyệt của chủ dự án khi họ chưa đồng ý cho đúng lần đó.
- Hai bản web và Godot giữ cùng tính năng, cùng `village.json`, cùng `guard.js`.
- Phong cách hình: khối ít mặt, sạch, nét, sáng ấm. Mô hình và nhạc mới phải ghi nguồn, giấy phép vào `docs/ASSETS.md` của bản web.
