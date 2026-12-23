# Mô hình 3D tạo bằng Tripo3D (gói miễn phí)

- Tạo ngày 2026-12-21 trên Tripo Studio (tài khoản của chủ dự án), bản AI H2.5 Legacy, bằng mô tả chữ (text-to-3D), texture 2K, không PBR.
- Gói miễn phí: mô hình để Công khai; chủ dự án đồng ý ngày 2026-12-21.
- Giấy phép: trang giá của Tripo3D ghi mô hình gói miễn phí theo CC BY 4.0 (dùng được, kể cả thương mại, nếu ghi công). Ghi công khi phát hành: "3D models made with Tripo AI (tripo3d.ai), CC BY 4.0". Đã ghi trong màn Cài đặt (`CREDITS` ở `scripts/ui/main.gd`), có bài kiểm canh. Kiểm tra lại điều khoản trước khi phát hành.
- File GLB được xuất từ Chrome của chủ dự án (thư mục Tải xuống, tên đuôi .glb). Chép các file vào thư mục này; Godot tự nhập.
- Ảnh xem trước: preview.png.

| File | Nội dung | Số mặt | Ghi chú |
|---|---|---|---|
| langta-chibi-ao-ba-ba.glb | Chibi nam, áo bà ba xanh, nón lá | 11.994 | Bản gốc T-pose, giữ làm mẫu dáng; không nằm trong gói game |
| langta-chibi-nu-ao-ba-ba.glb | Chibi nữ, áo bà ba hồng, tóc hai bím | 12.000 | Bản gốc T-pose, giữ làm mẫu dáng; không nằm trong gói game |
| langta-non-la.glb | Nón lá có quai đỏ | 2.992 | Quân cờ "non-la" |
| langta-am-tra.glb | Ấm trà đất nung | 3.000 | Quân cờ "am-tra" |
| langta-gao-dua.glb | Gáo dừa cán tre | 3.000 | Quân cờ "gao-dua"; cán nằm trong lòng gáo |
| langta-doi-guoc.glb | Đôi guốc mộc quai đỏ | 3.000 | Quân cờ "doi-guoc"; hình còn thô, nên làm lại |

Màu đội: các món là màu tự nhiên; trong game tô thêm màu xanh/đỏ (vòng sáng hoặc nhân màu vật liệu) để phân biệt đội.

## Trong game (cập nhật vòng 13, 2026-12-22)
- Texture đã thu nhỏ còn 512×512 để bản web tải nhanh.
- **Nhân vật trong game là mẫu tự nặn** (`../rig/chibi.glb`, dựng bằng `tools/chibi_build.py`, khoảng 40 giây): giảm mặt hai chibi Tripo làm hở lưới và nhòe ảnh, nên giữ dáng của chúng và nặn lại thành từng mảnh kín (đầu, tóc, 5 bộ áo quần, 4 loại nón, mắt, miệng...), mỗi mảnh một màu, chung một bộ xương và 28 động tác.
  - Thêm kiểu tóc hay áo: thêm một hàm hình dạng và một dòng `add(...)`, chạy lại công cụ, thêm tên vào `scripts/village/people_look.gd` và `src/game/dress.js` của bản web.
- Nón lá: quân cờ Caro đối kháng; còn dùng làm nón cho bé gái trong Godot.
- Ấm trà, gáo dừa, đôi guốc: quân cờ trong Caro đối kháng bản Godot, nhân màu đội.

## Bộ mô hình làng (assets/models/vn, không phải Tripo)
Dựng bằng code trong Blender (tools/village_kit.py), ảnh bề mặt Poly Haven (CC0) làm sáng và ấm lại: nhà ngói, nhà tranh (vào được, có phản, bàn thờ, rương, chum), đình, trường, cổng làng, 4 sạp chợ, giếng, chõng tre, xích đu, gác chuông, cây rơm, rào tre, miếu, lò gốm, sân khấu. Mỗi nhà khoảng 750 mặt; cả bộ khoảng 1 MB.

## Động tác (vòng 14)
Hai chibi được gắn bộ xương 22 xương bằng tools/rig_ual.py (Blender chạy không giao diện). Động tác lấy từ Quaternius Universal Animation Library 1 và 2 (CC0, bản glTF/FBX trên GitHub), chuyển sang chibi theo góc xoay từng xương so với tư thế chữ T: idle, walk, run, sprint, jump, sit, talk, interact-right, pickup, kneel-work, push, dance, swim, crouch, fish, plant, harvest, water, carry, hoe, throw, fold-arms, yes, eat; thêm pull, holding-both, wave, climb đặt tay.

## Animals
- `assets/models/animals/cho.glb`: Shiba Inu by Quaternius (CC0), from the Quaternius animal packs. Walk, Gallop and Idle cycles.

## Font
- `assets/fonts/Nunito.ttf`: Nunito by Vernon Adams and contributors, SIL Open Font License 1.1 (see `assets/fonts/OFL.txt`), from github.com/google/fonts.
