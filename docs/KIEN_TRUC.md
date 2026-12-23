# Kiến trúc bản Godot

Mỗi tầng chỉ dùng các tầng đứng trước nó. `tools/layers.py` canh việc này.

| Tầng | Thư mục | Việc | Không được |
|---|---|---|---|
| 1 | `scripts/core`, `scripts/games` | luật, điểm, máy chơi | dùng Node, vẽ |
| 2 | `scripts/game` | ghép luật với người chơi và máy | vẽ |
| 3 | `scripts/net` | chơi mạng, cùng giao thức với bản web | có luật riêng |
| 4 | `scripts/render`, `scripts/village` | vẽ, camera, làng | quyết định thắng thua |
| 5 | `scripts/ui` | màn hình, nút, cài đặt | chứa luật |

**Dữ liệu dùng chung hai bản:** `assets/data/village.json` (luật, chỗ đứng), `assets/data/world.bin` (hình cả làng) và `web/camera.js` được xuất từ repo web (`node tools/export-village.mjs`, `node tools/export-world.mjs`). Không sửa tay ở đây. `follow_cam.gd` và `door.gd` làm đúng các phép tính của `camera.js` và `door.js`; `tests/run_tests.gd` so 120 đường đi, `tests/rooms.gd` đi quanh, vào và ra từng nhà.

**Trang web của bản này:** `web/guard.js` (chép từ `src/guard.js` của bản web) và `web/glue.js` được đưa vào `export_presets.cfg` bằng `python3 tools/page_head.py`. Quên chạy thì chốt `rules` đỏ.

**Ánh sáng ở bản trình duyệt:** bộ vẽ nhẹ cộng thẳng các nguồn sáng, quá 1 là cháy trắng. Màn 3D mới phải có trong `budget.json` để được chụp.

**Nợ đang có:** `scripts/village/village_view.gd` quá lớn, nên tách theo việc (dựng làng, dân làng, camera, thời tiết), mỗi lần một phần, ảnh không đổi. Các chỗ gọi ngược ghi ở `tools/layers_debts.txt`, chỉ được giảm (phần lớn hết nợ khi chuyển `ui/style.gd` và `ui/avatar.gd` xuống tầng dưới).
