# Ảnh cho skin Phong cảnh

Bộ này chỉ cần ảnh phong cảnh. Chữ, số, ruy băng và nửa dưới tờ lịch đều do app in, nên trong ảnh không được có chữ, số, logo hay chữ ký.

## Cần gửi gì

- **Bắt buộc:** một ảnh tên `anh`, dùng chung cho tháng nào chưa có ảnh riêng.
- **Nên có:** 12 ảnh `anh-01` tới `anh-12`, theo tháng dương lịch. Có tháng nào gửi tháng đó.
- **Cỡ:** ngang, tỉ lệ 16 : 9 là đẹp nhất, từ 1800 × 1000 trở lên. App giữ cả bề ngang rồi tự cắt theo từng cỡ quanh tâm khai ở `focus` trong `App/Skins/phongcanh/skin.json` (0 là mép trái, 1 là mép phải). Tránh ảnh dọc.
- **Dùng chung:** 12 ảnh này dùng cho cả ba thiết kế. Bloc cắt gần vuông, Tràn viền cắt dọc khoảng 40% bề ngang ảnh, Bưu thiếp giữ gần 4 : 3.
- **Định dạng:** JPG, PNG, WEBP hay HEIC. Ảnh kín, không cần tách nền.
- **Widget** dùng chung ảnh này, lấy phần vuông ở giữa, nên không cần ảnh riêng.

## Vùng phải chừa

Mở `mau-anh.png`: ô cam là chỗ app in chữ. Số ngày rất to nằm giữa ảnh, che gần hết phần giữa. Vì vậy cảnh đẹp nên nằm ở một phần ba dưới và hai bên, phần giữa chỉ nên là núi mờ hoặc trời. Số có viền trắng và bóng, nên ảnh sáng hay tối đều đọc được, nhưng tránh mảng đỏ lớn ngay sau số.

Ảnh chụp thật cũng được, miễn là bạn tự chụp hoặc có quyền dùng để bán. Trước khi bán, bạn nhớ xem điều khoản của AI tạo hình có cho dùng thương mại không.

## Prompt

Mỗi ảnh dán ba đoạn theo thứ tự: phong cách, cảnh của tháng, kỹ thuật. Gợi ý tạo một tháng trước, ưng rồi thì đưa nó làm ảnh tham chiếu cho các tháng sau để cả bộ đồng đều.

### Đoạn phong cách

```text
STYLE: Vivid scenic landscape photograph in the spirit of classic Vietnamese wall calendars. Bright, clean, optimistic colors, natural daylight, great depth, crisp foreground and softly hazy background. Realistic, not surreal, not oversaturated.
```

### Đoạn kỹ thuật, dán cuối mọi ảnh

```text
COMPOSITION AND TECHNICAL: Horizontal 16:9 image, main subject near the center third. Horizon slightly below the middle. Place the richest detail in the lower third and along the left and right edges. Keep the center and the top calm and simple (sky, haze or distant mountains), because a very large red number will be printed over the center and small white text over the top. No large red areas in the center. No people, no faces, no text, letters, numbers, signs, flags, logo, watermark, signature, border or frame. High resolution, full bleed.
```

### Cảnh từng tháng

**`anh-01`**: Đồi mai anh đào Đà Lạt

```text
SCENE: Da Lat highlands in January: rolling hills with wild Himalayan cherry trees in full pink bloom along the lower edge and both sides, pine forest and misty valley behind, soft early morning light.
```

**`anh-02`**: Vườn đào, nương cải vàng Tây Bắc

```text
SCENE: northwest Vietnam in early spring: pink peach blossom trees framing both sides, a valley of yellow mustard flowers in the lower part, limestone mountains in thin mist behind.
```

**`anh-03`**: Hoa ban trắng Điện Biên

```text
SCENE: Dien Bien in March: white bauhinia trees in bloom on the lower slopes and at the sides, green mountains fading into haze, bright clear spring sky.
```

**`anh-04`**: Hoa gạo đỏ bên sông

```text
SCENE: northern Vietnamese countryside in April: a tall red silk-cotton tree at one side, a calm river and green rice fields in the lower part, distant blue hills.
```

**`anh-05`**: Đầm sen Tháp Mười

```text
SCENE: Dong Thap lotus field in May: a wide pond full of pink lotus and large green leaves in the lower part, a small empty wooden sampan, flat horizon, luminous sky.
```

**`anh-06`**: Biển xanh miền Trung

```text
SCENE: central Vietnam coast in June: turquoise bay, white sand and coconut palms at the sides, round basket boats resting on the shore, clear blue summer sky.
```

**`anh-07`**: Vịnh Hạ Long

```text
SCENE: Ha Long Bay in July: limestone islands rising from emerald water at both sides and in the distance, one small junk boat with brown sails low in the frame, soft clouds.
```

**`anh-08`**: Thác và rừng xanh mùa mưa

```text
SCENE: Ban Gioc waterfall in August: wide tiers of white water in the lower half, deep green forest and karst peaks behind, fresh humid air.
```

**`anh-09`**: Ruộng bậc thang lúa chín

```text
SCENE: Mu Cang Chai in September: golden ripe rice terraces curving through the lower half, green mountain ridges behind, warm afternoon light.
```

**`anh-10`**: Mùa thu Hà Nội bên hồ

```text
SCENE: a quiet Hanoi-style lake in October: golden autumn trees leaning in from both sides, still water with reflections, light mist, no buildings.
```

**`anh-11`**: Đồng tam giác mạch Hà Giang

```text
SCENE: Ha Giang plateau in November: fields of pink and lilac buckwheat flowers in the lower half, dark karst mountains behind, cool clear light.
```

**`anh-12`**: Săn mây đồi chè

```text
SCENE: tea hills at dawn in December: neat green tea rows in the lower part, a sea of white clouds in the valley, layered blue mountains, pale winter sunrise.
```

**`anh`** (ảnh chung)

```text
SCENE: gentle Vietnamese countryside at any season: green rice fields and a small river in the lower part, areca palms and bamboo at the sides, soft layered mountains and a bright sky behind.
```
