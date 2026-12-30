"""Dựng thử tiếng vò, rơi, gấp và phóng từ chất giấy trong các bản xé Max tự thu (Tools/ThuAm).
Chạy từ thư mục gốc của dự án: python3 Tools/tieng-giay.py
Muốn thay bằng tiếng thu thật: chép đè App/Sounds/<tên><số>.wav, thêm bao nhiêu bản cũng được, đánh số từ 1.
  vo = vò giấy, sot = rơi vào sọt, roi = rơi xuống sàn, gap = gấp một nếp, phong = phóng máy bay,
  viet = nét bút trên giấy"""
import array, math, os, random, re, subprocess, tempfile

RATE = 44100
random.seed(1954)
CUTS = [(2, 1.42, .62), (3, 1.10, .80), (4, 1.18, .60), (4, 3.28, .58), (5, 1.25, .84)]  # như xe-giay.sh

def load(take, start, length):
    chain = f"highpass=f=220,highpass=f=220,afftdn=nr=14:nf=-48:tn=1,atrim=start={start}:duration={length}"
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f"Tools/ThuAm/thu-{take}.m4a", "-map", "0:a:0", "-ac", "1",
                          "-ar", str(RATE), "-af", chain, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = array.array("f"); a.frombytes(raw)
    rms = math.sqrt(sum(x * x for x in a) / len(a))
    return [x / rms for x in a]

paper = [load(*c) for c in CUTS]

def blank(seconds): return [0.0] * int(seconds * RATE)

def grain(out, at, length, gain, rate, attack=.15):
    """Đặt một mẩu tiếng giấy vào chỗ `at`: vào nhanh, tắt dần."""
    src = random.choice(paper)
    n = int(length * RATE)
    begin = random.uniform(.1, .7) * max(1, len(src) - n * rate - 2)
    for i in range(n):
        k, t = int(at * RATE) + i, i / n
        p = begin + i * rate
        j = int(p)
        if not (0 <= k < len(out)) or j + 1 >= len(src): continue
        env = math.sin(math.pi / 2 * t / attack) if t < attack else math.cos(math.pi / 2 * (t - attack) / (1 - attack)) ** 2
        out[k] += gain * env * (src[j] + (src[j + 1] - src[j]) * (p - j))

def ring(out, at, tones, gain, decay):
    """Thành sọt rung khẽ."""
    for f in tones:
        g, ph = gain * random.uniform(.6, 1), random.uniform(0, 6.28)
        for i in range(int(decay * 6 * RATE)):
            k = int(at * RATE) + i
            if k < len(out): out[k] += g * min(1, i / 60) * math.exp(-i / RATE / decay) * math.sin(2 * math.pi * f * i / RATE + ph)

def swish(out, at, length, gain, rate, peak):
    """Một hơi giấy dài, to dần rồi êm lại."""
    src = random.choice([paper[1] + paper[4], paper[4] + paper[2], paper[0] + paper[1]])
    src = src[random.randint(0, len(src) // 3):]
    for i in range(int(length * RATE)):
        t, p = i / (length * RATE), i * rate
        j, k = int(p) % (len(src) - 1), int(at * RATE) + i
        env = math.sin(math.pi / 2 * (t / peak if t < peak else (1 - t) / (1 - peak))) ** 2
        if k < len(out): out[k] += gain * env * src[j]

def crumple():
    out = blank(random.uniform(.42, .55))
    end = len(out) / RATE - .06
    for _ in range(3):  # vài lần siết tay, mỗi lần một cụm nếp gãy
        center = random.uniform(.05, end * .8)
        for _ in range(random.randint(7, 11)):
            grain(out, max(0, random.gauss(center, .05)), random.uniform(.008, .04), random.expovariate(1.1), random.uniform(.7, 1.5), .08)
    swish(out, 0, end, .22, .8, .4)
    return out

def basket():
    out = blank(.55)
    for at, g in [(0, 1.5), (.10 + random.uniform(0, .02), .7), (.19 + random.uniform(0, .03), .35)]:
        for _ in range(5): grain(out, at + random.uniform(0, .02), random.uniform(.02, .06), g * random.uniform(.5, 1), random.uniform(.45, .8), .06)
        ring(out, at, [310, 545, 870, 1240], g * .32, .035)
    return out

def floor():
    out = blank(.32)
    for at, g in [(0, 1.3), (.13, .5)]:
        for _ in range(5): grain(out, at + random.uniform(0, .015), random.uniform(.015, .05), g * random.uniform(.5, 1), random.uniform(.4, .7), .06)
    return out

def crease():
    out = blank(.42)
    swish(out, 0, .32, .8, random.uniform(.75, .95), .55)
    for _ in range(4): grain(out, random.uniform(.24, .31), random.uniform(.015, .04), .9, random.uniform(.9, 1.3), .1)
    return out

def throw():
    out = blank(.6)
    swish(out, 0, .58, 1, .55, .3)
    return out

def save(name, samples, low, mean):
    peak = max(abs(x) for x in samples)
    with tempfile.NamedTemporaryFile(suffix=".raw", delete=False) as f:
        array.array("f", [x / peak * .5 for x in samples]).tofile(f)
    src = ["-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", f.name]
    fade = len(samples) / RATE - .06
    chain = f"highpass=f=160,lowpass=f={low},lowpass=f={low},afade=t=in:d=0.012:curve=hsin,afade=t=out:st={fade:.3f}:d=0.06:curve=hsin"
    log = subprocess.run(["ffmpeg", "-hide_banner", *src, "-af", chain + ",volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
    gain = mean - float(re.search(r"mean_volume: (\S+) dB", log)[1])
    subprocess.run(["ffmpeg", "-v", "error", "-y", *src, "-af", f"{chain},volume={gain:.1f}dB,alimiter=limit=0.35:attack=2:release=40:level=false",
                    "-ar", str(RATE), "-c:a", "pcm_s16le", f"App/Sounds/{name}.wav"], check=True)
    os.unlink(f.name)

# Tiếng xé Max đã ưng có độ lớn trung bình -26 dB; tiếng lặp nhiều thì nhỏ hơn.
for i in range(1, 6): save(f"vo{i}", crumple(), 6500, -30)
for i in range(1, 4): save(f"sot{i}", basket(), 4200, -28)
for i in range(1, 3): save(f"roi{i}", floor(), 3200, -31)
for i in range(1, 4): save(f"gap{i}", crease(), 5500, -30)
for i in range(1, 3): save(f"phong{i}", throw(), 2600, -31)

def pen():
    """Hai nét bút ngắn, nét sau nhẹ hơn."""
    out = blank(.34)
    swish(out, 0, .13, 1, random.uniform(.85, 1.05), .4)
    swish(out, .16, .14, .8, random.uniform(.9, 1.1), .4)
    return out

for i in range(1, 5): save(f"viet{i}", pen(), 3800, -34)
