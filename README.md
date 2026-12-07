# ExodusOS 11

Resmi Windows 11 ISO'sundan, Linux üzerinde, kendi markalı hafif Windows ISO'nu üretir.
İki mod var: **Lite** ve **Superlite**.

![ExodusOS](branding/logo/exodus-logo.png)

> Bu depoda Windows dosyası ya da ISO yoktur. Derlemek için resmi Windows 11 ISO'sunu Microsoft'tan kendiniz indirirsiniz.
> ExodusOS bağımsız bir projedir; Microsoft ile bağlantılı değildir. Windows, Microsoft Corporation'ın ticari markasıdır.

## Marka

Tüm görseller resmi logodan (`branding/source/exodus-logo.png`) üretilir: `python3 tools/make-branding.py`
Renkler, logo kullanımı, kontrast kuralları ve tasarım değerlendirmesi: [BRAND.md](BRAND.md)

| Renk | Hex | Kullanım |
|---|---|---|
| Void | `#07050E` | Arka planlar |
| Ink | `#171719` | X'in siyah kolu |
| Violet | `#8A02F9` | Ana vurgu rengi |
| Indigo | `#4D00DD` | Işıma, ikincil vurgu |
| Magenta | `#C828FF` | Yörünge ucu, highlight |
| Silver / Steel | `#F0F0F0` / `#C4C3C6` | Krom yazı, koyu zeminde metin |

Sistemde: masaüstü ve kilit ekranı, koyu tema, Hakkında sayfasındaki OEM logosu, varsayılan kullanıcı resmi, kurulumdaki sürüm adı.

## Modlar

| | Lite | Superlite |
|---|:-:|:-:|
| Tek sürüm, LZMS sıkıştırma, küçültülmüş boot.wim | ✔ | ✔ |
| Edge, OneDrive, Copilot, Recall, Widgets, Teams, Outlook, Xbox, Bing, Clipchamp vb. yok | ✔ | ✔ |
| Telemetri, reklam, önerilen uygulamalar kapalı | ✔ | ✔ |
| TPM / Secure Boot / RAM / CPU kontrolü yok, Microsoft hesabı zorunlu değil | ✔ | ✔ |
| ExodusOS duvar kağıdı, kilit ekranı, koyu tema, OEM bilgisi | ✔ | ✔ |
| Windows Defender | açık | **kapalı** |
| Windows Update | otomatik | **elle** (otomatik kapalı) |
| Kamera, Fotoğraflar, Ekran Alıntısı | var | yok |
| Kurtarma ortamı (WinRE), hazırda bekletme, arama dizini, hata raporlama | var | yok |
| Microsoft Store, winget, Hesap Makinesi, Not Defteri, Terminal | var | var |

> Superlite'ta antivirüs yoktur ve güvenlik güncellemeleri otomatik gelmez. Oyun/eski PC için uygundur; günlük kullanım ve internette gezinme için Lite önerilir.

## ExodusOS Toolbox

Kurulumdan sonra masaüstünde ve Başlat menüsünde **ExodusOS Toolbox** bulunur (`toolbox/`). Tek pencereden:

| Sayfa | Ne yapar |
|---|---|
| Ana sayfa | Sistem özeti (işlemci, ekran kartı, bellek, disk, Defender/Update durumu) ve hızlı işlemler |
| Uygulamalar | 60+ uygulamayı winget ile sessizce kurar; arama ve hazır paketler (Oyuncu, Temel, Öğrenci, Yayıncı) |
| Bileşenler | Defender, Windows Update (Otomatik/Elle/Kapalı), Edge, OneDrive, Xbox, Fotoğraflar, Kamera, Widgets; .NET 3.5, DirectPlay, WSL, Hyper-V, Sandbox |
| Ayarlar | Gizlilik, Gezgin/görev çubuğu, performans ve oyun ayarları (her biri aç/kapa, geri alınabilir) |
| Görünüm | Duvar kağıdı ve kilit ekranı seçimi, kendi resmin, koyu mod, saydamlık, vurgu rengi |
| Bakım | Geçici dosya temizliği, WinSxS küçültme, DISM/SFC onarımı, ağ ve Update sıfırlama, geri yükleme noktası, tüm uygulamaları güncelleme |

Yeni bir özellik eklemek için `toolbox/catalog.ps1`'e bir öğe eklemek yeter; arayüz katalogdan otomatik oluşur.
Korumalı ayarlar (Defender, Update onarım servisi) TrustedInstaller yetkisiyle değiştirilir. Günlük: `C:\ProgramData\ExodusOS\toolbox.log`.

## Kullanım

