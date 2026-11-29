#!/usr/bin/env bash
# Reels montajı: ham Godot kaydı + ElevenLabs müzik + seslendirme + yazılar + logo kartı -> 30 sn dikey MP4.
# Kullanım: tools/reels_montaj.sh <klasör>   (klasörde ham.avi, muzik.mp3, ses.mp3 olmalı)
set -e
D="$1"
P="$(cd "$(dirname "$0")/.." && pwd)"
FONT=/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf
[ -f "$FONT" ] || FONT=$(fc-list : file | grep -i "inter" | head -1 | cut -d: -f1)

# 1) Ham görüntü: ilk 2 sn ısınmayı at, 28,2 sn al, hafif renk/kontrast ve keskinlik
ffmpeg -y -loglevel error -ss 2 -i "$D/ham.avi" -t 28.2 \
  -vf "scale=1080:1920:flags=lanczos,eq=contrast=1.06:saturation=1.18:brightness=0.01,unsharp=5:5:0.7,fps=30,format=yuv420p" \
  -an -c:v libx264 -preset medium -crf 17 "$D/sahne.mp4"

# 2) Logo kartı (2 sn): afişten dikey kırpım, kararan alt kısım ve başlık
ffmpeg -y -loglevel error -loop 1 -t 2.4 -i "$P/assets/ui/baslangic_poster.jpg" \
  -vf "scale=-2:1920,crop=1080:1920,eq=brightness=-0.08,
       drawbox=x=0:y=1150:w=1080:h=770:color=black@0.55:t=fill,
       drawtext=fontfile=$FONT:text='AEGEAN PET SHOP':fontsize=104:fontcolor=white:x=(w-tw)/2:y=1290:shadowcolor=black@0.6:shadowx=3:shadowy=3,
       drawtext=fontfile=$FONT:text='ÇOK YAKINDA':fontsize=64:fontcolor=0x4fd1c5:x=(w-tw)/2:y=1440,
       fade=t=in:st=0:d=0.35,fps=30,format=yuv420p" \
  -c:v libx264 -preset medium -crf 17 "$D/kart.mp4"

# 3) Birleştir (sahneler arası yumuşak geçiş)
ffmpeg -y -loglevel error -i "$D/sahne.mp4" -i "$D/kart.mp4" \
  -filter_complex "[0:v][1:v]xfade=transition=fade:duration=0.4:offset=27.8,format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -preset medium -crf 17 "$D/goruntu.mp4"

# 4) Yazılar: seslendirmeyle eşzamanlı alt yazı kartları (sosyal medya stili)
cap() { # başla bitir metin
  echo "drawtext=fontfile=$FONT:text='$3':fontsize=62:fontcolor=white:box=1:boxcolor=black@0.45:boxborderw=26:x=(w-tw)/2:y=h*0.72:enable='between(t,$1,$2)':alpha='min(1,(t-$1)*5)'"
}
F="$(cap 0.4 3.3 'Kendi pet shopunu kur!'),
$(cap 7.0 10.3 'Akvaryumlarını tasarla'),
$(cap 10.3 13.2 'Rengârenk balıklar sat'),
$(cap 13.4 17.3 'Kedi ve köpeklere bak'),
$(cap 17.3 19.6 'Yeni yuvalarına gönder'),
$(cap 19.9 23.5 'Müşterilerle pazarlık et'),
$(cap 23.6 27.4 'Mahallenin yıldızı ol'),
drawtext=fontfile=$FONT:text='AEGEAN PET SHOP':fontsize=46:fontcolor=white@0.9:x=(w-tw)/2:y=110:enable='lt(t,27.8)':shadowcolor=black@0.5:shadowx=2:shadowy=2"
ffmpeg -y -loglevel error -i "$D/goruntu.mp4" -vf "$F" -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p "$D/yazili.mp4"

# 5) Ses: seslendirme cümleleri zamanına yerleşir, müzik alçalır (ducking), sonda kısılır
ffmpeg -y -loglevel error -i "$D/ses.mp3" -i "$D/muzik.mp3" -filter_complex "
 [0:a]atrim=0:1.95,asetpts=PTS-STARTPTS,adelay=400|400[s1];
 [0:a]atrim=3.3:6.6,asetpts=PTS-STARTPTS,adelay=7000|7000[s2];
 [0:a]atrim=7.58:11.45,asetpts=PTS-STARTPTS,adelay=13400|13400[s3];
 [0:a]atrim=12.46:16.1,asetpts=PTS-STARTPTS,adelay=19900|19900[s4];
 [0:a]atrim=17.0,asetpts=PTS-STARTPTS,adelay=27600|27600[s5];
 [s1][s2][s3][s4][s5]amix=inputs=5:normalize=0,volume=1.6,apad=whole_dur=30[vo];
 [vo]asplit[vo1][vo2];
 [1:a]atrim=0:30,volume=0.55,afade=t=out:st=28.8:d=1.2[mu];
 [mu][vo1]sidechaincompress=threshold=0.04:ratio=6:attack=20:release=350[duck];
 [duck][vo2]amix=inputs=2:normalize=0,alimiter=limit=0.95[a]" \
 -map "[a]" -t 30 -c:a aac -b:a 192k "$D/ses_mix.m4a"

ffmpeg -y -loglevel error -i "$D/yazili.mp4" -i "$D/ses_mix.m4a" -map 0:v -map 1:a -t 30 \
  -c:v copy -c:a copy -movflags +faststart "$D/AegeanPetShop_reels.mp4"
echo "Hazır: $D/AegeanPetShop_reels.mp4"
