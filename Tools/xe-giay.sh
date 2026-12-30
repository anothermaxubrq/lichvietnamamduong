#!/bin/sh
# Cắt tiếng xé trong App/Sounds từ các bản Max tự thu (Tools/ThuAm).
# Lọc tiếng ù của phòng, giảm ồn nhẹ, vào và ra êm, rồi đưa các lần xé về cùng độ lớn.
# Chạy từ thư mục gốc của dự án: sh Tools/xe-giay.sh
cut() { # số thứ tự, bản thu, bắt đầu, dài, vào, ra (giây)
  out=$(awk "BEGIN{printf \"%.3f\", $4 - $6}")
  pre="highpass=f=220,highpass=f=220,afftdn=nr=14:nf=-48:tn=1,atrim=start=$3:duration=$4,asetpts=PTS-STARTPTS,afade=t=in:d=$5:curve=hsin,afade=t=out:st=$out:d=$6:curve=hsin"
  mean=$(ffmpeg -hide_banner -i "Tools/ThuAm/thu-$2.m4a" -map 0:a:0 -ac 1 -af "$pre,volumedetect" -f null - 2>&1 | sed -n 's/.*mean_volume: \(.*\) dB/\1/p')
  gain=$(awk "BEGIN{printf \"%.1f\", -26 - ($mean)}")
  ffmpeg -v error -y -i "Tools/ThuAm/thu-$2.m4a" -map 0:a:0 -ac 1 -map_metadata -1 \
    -af "$pre,volume=${gain}dB,alimiter=limit=0.35:attack=2:release=40:level=false" -ar 44100 -c:a pcm_s16le "App/Sounds/xe$1.wav"
  echo "xe$1: thu-$2, $4 giây, nâng $gain dB"
}
cut 1 2 1.42 0.62 0.14 0.28
cut 2 3 1.10 0.80 0.22 0.32
cut 3 4 1.18 0.60 0.14 0.28
cut 4 4 3.28 0.58 0.18 0.26
cut 5 5 1.25 0.84 0.20 0.32
