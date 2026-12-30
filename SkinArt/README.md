# Thêm một skin

1. Tạo `App/Skins/<mã>/skin.json`. Chép từ `App/Skins/phongcanh` hoặc `SkinArt/tet/app` rồi sửa; bỏ `layout` thì dùng bố cục trong `App/Skins/chung`.
2. Bỏ hình gốc vào `SkinArt/<mã>/goc`, đặt tên theo `huong-dan-hinh.md`.
3. `Tools/lam-skin.sh nhan <mã>` tách nền, cắt cỡ, nén và chép vào app.
4. `Tools/lam-skin.sh xem <mã>` vẽ thử ra `SkinArt/<mã>/xem-thu.png`. `mau <mã>` vẽ hình mẫu theo bố cục của bộ đó.
5. Thêm mã bán hàng vào `Config/Skins.storekit` để mua thử, và vào App Store Connect khi bán thật.

## Ba biến thể trong một skin

Mỗi skin có ba thiết kế, bán chung một lần và dùng chung hình trong thư mục. Khai ở `variants` trong `skin.json`: mỗi mục có `look` (tên hiện trong app), `id` (mã người dùng đã chọn, đã phát hành thì không đổi) và những phần khác với phần chung như `layout`, `ink`, `paper`, `photo`, `focus`, `veil`. Mục đầu không ghi `id`. Xem mẫu ở `phongcanh`. Không khai `variants` thì skin chỉ có một thiết kế.

## Skin có ảnh tràn viền

Khai báo `photo` trong `skin.json` như bộ `phongcanh`: vùng ảnh cho từng cỡ, tính theo phần của tờ giấy. Hình là `anh-01` tới `anh-12` theo tháng dương, thiếu thì dùng `anh`. Xem `phongcanh/huong-dan-anh.md`.

## Bộ Tết đang cất

Bản đầu chỉ bán Phong cảnh, nên bộ Tết nằm ở `SkinArt/tet/app`, không vào app. Muốn dùng lại:

1. Chuyển thư mục đó thành `App/Skins/tet`.
2. Thêm lại `com.maxubrq.lichvietamduong.skin.tet` vào `Config/Skins.storekit`.
