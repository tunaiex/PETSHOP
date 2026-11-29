# Telefon arayüzü: AkvaPazar 📱🐠

TELEFON butonuna basınca artık eski düz liste yerine telefon kasası içinde bir alışveriş uygulaması açılıyor.

## Ne değişti?

| Parça | Açıklama |
|---|---|
| **Telefon kasası** | Siyah çerçeve, kamera deliği, yuvarlak ekran. Üstte saat, gün, para, sinyal ve pil var. |
| **Sol menü** | Balık, Ürün, Mobilya, Dükkân, Personel, Müşteri ve Finans. Seçili sekme turkuaz çizgiyle işaretlenir. |
| **Vitrin** | Her mağazanın üstünde Blender'da render edilmiş bir vitrin görseli (`assets/ui/hero_*.jpg`). |
| **Filtre çipleri** | Balıkta Tatlı su / Tuzlu su / Kaplumbağa / Kara hayvanları. Ürün ve Mobilyada da kendi kategorileri var. |
| **Kartlar** | Blender ikonu, ad, Latince ad, sıcaklık, kaç yer kapladığı, fiyat ve "ucuz ▼ / pahalı ▲ / ürer / yer yok / depo" rozetleri. |
| **Sepet** | "Sepete" deyince karttaki buton − 3 + sayacına dönüşür. Sağdaki sepet toplamı, kalan bakiyeyi ve "Siparişi Ver"i gösterir. Telefonu kapatsan da sepet kalır. |
| **Ödeme** | "Siparişi Ver" para yetiyorsa hepsini tek seferde alır. Yeşil tik animasyonu çıkar, kargo kapıya gelir. |
| **Ekran oranı** | Izgara ekrana göre sütun sayısını değiştirir: 16:9'da 3, 20:9 telefonda 4 sütun olur. Dokunma hedefleri en az 46 px. |

Dükkân, Personel, Müşteri ve Finans sekmeleri eski fonksiyonları kullanıyor, sadece koyu bir uygulama sayfasının içinde gösteriliyor. Oyun mantığına dokunulmadı: `Game.spend`, `Game.order_animals`, `Game.add_delivery` aynen çağrılıyor. Testlerin hepsi geçiyor (204/204).

## Dosyalar

- `scripts/ui/phone.gd` — **PhoneUI**: telefonun tamamı.
- `scripts/ui/phone_icon.gd` — **PhoneIcon**: çizimle yapılan küçük ikonlar (sepet, ev, termometre...). Emoji kullanılmadı, çünkü her Android telefonda aynı görünmeyebilir.
- `scripts/ui/hud.gd` — `open_phone()` artık PhoneUI açıyor; `phone_cart` ve `phone_last_tab` burada tutuluyor.
- `assets/ui/icons/*.png` — 72 Blender ikonu (`fish_<tür>`, `prod_<ürün>`, `furn_<eşya>`).
- `assets/ui/hero_fish.jpg`, `hero_prod.jpg`, `hero_furn.jpg` — vitrin görselleri.
- `tools/blender/icons.py`, `tools/blender/hero.py` — ikon ve vitrinleri yeniden üreten Blender betikleri.
- `tools/telefon_ekran.gd` — telefonun ekran görüntüsünü alan geliştirici aracı.

## Adım adım: kod nasıl çalışıyor?

1. **Açılış:** `hud.open_phone()` bir `PhoneUI` oluşturur ve `_panel` yapar. Böylece ESC/✕ ile kapanma, joystick'in durması gibi eski davranışlar aynen çalışır.
2. **İskelet (`_ready`):** Kasa bir `PanelContainer`. İçinde `HBoxContainer` var: kamera şeridi + ekran. Ekranda üstte durum çubuğu, altta [menü | içerik | sepet] bulunur. Yerleşimi kapsayıcılar (Container) yapar, elle konum vermiyoruz.
3. **Sekme (`show_tab`):** İçerik silinip yeniden kurulur. Mağaza sekmesindeyse vitrin, çipler ve kart ızgarası (`GridContainer`) gelir. Diğer sekmelerde HUD'daki eski `_fill_*` fonksiyonları çağrılır.
4. **Kart:** `_card_shell()` beyaz yuvarlak kutuyu yapar. `_card_image()` gradyan zemini ve ikonu koyar. `clip_children` sayesinde resim kartın yuvarlak köşesinden taşmaz.
5. **Sepet:** `hud.phone_cart` şuna benzeyen bir dizidir: `[{kind:"fish", id:"neon", qty:3}, ...]`. `cart_add()` adedi değiştirir, sonra ızgarayı kaydırma konumunu bozmadan yeniden çizer.
6. **Ödeme (`_checkout`):** Toplam bir kerede `Game.spend` ile düşülür. Her satır için balıksa `order_animals`, ürünse `add_delivery` çağrılır. Ardından `_success()` Tween ile kartı büyütür ve tiki çizer.

> **Neden ızgara genişliğini ekrandan hesaplıyoruz?** İçerikten hesaplanırsa "sütun sayısı değişti → genişlik değişti → sütun sayısı değişti" diye sonsuz bir döngüye girebiliyordu.

## Yeni ikon üretmek (Blender)

```bash
pip install bpy                                   # Blender 5.x Python modülü
godot --headless --path . -s res://tools/ktx_dok_cikar.gd   # KTX2 dokuları PNG'ye çevir
PETSHOP_EXTRA=/release/klasoru python3 tools/blender/icons.py tools/blender/out
python3 tools/blender/hero.py tools/blender/out fish,prod,furn
```

Çıkan PNG'leri `assets/ui/icons/` içine kopyala. Yeni bir balık eklediğinde `fish_<id>.png` adında bir ikon koyman yeterli; ikon yoksa kart otomatik olarak çizilmiş bir yedek ikon gösterir.

## Kullanılan Godot dokümanları

- GUI kapsayıcıları: https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html
- Özel çizim (`_draw`): https://docs.godotengine.org/en/stable/tutorials/2d/custom_drawing_in_2d.html
- StyleBoxFlat: https://docs.godotengine.org/en/stable/classes/class_styleboxflat.html
- Tween: https://docs.godotengine.org/en/stable/classes/class_tween.html
- clip_children: https://docs.godotengine.org/en/stable/classes/class_canvasitem.html#class-canvasitem-property-clip-children
- Çoklu çözünürlük: https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html
