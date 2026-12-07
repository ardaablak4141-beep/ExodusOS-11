# ExodusOS Marka Rehberi

Tek kaynak: [`branding/tokens.json`](branding/tokens.json) · Görseller: `python3 tools/make-branding.py`

![Marka sayfası](branding/brand-sheet.png)

## 1. Logo

**Resmi logo: düz (flat) vektör sürüm** — `tools/logo.py` ile çizilir, `branding/logo/` altına SVG ve PNG üretir.
Krom/eğimli ilk sürüm (`branding/source/exodus-logo.png`) emekliye ayrıldı.

**Neden düz sürüm:** küçük boyutlarda daha okunur, açık ve koyu zemine ayrı varyant verilebilir, her boyutta keskin (vektör), krom ve yapay zekâ izleri yok, Windows 11'in düz tasarım diline uyuyor ve duvar kağıdıyla aynı.

| Varyant | Dosya | Ne zaman |
|---|---|---|
| Tam logo, koyu zemin | `logo/exodus-logo.svg` | Duvar kağıdı, kurulum, tanıtım |
| Tam logo, açık zemin | `logo/exodus-logo-light.svg` | Beyaz/açık yüzeyler. Kollar yer değiştirir: beyaz kol koyu, siyah kol gri |
| X işareti | `logo/exodus-mark.svg` | 64 px ve üstü |
| X işareti, açık | `logo/exodus-mark-light.svg` | OEM logosu (Ayarlar › Hakkında beyaz kart) |
| Küçük X | `logo/exodus-mark-small.svg` | 16–48 px: kalın yörünge, geniş boşluklar |
| Yazı | `logo/exodus-wordmark.svg` | Yatay şeritler |

**Boşluk:** X yüksekliğinin %25'i. **Siyah kol:** koyu zeminde açık kenar çizgisiyle çizilir, ek ışık gerekmez.

| ✅ Yap | ❌ Yapma |
|---|---|
| SVG'yi kullan, gerekirse PNG'yi `tools/logo.py` ile üret | Eski krom PNG'yi kullanma |
| Zemine uygun varyantı seç (koyu / açık) | Koyu logoyu beyaz zemine koyma (beyaz kol kaybolur) |
| 48 px ve altında küçük X'i kullan | Tam logoyu 160 px altında kullanma |
| Yazıyı görsel olarak kullan | "EXODUS"u bir fontla yeniden yazma |

## 2. Renk

| Token | Hex | Rol |
|---|---|---|
| `void` | `#07050E` | Ana arka plan |
| `surface` | `#0E0C16` | Panel / sayfa zemini |
| `raised` | `#1E1A2C` | Kart, ikon zemini |
| `line` | `#3C3850` | Kenarlık |
| `ink` | `#171719` | Sadece logodaki siyah kol |
| `violet` | `#8A02F9` | Ana vurgu: şekiller, büyük öğeler |
| `indigo` | `#4D00DD` | Işıma, ikincil vurgu |
| `magenta` | `#C828FF` | Koyu zeminde vurgu metni |
| `silver` | `#F0F0F0` | Koyu zeminde birincil metin |
| `steel` | `#C4C3C6` | Koyu zeminde ikincil metin |

## 3. Tipografi

Display: Noto Sans Bold · Gövde: Noto Sans Regular. Logo yazısı özel çizimdir, fontla taklit edilmez.

## 4. Sistem görselleri

