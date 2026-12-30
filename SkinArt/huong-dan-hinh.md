# Hình cho skin Lịch Việt

Bạn chỉ cần vẽ hoặc tạo hình to, đặt đúng tên rồi gửi. Tách nền, cắt cỡ, nén nhẹ và chia cỡ cho widget thì công cụ của app lo.

App tự in mọi chữ và số, nên trong hình không được có chữ, số, logo hay chữ ký.

Mỗi skin có ba thiết kế, nhưng cả ba dùng chung một bộ hình bên dưới, nên bạn không phải vẽ gấp ba. App tự đổi cách xếp, màu giấy và cỡ hình cho từng thiết kế. Hai hình bắt buộc là đủ để dựng cả ba; càng nhiều hình nên có thì ba thiết kế càng khác nhau rõ.

## 1. Danh sách hình

| Tên file | Dùng ở đâu | Tỉ lệ | Nên gửi cỡ | Nền | Cần không |
|---|---|---|---|---|---|
| `nen-dung` | Khung viền của tờ lịch trong app | dọc 1 : 1,42 (gần 2:3) | 1200 × 1704 trở lên | xanh dương phẳng | **Bắt buộc** |
| `hinh` | Hình chính: widget nhỏ, và mọi chỗ thiếu hình riêng | vuông | 1200 × 1200 | xanh dương phẳng | **Bắt buộc** |
| `nen-vuong` | Khung viền widget nhỏ và lớn | gần vuông 1 : 1,05 | 1200 × 1260 | xanh dương phẳng | Nên có |
| `nen-ngang` | Khung viền widget vừa | ngang 2,14 : 1 | 1500 × 700 | xanh dương phẳng | Nên có |
| `hinh-xuan` | Tháng Chạp, Giêng, Hai, Ba âm | ngang 2 : 1 | 1600 × 800 | xanh dương phẳng | Nên có |
| `hinh-ha` | Tháng Tư, Năm, Sáu âm | ngang 2 : 1 | 1600 × 800 | xanh dương phẳng | Nên có |
| `hinh-thu` | Tháng Bảy, Tám, Chín âm | ngang 2 : 1 | 1600 × 800 | xanh dương phẳng | Nên có |
| `hinh-dong` | Tháng Mười, Mười Một âm | ngang 2 : 1 | 1600 × 800 | xanh dương phẳng | Nên có |
| `hinh-tet` | Mùng 1 tới mùng 7 Tết | vuông | 1200 × 1200 | xanh dương phẳng | Nên có |
| `hinh-t2` … `hinh-t7`, `hinh-cn` | Hình riêng cho từng thứ, hợp với skin meme | vuông hoặc ngang 2 : 1 | 1200 trở lên | xanh dương phẳng | Tùy chọn |

- **Thiếu hình nào** thì app lùi về `hinh`; thiếu khung của widget thì widget chỉ có màu giấy.
- **Định dạng:** PNG, JPG, WEBP hay HEIC đều được. File có sẵn nền trong suốt thì càng tốt, khỏi cần nền xanh.
- **Mặt sau tờ lịch** luôn là giấy trắng mờ, không cần hình.
- **Máy bay giấy và cục giấy vò** tự lấy từ tờ lịch, không cần vẽ riêng.

## 2. Vùng phải chừa

Mở ba file `mau-nen-dung.png`, `mau-nen-vuong.png`, `mau-nen-ngang.png`, đặt làm lớp dưới khi vẽ rồi tắt đi trước khi xuất.

- **Ô cam** là chỗ app in chữ và số: để trống.
- **Ô xanh** là chỗ đặt `hinh…`: để trống khi vẽ khung, hình đó gửi riêng.
- **Đường đỏ đứt** là mép ngoài của khung viền. Công cụ sẽ tự kéo khung cho khớp đường này.
- Viền nên mảnh, dày khoảng 3% bề ngang. Bạn thích viền dày hơn thì cứ vẽ, app dời chữ vào trong được.

## 3. Màu

- **App tự đổi màu giấy theo thứ:** đỏ, xanh lam, nâu, xanh lá, tím, cam, xanh cổ vịt. Vì vậy hình phải nổi trên cả bảy màu đậm này. Màu vàng, kem và trắng ngà là an toàn nhất.
- **App tự in màu chữ** (bộ Tết là vàng nhũ `#FAD680`) và hai dải câu đối.
- **Hình giữ nguyên màu bạn vẽ.** Bạn muốn hình chỉ một màu và tự nhuộm theo mực thì nói mình bật.
- **Không dùng xanh dương rực `#0000FF` trong hình**, vì đó là màu để tách nền.

## 4. Prompt

Mỗi lần tạo một hình, dán theo thứ tự: **đoạn phong cách**, rồi **đoạn riêng của hình**, rồi **đoạn kỹ thuật**. Prompt viết bằng tiếng Anh vì đa số AI tạo hình hiểu tốt hơn. Gợi ý tạo `hinh-xuan` trước, ưng rồi thì đưa nó làm ảnh tham chiếu phong cách cho các hình sau để cả bộ đồng đều.

