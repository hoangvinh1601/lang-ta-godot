# Làng Ta – bản Godot 4

Chơi thử trên trình duyệt: https://hoangvinh1601.github.io/lang-ta-godot/ (bản một luồng nên chạy được trên GitHub Pages).

Bản đang thử: https://hoangvinh1601.github.io/lang-ta-godot/thu/ · Kiến trúc: [docs/KIEN_TRUC.md](docs/KIEN_TRUC.md) · Quy trình phát hành: [docs/QUY_TRINH.md](docs/QUY_TRINH.md)

Bản app (Android, iOS, PC) để thương mại của Làng Ta: trò chơi dân gian Việt Nam. Trò đầu tiên: **Caro**, quân là đồ vật làng quê màu xanh và đỏ phải đi tìm trên sân.

Cùng luật, cùng chế độ và cùng máy chủ với bản web: https://github.com/hoangvinh1601/lang-ta-web

## Chế độ chơi
- **Đơn truyền thống**, **Đơn đối kháng**, **Team đối kháng** (2v2, 3v3, 4v4; chỗ trống có máy).
- Trong trò: **PK cá nhân** hoặc **PK theo team**.

## Mở và chạy
1. Cài Godot 4.3 (bản thường, không cần .NET).
2. Godot > Import > chọn `project.godot` > Run (F5).

```bash
godot --headless --path . -s tests/run_tests.gd     # test tự động
godot --headless --path . --fixed-fps 60 -s tests/press.gd   # bấm thật vào từng nút, đếm xu và đồ
godot --headless --path . --fixed-fps 60 -s tests/screens.gd -- 1   # chơi cả game bằng chạm; 0 tới 3: 844x390, 390x844, 1366x768, 1920x1080
godot --headless --path . -s tests/shader_kinds.gd -- --max=12   # quá nhiều loại bề mặt thì báo hỏng
CHROMIUM=<chromium> node tests/perf/play.mjs godot <bản web đã xuất> <thư mục có node_modules>   # báo hỏng khi lúc chơi nặng lên
godot --headless --path . --fixed-fps 60 -- --smoke # chạy thử 1 trận 2v2 với máy rồi thoát
LANGTA_SERVER=ws://localhost:8787 godot --path .    # chơi mạng qua máy chủ thử của bản web
```
Không có `LANGTA_SERVER` (bản trình duyệt: `?server=`) thì không hiện phần chơi mạng. Máy chủ thử nằm ở repo web (`npm run server`), giao thức ở `docs/PROTOCOL.md` bên đó.

## Cấu trúc
```
scripts/core/     luật Caro, chế độ, trận đấu (Dictionary thuần, giống bản web)
scripts/game/     sân đối kháng, bot, local_session (chơi với máy)
scripts/net/      online_session (WebSocket), snapshot (ảnh chụp trận dùng chung)
scripts/render/   bàn giấy, sân 3D, bàn 3D có tay bốc, style (chữ, màu, nút)
scripts/village/  làng: cảnh, camera, dân làng, cửa
scripts/ui/       main (đổi màn), village_screen, game_screen và các trò, page, popup, fit (cỡ màn)
scenes/main.tscn  cảnh khởi động
tests/            run_tests.gd
```
Hình 3D đang dựng bằng khối cơ bản. Sau này có thể thay `item_mesh()` và `chibi()` trong `arena_view.gd` bằng file .glb (Meshy, Tripo3D…) mà không đổi luật.

Xuất bản app: Project > Export, thêm mẫu Android/iOS (cần cài export templates của Godot 4.3).

## Bản Windows (cấu hình cao)
Tải: https://hoangvinh1601.github.io/lang-ta-godot/tai-ve/LangTa-Windows.zip — giải nén, chạy LangTa.exe. Chạy bằng card đồ họa thật (Vulkan), mượt hơn bản trình duyệt.
