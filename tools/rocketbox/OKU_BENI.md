# Rocketbox karakter hattı (Blender 5.3, Python modülü olarak)

Bu araçlar oyunda değil, geliştirme sırasında kullanılır. Godot bunları görmez (`.gdignore`).

1. `pip install bpy==5.3.0 pillow`
2. https://github.com/microsoft/Microsoft-Rocketbox deposunu indir; yollar `rb_common.py` ve `anim_build.py` başında.
3. `secim.txt`: hangi avatar hangi rolde (müşteri/genç/yaşlı/çocuk/kasiyer/bakımcı) ve cinsiyette.
4. Animasyonlar: `python3 anim_build.py kadin` ve `erkek`, sonra `python3 anim_export.py kadin` ve `erkek`
   → `rb_anim_kadin.glb`, `rb_anim_erkek.glb`
5. Karakterler: `python3 avatar_export.py` → `<rol>_<cinsiyet>_NN.glb` (dokular 1024 px)
6. Çıkan `.glb` dosyalarını `assets/models/characters/` içine koy.

Kol hareketleri (sepet tutma, raftan alma, tezgâha bırakma, poşet alma) `anim_build.py` içinde
iki kemikli analitik IK ile Rocketbox'ın yürüme/bekleme/çömelme kayıtlarının üzerine eklenir.
Hedef noktalar (raf katı, tezgâh, stant yüksekliği) dosyanın sonunda; oyundaki ölçülerle eşleşir.
