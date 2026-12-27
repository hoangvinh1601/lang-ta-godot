# Kiến trúc bản Godot

Mỗi tầng chỉ dùng các tầng đứng trước nó. `tools/layers.py` canh việc này.

| Tầng | Thư mục | Việc | Không được |
|---|---|---|---|
| 1 | `scripts/core`, `scripts/games` | luật, điểm, máy chơi | dùng Node, vẽ |
| 2 | `scripts/game` | ghép luật với người chơi và máy; đời sống làng (`life.gd`, `jobs.gd`), dữ liệu lưu (`store.gd`) | vẽ |
| 3 | `scripts/net` | chơi mạng, cùng giao thức với bản web | có luật riêng |
| 4 | `scripts/render`, `scripts/village` | vẽ, camera, làng | quyết định thắng thua |
| 5 | `scripts/ui` | màn hình, nút, cài đặt | chứa luật |

**Dữ liệu dùng chung hai bản:** `assets/data/village.json` (luật, chỗ đứng), `assets/data/world.bin` (hình cả làng) và `web/camera.js` được xuất từ repo web (`node tools/export-village.mjs`, `node tools/export-world.mjs`). Không sửa tay ở đây. `follow_cam.gd` và `door.gd` làm đúng các phép tính của `camera.js` và `door.js`; `tests/run_tests.gd` so 120 đường đi, `tests/rooms.gd` đi quanh, vào và ra từng nhà.

**Luật và dữ liệu lưu:** xu, túi, nhà, vườn chỉ đổi trong `life.gd` và `jobs.gd`; màn hình chỉ hỏi và gọi. `store.gd` là chỗ duy nhất mở file lưu, `Life.normalize` làm sạch mọi thứ đọc lên, theo đúng ca mẫu của bản web (`tests/same_as_web.json`). `tools/layers.py` canh cả hai. `tests/press.gd` bấm thật vào từng nút.

**Trang web của bản này:** `web/guard.js` (chép từ `src/guard.js` của bản web) và `web/glue.js` được đưa vào `export_presets.cfg` bằng `python3 tools/page_head.py`. Quên chạy thì chốt `rules` đỏ. Trong trình duyệt, tiếng động và nhạc do trang phát từ các file nằm cạnh trang (`sfx/`, `music/`); Godot 4.3 giữ lại mọi tiếng đã phát, nên đừng trả việc này cho nó. Vật liệu hay chữ chỉ có trong một trò thì khai ở `warm_up.gd` `in_games`, không thì trò đó đứng hình khi mở.

**Lõi Godot cho trình duyệt** là bản tự dựng, chỉ giữ thứ game này dùng: lần mở đầu tải 9,5 MB thay vì 11,6 MB, trong trò mượt ngang bản gốc (mỗi bản đo ba lượt). Dựng bằng việc `loi` (bấm tay, khoảng 15 phút), kết quả nằm ở nhánh `loi`; `.github/godot/action.yml` lấy đúng mã commit và mã kiểm ghi trong đó. Đã bỏ: âm thanh trong lõi (trang web tự phát), video, vật lý mạng, bộ dàn chữ phức tạp, các hàm tên cũ. Cần lại món nào thì bỏ tên nó khỏi danh sách trong `loi.yml` rồi dựng lại.

**Ánh sáng ở bản trình duyệt:** bộ vẽ nhẹ cộng thẳng các nguồn sáng, quá 1 là cháy trắng. Màn 3D mới phải có trong `budget.json` để được chụp.

**Màn hình:** `ui/main.gd` chỉ đổi màn. Làng (`village_screen.gd`) dựng một lần rồi giữ: mở menu hay vào trò thì nó ra khỏi cảnh và dừng, về thì y như lúc đi. Trò chơi ngoài trời (Ném còn, Nhảy dây, Kéo co, bàn 3D) diễn ra ngay trong làng: `yard.gd` (`PLACE`) nói trò nào ở chỗ nào, `village_view.gd` (`lend`, `around`) giữ làng sống quanh đó mà không có bạn, nên không dựng cây hay nền riêng cho sân. Sân Caro đối kháng quá rộng cho sân đình nên có đảo riêng, cùng ánh sáng và chất liệu với làng. Mọi trò dùng khung `game_screen.gd` (nút về, dòng lượt, dòng chỉ cách làm, bảng kết quả) và báo xong bằng một tín hiệu `finished`. Menu dùng `page.gd`, bảng nổi dùng `popup.gd`.

**Tên phím:** viết "(F)", "(Shift)", "(phím cách)" trong chữ rồi đưa qua `render/keys.gd`: người chơi bằng ngón tay không thấy.

**Cỡ màn:** `fit.gd` là chỗ duy nhất quyết định độ to: một đơn vị là một điểm của máy, màn rộng hơn 1280x720 thì to theo. Đặt nút vào mép hay góc bằng `Style.pin`, không tự tính toạ độ. Sân 3D hỏi `yard.gd` (`aim`) để cảnh nằm giữa phần màn không bị nút che. `tests/screens.gd` chơi cả game bằng chạm ở bốn cỡ màn (`tools/gate.sh screens`), màn mới thì thêm một dòng `look` vào đó.

**Nợ đang có:** các chỗ gọi ngược ghi ở `tools/layers_debts.txt`, chỉ được giảm: `local_session` dùng ảnh chụp trận của tầng mạng, và `yard.gd` tự mở thẻ cách chơi.