1. Windows 11 ISO'sunu Microsoft'tan indir: https://www.microsoft.com/software-download/windows11
2. Araçları kur:
   ```bash
   sudo apt install wimtools p7zip-full genisoimage libwin-hivex-perl
   ```
3. Çalıştır:
   ```bash
   ./build.sh ~/İndirilenler/Win11_24H2_Turkish_x64.iso
   ```
   Script modu, sürümü (varsayılan Pro) ve isteğe bağlı yerel kullanıcı adını sorar.
   Çıktı: `ExodusOS-11-Lite-v1.0.iso` veya `ExodusOS-11-Superlite-v1.0.iso`.

En az 20 GB boş alan gerekir. Sıkıştırma aşaması 10–20 dakika sürebilir.

## Özelleştirme

| Ne | Nerede |
|---|---|
| Kaldırılan uygulamalar, kayıt ayarları | `payload/lite.ps1` (`$remove` listesi) |
| Superlite'ta kapatılan servisler | `payload/superlite.reg` |
| Kurulum otomasyonu | `payload/autounattend.xml` |
| Duvar kağıdı, kilit ekranı, logo | `branding/` — kendi görsellerini koy ya da `python3 tools/make-branding.py` ile yeniden üret |
| Sürüm numarası | `build.sh` içindeki `VERSION` |

## Notlar

- Ürün anahtarı ekranında "Ürün anahtarım yok" diyebilirsin. Lisans, cihazın dijital lisansıyla ya da kendi anahtarınla etkinleşir.
- Kurulum logu: `C:\Windows\Setup\Scripts\lite.log`.
- Yerel kullanıcı adı verirsen şifresiz oluşturulur. İlk girişten sonra şifre koy.
- Önce sanal makinede (VirtualBox / virt-manager) dene.
- **Dağıtım:** Bu araç kişisel kullanım içindir. Değiştirilmiş Windows ISO'larını internette paylaşmak Microsoft lisansına aykırıdır. Paylaşmak istersen ISO'yu değil bu araç setini paylaş; herkes kendi ISO'sunu üretsin.

## Güncellemeler (Windows Update gibi)

Kurulu ExodusOS sistemleri her gün bu depodaki son sürümü denetler; yeni sürüm varsa indirir, doğrular ve
(varsayılan olarak) kendiliğinden kurar, ardından Windows bildirimi gösterir. Toolbox > **Güncelleme** sayfasından
elle denetlenebilir, otomatik kurulum kapatılabilir. Windows'un kendi güncellemeleri yine Windows Update'ten gelir.

Bir güncellemede neler gelir:
- **Toolbox klasörünün tamamı** (Toolbox, ExodusOS Memory, güncelleyicinin kendisi).
- **Sistem dosyaları**: `updates/system-files.txt` eşlemesindeki dosyalardan ISO'dan (`base` etiketi) bu yana değişenler —
  duvar kâğıtları, kilit ekranı, temalar, kullanıcı resimleri, Windhawk stilleri (değişince yeniden uygulanır), kurulum betikleri.
- **Ayar değişiklikleri**: `updates/<sürüm>/migrate.ps1` (SYSTEM olarak çalışır). Birikimlidir: 1.0'dan 1.3'e geçen sistem
  1.1, 1.2 ve 1.3'ün betiklerini sırayla çalıştırır. Kayıt defteri, hizmet, görev gibi her değişiklik buraya yazılır.

Güvenlik: paketin manifesti RSA-3072 ile imzalanır. Gizli anahtar yalnızca geliştiricinin bilgisayarındadır
(`tools/make-signing-key.sh`, `~/.config/exodusos/signing/` — **yedekleyin**); açık anahtar `toolbox/update-key.xml`.
İmzası ya da SHA-256 özeti tutmayan paket kurulmaz. Kurulumda bir adım başarısız olursa Toolbox ve sistem dosyaları
eski hâline döner, kullanıcıya bildirilir ve o sürüm otomatik olarak yeniden denenmez.

Yayınlamak:

```bash
mkdir -p updates/1.1 && $EDITOR updates/1.1/notes.md      # sürüm notları (bildirimde ve Toolbox'ta görünür)
# gerekirse: updates/1.1/migrate.ps1 (ayar değişiklikleri; başarılıysa exit 0)
git add -A && git commit -m "..."                          # değişiklikler işlenmiş olmalı
tools/release.sh 1.1                                       # paketler, imzalar, GitHub'da v1.1 olarak yayınlar
```

Denemek için önce `DRY=1 tools/release.sh 1.1` (yalnızca `work/release/1.1/` üretir).
Yeni ISO derlendiğinde o commit'i `git tag -f base` ile işaretleyin ve etiketi gönderin (`git push -f origin base`).