### Đoạn phong cách: bộ Tết

Muốn làm skin khác thì chỉ thay đoạn này và nội dung từng hình.

```text
STYLE: Traditional Vietnamese Lunar New Year woodblock-print and paper-cut ornament, as printed in metallic gold ink on dyed ceremonial paper. Flat shapes with crisp hand-carved edges, slightly irregular line weight, fine engraved inner lines. Limited palette: warm antique gold (#FAD680) as the main color, pale cream (#FFF1C9) for highlights, small accents of vermilion (#E2452F). No gradients, no 3D, no glow, no drop shadow. Elegant, festive, nostalgic, like a mid-20th-century tear-off calendar.
```

### Đoạn kỹ thuật: dán cuối mọi hình

```text
TECHNICAL: Isolated artwork on a perfectly flat, uniform, solid pure blue background, hex #0000FF, edge to edge, including every empty area inside the artwork. No texture, no vignette, no gradient, no shadow on the background. Do not use blue anywhere in the artwork. Sharp clean edges. Absolutely no text, letters, numbers, Chinese characters, calligraphy, logo, watermark or signature. High resolution.
```

### `nen-dung` (bắt buộc)

```text
SUBJECT: An empty ornamental border frame for a vertical calendar page. A thin double-line border runs close to all four edges, with small notched corners decorated with a compact cloud-and-peach-blossom motif. The border is slim, about 3 percent of the image width, corner ornaments no larger than 8 percent of the width. The entire inside of the frame is completely empty flat blue background. Perfectly symmetrical, straight front view.
FORMAT: Portrait, aspect ratio 5:7 (or 2:3 if 5:7 is unavailable). The frame fills the whole image with a small even margin.
```

### `hinh` (bắt buộc)

```text
SUBJECT: One single five-petal peach blossom seen from the front, with fine stamens and two small leaves. Bold and simple so it stays readable at the size of a fingertip. Centered.
FORMAT: Square, aspect ratio 1:1. The motif fills about 85 percent of the image.
```

### `nen-vuong`

```text
SUBJECT: The same empty ornamental border frame, redrawn for an almost square page. A thin double-line border close to all four edges, small notched corners with the same compact cloud-and-peach-blossom motif. Border thickness about 3 percent of the image width. The entire inside of the frame is completely empty flat blue background. Perfectly symmetrical, straight front view.
FORMAT: Square, aspect ratio 1:1. The frame fills the whole image with a small even margin.
```

### `nen-ngang`

```text
SUBJECT: The same empty ornamental border frame, redrawn for a wide horizontal page. A thin double-line border close to all four edges, small notched corners with the same compact cloud-and-peach-blossom motif. Border thickness about 2 percent of the image width. The entire inside of the frame is completely empty flat blue background. Perfectly symmetrical, straight front view.
FORMAT: Landscape, aspect ratio 2:1 (or 16:9 if 2:1 is unavailable). The frame fills the whole image with a small even margin.
```

### `hinh-xuan`

```text
SUBJECT: A horizontal branch of peach blossom in early spring, five or six open flowers, several round buds and a few young leaves, the branch rising gently from lower left to upper right.
FORMAT: Landscape, aspect ratio 2:1. The branch spans about 90 percent of the width, nothing cropped at the edges.
```

### `hinh-ha`

```text
SUBJECT: A summer lotus pond group: one large open lotus flower in the center, one closed bud on a tall stem, two round lotus leaves seen from the side.
FORMAT: Landscape, aspect ratio 2:1. The group spans about 90 percent of the width, nothing cropped at the edges.
```

### `hinh-thu`

```text
SUBJECT: Three autumn chrysanthemums side by side, a large one in the center and two smaller ones, layered narrow petals, notched leaves at the base.
FORMAT: Landscape, aspect ratio 2:1. The group spans about 90 percent of the width, nothing cropped at the edges.
```

### `hinh-dong`

```text
SUBJECT: Three slender bamboo stalks in winter with clear joints and drooping clusters of pointed leaves, evenly spaced across the image.
FORMAT: Landscape, aspect ratio 2:1. The group spans about 90 percent of the width, nothing cropped at the edges.
```

### `hinh-tet` (năm Mùi là con dê)

```text
SUBJECT: A cheerful standing goat in side view, traditional folk paper-cut style, curved ridged horns, short beard, spiral and cloud patterns carved into its body, a tiny peach blossom beside its front hoof. Friendly and dignified.
FORMAT: Square, aspect ratio 1:1. The goat fills about 85 percent of the image, all legs and horns fully visible.
```

## 5. Kiểm trước khi gửi

- Trong hình không có chữ hay số nào, kể cả chữ giả mà AI hay chèn.
- Nền là một màu xanh phẳng, không có bóng đổ dưới hình.
- Hình không bị cắt cụt ở mép.
- Thu hình nhỏ lại bằng đầu ngón tay vẫn nhận ra được, nhất là `hinh`.
- Công cụ tạo hình bạn dùng cho phép bán sản phẩm có hình đó. Mỗi nơi một điều khoản, bạn xem lại trước khi dùng cho skin bán tiền.
