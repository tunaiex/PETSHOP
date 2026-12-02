#!/usr/bin/env bash
# Hikâyeli tanıtım videosunun montajı: ham Godot kaydı (tools/tanitim.gd) + ElevenLabs müzik +
# seslendirme + alt yazılar + logo kartı -> 30 sn dikey MP4 (1080x1920).
# Kullanım: tools/tanitim_montaj.sh <klasör>   (klasörde ham.avi, muzik.mp3, ses.mp3, son.mp3 olmalı)
# son.mp3: oyunun adıyla kapanış cümlesi ("My Little Petshop. Kendi pet shopunu kur!")
#
# Zaman çizelgesi (sn):  0 araba · 3.6 kapı · 7.0 akvaryum duvarı · 10.0 tatlı su yakın ·
#   13.0 resif yakın · 16.0 müşteriler · 19.0 vitrin akvaryumu · 22.0 kasa · 25.6 geniş · 27.8 logo
set -e
D="$1"
P="$(cd "$(dirname "$0")/.." && pwd)"
FONT=/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf
[ -f "$FONT" ] || FONT=$(fc-list : file | grep -i "inter" | head -1 | cut -d: -f1)
[ -n "$FONT" ] || FONT=$(fc-list : file | grep -i "bold" | head -1 | cut -d: -f1)

# 1) Ham görüntü: ilk 4 sn ısınmayı at, 28.2 sn al, renk/kontrast ve keskinlik
ffmpeg -y -loglevel error -ss 4 -i "$D/ham.avi" -t 28.2 \
  -vf "scale=1080:1920:flags=lanczos,eq=contrast=1.07:saturation=1.2:brightness=0.01,unsharp=5:5:0.6,fps=30,format=yuv420p" \
  -an -c:v libx264 -preset medium -crf 17 "$D/sahne.mp4"

# 2) Logo kartı
ffmpeg -y -loglevel error -loop 1 -t 2.4 -i "$P/assets/ui/baslangic_poster.jpg" \
  -vf "scale=-2:1920,crop=1080:1920,eq=brightness=-0.08,
       drawbox=x=0:y=1150:w=1080:h=770:color=black@0.55:t=fill,
       drawtext=fontfile=$FONT:text='MY LITTLE PETSHOP':fontsize=104:fontcolor=white:x=(w-tw)/2:y=1290:shadowcolor=black@0.6:shadowx=3:shadowy=3,
       drawtext=fontfile=$FONT:text='KENDİ PET SHOPUNU KUR':fontsize=58:fontcolor=0x4fd1c5:x=(w-tw)/2:y=1440,
       fade=t=in:st=0:d=0.35,fps=30,format=yuv420p" \
  -c:v libx264 -preset medium -crf 17 "$D/kart.mp4"

# 3) Birleştir
ffmpeg -y -loglevel error -i "$D/sahne.mp4" -i "$D/kart.mp4" \
  -filter_complex "[0:v][1:v]xfade=transition=fade:duration=0.4:offset=27.8,format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -preset medium -crf 17 "$D/goruntu.mp4"

# 4) Alt yazılar (seslendirmeyle eşzamanlı)
cap() {
  echo "drawtext=fontfile=$FONT:text='$3':fontsize=60:fontcolor=white:box=1:boxcolor=black@0.45:boxborderw=26:x=(w-tw)/2:y=h*0.74:enable='between(t,$1,$2)':alpha='min(1,(t-$1)*5)'"
}
F="$(cap 0.5 3.0 'Günaydın! Dükkânı açma vakti'),
$(cap 3.8 7.0 'Bambaşka bir dünya'),
$(cap 7.2 11.0 'Yemyeşil akvaryumlar'),
$(cap 11.2 14.8 'Tatlı sudan resife'),
$(cap 16.1 18.8 'Müşteriler geliyor'),
$(cap 19.2 21.4 'Akvaryumlarını tasarla'),
$(cap 22.4 25.2 'Kasada sıra var!'),
drawtext=fontfile=$FONT:text='MY LITTLE PETSHOP':fontsize=46:fontcolor=white@0.9:x=(w-tw)/2:y=110:enable='lt(t,27.8)':shadowcolor=black@0.5:shadowx=2:shadowy=2"
ffmpeg -y -loglevel error -i "$D/goruntu.mp4" -vf "$F" -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p "$D/yazili.mp4"

# 5) Ses: cümleler çekimlerine yerleşir (ElevenLabs kelime zamanları), müzik alçalır, sonda kısılır
ffmpeg -y -loglevel error -i "$D/ses.mp3" -i "$D/muzik.mp3" -i "$D/son.mp3" -filter_complex "
 [0:a]atrim=0.0:2.45,asetpts=PTS-STARTPTS,adelay=500|500[s1];
 [0:a]atrim=2.58:5.70,asetpts=PTS-STARTPTS,adelay=3800|3800[s2];
 [0:a]atrim=5.80:9.66,asetpts=PTS-STARTPTS,adelay=7200|7200[s3];
 [0:a]atrim=9.70:13.12,asetpts=PTS-STARTPTS,adelay=11200|11200[s4];
 [0:a]atrim=13.16:15.68,asetpts=PTS-STARTPTS,adelay=16100|16100[s5];
 [0:a]atrim=15.72:17.70,asetpts=PTS-STARTPTS,adelay=19200|19200[s6];
 [0:a]atrim=17.78:20.24,asetpts=PTS-STARTPTS,adelay=22400|22400[s7];
 [2:a]asetpts=PTS-STARTPTS,adelay=26300|26300[s8];
 [s1][s2][s3][s4][s5][s6][s7][s8]amix=inputs=8:normalize=0,volume=1.6,apad=whole_dur=30[vo];
 [vo]asplit[vo1][vo2];
 [1:a]atrim=0:30,volume=0.55,afade=t=out:st=28.8:d=1.2[mu];
 [mu][vo1]sidechaincompress=threshold=0.04:ratio=6:attack=20:release=350[duck];
 [duck][vo2]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
 -map "[a]" -t 30 -c:a aac -b:a 192k "$D/ses_mix.m4a"

ffmpeg -y -loglevel error -i "$D/yazili.mp4" -i "$D/ses_mix.m4a" -map 0:v -map 1:a -t 30 \
  -c:v copy -c:a copy -movflags +faststart "$D/MyLittlePetshop_tanitim.mp4"
echo "Hazır: $D/MyLittlePetshop_tanitim.mp4"