| Görsel | Kaynak | Windows'ta yeri |
|---|---|---|
| Masaüstü (varsayılan) | `source/wallpaper.png` | `Web\Wallpaper\Windows\img0.jpg`, `img19.jpg`, `Web\Wallpaper\ExodusOS\exodus.jpg` |
| Kilit ekranı (varsayılan) | `source/lockscreen.png` (silinirse `tools/scene.py` çizer) | `Web\Screen\img100.jpg`, `Web\Wallpaper\ExodusOS\ufuk.jpg` |
| Seçenekler: Gezegen, Dalga, Neon Şehir, Galaksi, Göl | `source/wallpapers/*.png` | `Web\Wallpaper\ExodusOS\` ve `Web\Screen\img101–105.jpg` |
| Temalar (her görsel + slayt gösterisi) | `branding/themes/*.theme` | `Resources\Themes\` |
| OEM logosu | `logo/exodus-mark-light` | Ayarlar › Sistem › Hakkında |
| Kullanıcı resmi | `logo/exodus-mark(-small)` | `ProgramData\Microsoft\User Account Pictures` |

**Kullanıcı nasıl değiştirir:**
- **Masaüstü:** Ayarlar › Kişiselleştirme › Temalar'da "ExodusOS …" temalarından biri, ya da Arka plan › Resim'deki son resimler listesi (ilk 5 seçenek hazır gelir). "ExodusOS Slayt Gösterisi" hepsini 30 dakikada bir döndürür.
- **Kilit ekranı:** Ayarlar › Kişiselleştirme › Kilit ekranı › Resim. Listedeki 6 resmin hepsi ExodusOS görselleridir. Politika ile zorlanmaz; kullanıcı kendi resmini de seçebilir.

**Çözünürlük notu:** Neon Şehir 1000×667 ve kaynakların çoğu 2000 px civarında; 4K ekranda yumuşak görünür. Daha yüksek çözünürlüklü sürümler aynı adla `source/` altına konursa otomatik kullanılır.

**Lisans notu:** Seçenek görsellerinin bir kısmı (özellikle Göl ve Dalga) stok fotoğraf/görsel gibi görünüyor. Kişisel kullanımda sorun yok; ExodusOS'u başkalarıyla paylaşacaksan bu görsellerin kullanım hakkını kontrol et.

---|---|---|
| `wallpaper.jpg` | 3840×2160 | Masaüstü (`img0.jpg`, `img19.jpg`). Kaynak: `branding/source/wallpaper.png` (gezegen + dağlar); silinirse logodan üretilir |
| `lockscreen.jpg` | 3840×2160 | Kilit ekranı. `tools/scene.py` ile çizilir: duvar kağıdıyla aynı dünya (gezegen, dağlar, göl, HUD köşeleri). Üst-orta saat için boş, X işareti sol altta |
| `oemlogo.bmp` | 120×120 | Ayarlar › Sistem › Hakkında |
| `user/*` | 32–448 | Varsayılan kullanıcı resmi |

---

## 5. Tasarım değerlendirmesi (design-critique)

**İlk izlenim:** X ve yörünge güçlü, akılda kalıcı bir işaret. "Çıkış/kaçış" fikri ve oyuncu/performans havası net. En büyük fırsat: küçük boyut ve koyu zemin kullanımı.

| Bulgu | Önem | Durum |
|---|---|---|
| Koyu zeminde X'in siyah kolu kayboluyor | 🔴 Kritik | ✅ Ayırıcı ışıkla düzeltildi |
| Kilit ekranında işaret kaynaktan büyütülüp bulanıklaşıyordu | 🟡 Orta | ✅ Büyütme kaldırıldı |
| Duvar kağıdında doygun mor zemin logonun mor parçalarını yutuyordu | 🟡 Orta | ✅ Zemin koyulaştırıldı |
| 32 px ve altında X okunmuyor, yörünge kayboluyor | 🟡 Orta | ✅ Küçük X varyantı; 16 px hâlâ sınırda |
| Logo raster (PNG), yapay zekâ üretimi izleri var | 🟢 Küçük | ✅ Düz vektör sürüm çizildi |
| Duvar kağıdı kaynağı 1672×941; 4K ekranda 2,3 kat büyütülüyor ve hafif yumuşak görünüyor | 🟢 Küçük | ⏳ 3840×2160 kaynak önerilir |
| İki farklı logo vardı (krom ve düz) | 🟢 Küçük | ✅ Düz sürüm resmi seçildi |
| Yazıdaki mor "E", mor zeminde "E XODUS" gibi okunabiliyor | 🟢 Küçük | Koyu zeminde kullanılarak azaltıldı |

**Görsel hiyerarşi:** Göz önce beyaz X koluna, sonra yörüngeye, sonra EXODUS yazısına gidiyor; doğru sıra. "OS" yazısı çok küçük, 400 px altındaki kullanımlarda okunmuyor.

## 6. Erişilebilirlik (WCAG 2.1 AA, accessibility-review)

Statik görseller için geçerli ölçütler: 1.4.3 metin kontrastı, 1.4.11 grafik kontrastı (≥3:1). Klavye ve ekran okuyucu ölçütleri bu görsellere uygulanmaz.

| Ön plan | Zemin | Oran | Metin (4.5) | Grafik (3.0) |
|---|---|---|---|---|
| Silver | Void | 17.77 | ✅ | ✅ |
| Steel | Void | 11.54 | ✅ | ✅ |
| Magenta | Void | 5.02 | ✅ | ✅ |
| Violet | Void | 3.33 | ❌ sadece büyük metin | ✅ |
| Indigo | Void | 2.28 | ❌ | ❌ sadece dekoratif |
| Ink | Void | 1.13 | ❌ | ❌ → ayırıcı ışık zorunlu |
| Violet | Beyaz | 6.07 | ✅ | ✅ |
| Indigo | Beyaz | 8.90 | ✅ | ✅ |
| Silver | Beyaz | 1.14 | ❌ | ❌ krom yazı sadece kenar çizgisiyle seçiliyor |

**Kurallar:**
1. Koyu zeminde vurgu metni için Violet değil **Magenta** kullan.
2. Indigo sadece ışıma ve dekor içindir; bilgi taşıyan öğede kullanma.
3. Açık zeminde logo kullanılabilir ama Silver yazı zayıf kalır; tercih koyu zemin.

## 7. Sıradaki işler

1. **Sadeleştirilmiş ikon (16–32 px):** Kalın X ve tek parça yörünge, gölge ve krom efekti yok.
2. **Vektör logo:** Kaynağı SVG olarak yeniden çizmek; baskı ve büyük boyutlar için.
3. **Açık zemin varyantı:** Silver yazının yerine Ink yazılı bir logo.
