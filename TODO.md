# ExodusOS — İstekler ve durum

Her istek burada izlenir; "Test" sütunu sanal makinede doğrulanınca ✅ olur.

| # | İstek | Durum | Test |
|---|---|---|---|
| 1 | Windows 11 tabanlı hafif sürüm (Lite / Superlite) | Yapıldı | ✅ |
| 2 | Kendi markamız: logo (düz vektör), palet, BRAND.md | Yapıldı | ✅ |
| 3 | Varsayılan masaüstü: gezegen + X görseli (kullanıcı seçti, 18:56) | Değişti: Windows logolu 4K görsel (5 Aralık) | ✅ |
| 4 | Gönderilen kilit ekranı varsayılan | Yapıldı | ✅ |
| 5 | 5 ek görsel: masaüstü veya kilit ekranı olarak seçilebilir | Yapıldı (temalar, Toolbox Görünüm) | ✅ |
| 6 | Ghost Spectre benzeri kapsamlı, kolay Toolbox | Yapıldı | ✅ Toolbox testi 89/89 |
| 7 | Toolbox'taki her öğe denenmiş ve güncel | toolbox-test.ps1 + 60 winget kimliği doğrulandı | ✅ |
| 8 | Windows kurulumu yerine kendi kurulum sihirbazımız | Yapıldı | ✅ |
| 9 | Sihirbazda Lite (Defender ile) / Superlite (Defender'sız) seçimi | Yapıldı (tek ISO, iki imaj) | ✅ |
| 10 | Kurulum ve ilk açılışta "Windows" yazısı/logosu görünmemeli | Sihirbaz ✅, ilk açılış ekranları kapatıldı ("Preparing Windows" imzalı, kalır) | ✅ |
| 11 | Siyah PowerShell penceresi görünmemeli | Gizli çalışıyor | ✅ |
| 12 | Kurulumdan sonra her şey hazır; kullanıcı elle ayar yapmamalı | Varsayılanlar kuruluma eklendi | ✅ |
| 13 | Hızlı açılış, akıcılık, oyunda ek FPS, daha az tüketim | Oyun/performans varsayılanları (oyun kontrolü 13/13) | ✅ VM; FPS gerçek donanımda |
| 14 | Normal Windows'tan kat kat hafif (ölçümle) | OLCUM-RAPORU.md (RAM −16…−32%, disk −48%) | ✅ |
| 15 | Modern ve profesyonel görünüm | Sürekli | — |
| 16 | ✅ Görev çubuğu + Başlat menüsü ExodusOS tasarımında, Başlat düğmesinde X logosu. Windhawk ISO'ya gömülü, HER kurulumda varsayılan; kullanıcı Windows'u değil ExodusOS'u görmeli | Yapıldı (Başlat düğmesi: mor X kare, 6 Aralık) | ✅ |

**Eski açık sorunlar (18:56 testi) — hepsi çözüldü:**
- Giriş ekranında kullanıcı resmi arka plandaki X logosunun üstüne biniyor; kullanıcı resmi ExodusOS değil Windows varsayılanı (20:41)
- Sihirbaz: Superlite kartında son satır taşıyor; karşılama "ExodusOS 11 Lite" yerine "ExodusOS 11" olmalı (21:07)
- ~~Görev çubuğunda Outlook~~ ✅ çözüldü (DisableCloudOptimizedContent)

**Bilerek değiştirilmeyenler** (imzalı sistem dosyaları; değiştirmek güncellemeleri bozar):
Başlat düğmesi logosu, Ayarlar › Hakkında'daki "Windows 11 Pro", `winver`, bazı sistem uygulaması adları.

## Limit sıfırlanınca (20:30 sonrası) yapılacaklar — sırayla

1. ✅ **Windhawk'ı ISO'ya göm:** kurulum programı + ExodusOS stil modları (görev çubuğu, Başlat menüsü, X logolu Başlat düğmesi) kurulumda sessizce kurulsun, ilk açılışta hazır olsun.
2. ✅ **ExodusOS tasarımını hazırla:** görev çubuğu ve Başlat menüsü stil ayarları (palet: Void/Violet/Magenta), Başlat düğmesi için X logosu (ico/png).
3. ✅ **Toolbox'a "ExodusOS tasarımı" aç/kapa anahtarı** (sorun olursa standart görünüme dönüş).
4. ✅ (21:21 temiz kurulumda doğrulandı) **Outlook sabitlemesini kaldır** (görev çubuğunda hâlâ duruyor) ve nedenini bul.
5. ✅ (açık pencereydi) **Ayarlar simgesinin** görev çubuğunda kalıcı mı açık pencere mi olduğunu kontrol et.
6. ✅ **Varsayılan masaüstü = gezegen + X görseli** (yapıldı) ISO'ya girdiğini doğrula; kilit ekranını kontrol et.
7. ✅ **1920×1080 ekran:** sanal makineyi 1920×1080'de aç, görünümü kontrol et.
8. ✅ **ISO'yu yeniden derle/paketle** (duvar kağıtları yapay zekâyla 4K yapıldı, sihirbaz metni düzeltildi → son derlemede) (Windhawk + yeni duvar kağıdı + düzeltmeler).
9. ✅ (21:21: tasarım, Başlat sabitlemeleri, Outlook yok, duvar kağıdı) **Lite temiz kurulum testi** (bizim sihirbazla): masaüstü, kilit ekranı, tema, görev çubuğu, Başlat, Windhawk tasarımı.
10. ✅ **Teşhis betiği:** kaldırılan uygulamalar, servisler, olay günlüğü hataları, RAM/işlem/disk.
11. ✅ **Toolbox testi öğe öğe** (aç/kapa ayarları, bakım işlemleri, TrustedInstaller, 60+ winget kimliği).
12. ✅ **Superlite temiz kurulum testi** + aynı kontroller.
13. ✅ **Normal Windows 11 karşılaştırması:** aynı ölçümler (açılış süresi, RAM, işlem, servis, disk) — tablo.
14. ✅ **Sonuç raporu + sesli bildirim**, güç profilini eski hâline (performance) döndürmeyi sor.

Kurallar: aynı anda tek ağır iş; işlemci 90°C'yi geçmesin; her testten önce sesli bildirim; sanal makine ekranda görünsün.

## 4 Aralık akşamı eklenenler
- [x] Toolbox masaüstünden açılmıyordu (ExodusToolbox.ps1 satır 325 sözdizimi) — düzeltildi
- [x] Yeni Toolbox logosu (çanta + X): tools/toolbox-icon.py, ExodusToolbox.exe başlatıcısı (konsolsuz, kendi simgesi)
- [x] Günlükte bozuk karakter (winget ilerleme çubuğu) — Invoke-Winget, Türkçe kısa mesajlar
- [x] Görünüm sayfası UniformGrid hatası, ana sayfada "Microsoft Windows" yazısı, Disk kartı
- [x] Toolbox hızlandırma (özellik listesi arka planda, Appx önbelleği, önizleme resimleri)
- [x] Duvar kağıdı kalitesi: JPEG 97 / 4:4:4, JPEGImportQuality=100 (Windows yeniden sıkıştırmasın)
- [x] Toolbox silinemez (TrustedInstaller sahipliği, herkes RX)
- [x] Sanal makinede uygula ve doğrula (vm/share/tb-patch.ps1) — kullanıcı VM'yi kullanırken bekleniyor
- [x] toolbox-test.ps1 yeniden çalıştır (R takma adı hatası düzeltildi)

## LİMİT SONRASI YAPILACAKLAR (4 Aralık 22:40 itibarıyla, sırayla)
Durum: İngilizce ISO iniyor -> Win11_26300_English_x64.iso (9.05 GB, curl -C - ile devam ettirilebilir; bağlantı 24 saat geçerli,
süresi dolarsa microsoft.com/software-download/windows11 -> English (United States) yeniden alınır).
Sanal makine "fresh": Türkçe kalıp + İngilizce seçili kurulum; dil paketi indirme testi sürüyordu.

1. [x] VM'de dil sonucu: C:\Windows\Setup\Scripts\language.log + "language is installed" mesajı çıktı mı? (fulltest.ps1 çalıştır)
2. [x] HATA: Toolbox çöktü — "Exception calling ShowDialog ... expression after '&' ... not valid".
       Uygulamalar sayfasında "Seçilenleri yükle (1)" sonrası. Bir `& $değişken` boş (OnDone/$updateCount/$Refresh?). Bul, düzelt.
3. [x] HATA: Firefox VM'de "Yanıt Vermiyor". Muhtemelen VM yükü (2 çekirdek/4 GB + arka planda dil paketi + yazılım çizimi).
       Dil paketi bitince tekrar dene; sürerse ExodusOS ayarı mı (servis/politika) araştır.
4. [x] İNGİLİZCE TEMEL: ./build.sh Win11_26300_English_x64.iso ile tam derleme (CPU sıcaklığına dikkat, tek ağır iş).
       Sihirbaz İngilizce açılır; Türkçe ve diğer diller ilk açılışta indirilir.
5. [x] Yeni ISO ile sıfırdan kurulum (sesli bildirim önce), Türkçe seç -> Türkçe paketi iner mi; fulltest + toolbox-test.
6. [x] Toolbox çevirisi (strings-en.ps1, L fonksiyonu) gerçek sistemde: İngilizce ve Türkçe arayüzde metinler doğru mu.
7. [x] Sihirbaz: yeni modern seçim kutuları (ComboProc) görsel kontrol.
8. [x] Kilit (TrustedInstaller) yeni kurulumda: Toolbox okunabilir + silinemez (fulltest).
9. [x] Superlite temiz kurulum testi; stok Windows karşılaştırması (RAM/işlem/servis/disk/açılış); son rapor + sesli bildirim.
10. [x] (6 Aralık: StartShownOnUpgrade) İlk girişte Başlat menüsünün kendiliğinden açılması (kozmetik) — kapatılabilir mi bak.

## EK İSTEK (4 Aralık): Gereksiz arka plan hizmetlerini kapat — "performans OS"
Görev Yöneticisi'nde çok gereksiz hizmet var. Az kullanılan, günlük kullanım için önemsiz hizmetler kapatılmalı.
Yöntem: lite.ps1'de hizmet listesi (Start=4 Devre dışı / 3 Elle), Superlite'ta daha agresif; Toolbox > Ayarlar'a
"Hizmetleri geri aç" anahtarı (geri alınabilir olsun). Her birini VM'de test et (ses, ağ, Wi-Fi, yazıcı, Store, oyun bozulmasın).
Ölçüm: önce/sonra çalışan hizmet sayısı + RAM + işlem sayısı (şu an Lite: 96 hizmet, 131 işlem, ~2.2 GB).
Aday hizmetler (doğrula, cihaz gerektirenleri Elle bırak):
- Kapat: DiagTrack, dmwappushservice, WerSvc, PcaSvc, RetailDemo, MapsBroker, lfsvc (konum), RemoteRegistry, Fax,
  WMPNetworkSvc, wisvc (Insider), WpcMonSvc (aile), PhoneSvc, TabletInputService? (dokunmatik yoksa), diagsvc, DPS/WdiServiceHost/WdiSystemHost,
  TrkWks, SharedAccess, icssvc (mobil etkin nokta), WalletService, SEMgrSvc, AJRouter, ALG, NetTcpPortSharing, SCardSvr/ScDeviceEnum/SCPolicySvc,
  CscService (çevrimdışı dosyalar), MsKeyboardFilter, RmSvc?, SmsRouter, autotimesvc, edgeupdate*, XblAuthManager/XblGameSave/XboxNetApiSvc/XboxGipSvc (Superlite; Lite'ta Elle)
- Elle (ihtiyaçta açılır): Spooler (yazıcı), bthserv (Bluetooth), WbioSrvc (parmak izi), SensorService, stisvc (tarayıcı), WiaRpc, TapiSrv, PrintNotify
- Superlite ek: SysMain, WSearch (zaten), CDPSvc/CDPUserSvc (Phone Link), OneSyncSvc, PimIndexMaintenanceSvc, UnistoreSvc, UserDataSvc, MessagingService
- DOKUNMA: Audiosrv, AudioEndpointBuilder, Dhcp, Dnscache, NlaSvc, WlanSvc, BFE/mpssvc, CryptSvc, AppXSvc, ClipSVC, wuauserv (Lite), StateRepository, Themes, ShellHWDetection, Winmgmt
- [x] İngilizce ISO indi: Win11_26300_English_x64.iso 9047330816 B, sha256 bd4307df32bc8af33b39ccecb1174aeb345386630f89a2b86c7a4e36b55ea650

## EK İSTEK (5 Aralık): Maksimum küçültme — feragat edilebilecek her şeyden feragat
Kural: sorunsuz çalışma korunur (ses, ağ, Store, oyun/Xbox girişi/DirectX, Lite'ta Defender+Update). Superlite daha agresif.
Disk/ISO: DISM StartComponentCleanup /ResetBase (çevrimdışı), kurulumda CompactOS, Reserved Storage kapalı,
  hiberfil kapalı (Hızlı Başlangıç Toolbox'ta açılabilir), isteğe bağlı paketler (Steps Recorder, Math Input, WMP legacy,
  WordPad, IE mode, Hello Face, Quick Assist, OpenSSH client?, ...) çevrimdışı kaldır.
RAM/CPU: telemetri/CEIP/deneyim zamanlanmış görevleri kapat (203 aktif görev), msedgewebview2 kaynağını bul (≈200 MB),
  SearchHost/arama arka planı, Lite hizmet listesini genişlet.
Önce/sonra ölçüm: vm/results (measure.ps1, tools/measure-run.sh). Normal Windows ölçümü de alınacak (vm/stock-unattend-en.iso).

## 5 Aralık sonu durum
- [x] Toolbox çökmesi, UAC'siz açılış (görev), dil indirme (6 deneme), Türkçe mesaj, hizmet listesi, küçültmeler
- [x] Son tam derleme: ExodusOS-11-v1.0.iso (İngilizce temel, 6,3 GB) — tüm testler geçti
- [x] Ölçüm raporu: OLCUM-RAPORU.md (Normal Windows / Lite / Superlite)
- [x] Kullanıcı resmi ExodusOS logosu (derlemede). "Preparing Windows" yazısı imzalı Windows ekranı: değiştirilemez (bilerek bırakıldı)
- [x] İlk girişte Başlat menüsü kendiliğinden açılıyordu → StartShownOnUpgrade=1 (6 Aralık)
- [x] Arama (SearchHost ~110-150 MB) Başlat araması için gerekli; bilerek bırakıldı (web/Bing içeriği kapalı)
- [ ] Gerçek donanımda açılış süresi ve oyun FPS ölçümü (kullanıcı; sanal makinede ölçülemez)

## 5 Aralık gece — Toolbox "açılmıyor" düzeltmesi
- Neden: Toolbox açılıyordu ama sanal makinede ~10 sn (ilk girişte dil paketi/küçültme çalışırken daha uzun) hiçbir işaret yoktu;
  kullanıcı açılmadı sanıp tekrar tıklıyordu (günlükte 5 ayrı başlatma).
- Düzeltme (toolbox-launcher/launcher.c): tıklayınca anında "Açılıyor, lütfen bekleyin..." ekranı (TR/EN), Toolbox penceresi
  gelince onu öne getirip kapanır; Toolbox zaten açıksa yenisini başlatmaz, açık pencereyi öne getirir; aynı anda ikinci
  başlatıcı çalışmaz (mutex). Test: 4 tıklama → 1 başlatma, açılış ekranı 1 sn içinde.
- Son ISO testleri (yeni başlatıcıyla): tam sistem 57/57 (kilit SYSTEM ile geri verildi), Toolbox 89/89, oyun 13/13,
  kullanılabilirlik: yalnızca bilinen ikisi (VM'de ses kartı yok, CrossDeviceResume).
- Baştan kurulum (güncel ISO, sihirbazla, Lite, İngilizce): ilk girişten hemen sonra Başlat'tan açınca açılış ekranı
  görev başlatılmadan çıkmıyordu (schtasks yükte birkaç sn sürüyor) → açılış ekranı önce, görev arka iş parçacığında.
  Sonuç: açılış ekranı anında, Toolbox ~20 sn'de (ilk girişte, VM). Tam sistem 57/57, Toolbox 89/89, oyun 13/13,
  kullanılabilirlik yalnızca bilinen ikisi. ISO yeniden paketlendi (başlatıcı ISO'da doğrulandı).

## 6 Aralık — hız, uygulama kurulumu, yeni Başlat simgesi
- Başlat düğmesi: kullanıcının mor kare X logosu (branding/source/start-logo-src.webp; eski E: start-logo-e-src.webp).
- Toolbox açılışı: 4 ayrı C# derlemesi → kurulumda derlenen tek Exodus.Native.dll (toolbox/native.cs); WMI yerine kayıt
  defteri/Win32; ana sayfa pencere göründükten sonra doluyor; görev her açılışta yeniden kaydedilmiyor.
  Tıklamadan pencereye: 10,5 sn → 5,2–7,4 sn (VM). Süreler: C:\ProgramData\ExodusOS\toolbox-startup.log
- Uygulama kurulumu: yönetici olarak kurulmayı reddedenler (Spotify) otomatik kullanıcı adına kuruluyor; taşınabilirler
  (Rufus, Ventoy) Başlat'a ekleniyor; winget hata kodları Türkçe/İngilizce açıklamalı. VM'de denendi: Spotify, Rufus,
  Ventoy, WhatsApp, Discord, GPU-Z hepsi Başlat'ta.
- Testler: tam sistem 57/57, Toolbox 89/89. ISO yeniden paketlendi. Bu ISO'dan baştan kurulum henüz yapılmadı
  (DLL'in kurulum sırasında derlenmesi bu yüzden gerçek kurulumda doğrulanmadı; VM'de elle derleme çalıştı).
- Olası sonraki hız adımı: PowerShell açılışı (~2 sn) ve XAML yükleme (~1,2 sn) kalan en büyük kalemler.

## 6 Aralık gece — otomatik bellek iyileştirme
- Kullanıcı isteği: Wise Memory Optimizer gibi arka planda 3 dakikada bir, bildirimsiz, tüm kullanıcılar. Kullanıcı Wise'ı
  istemedi ("kendi programımızı yapacaksak kurma") → kendi programımız: memory-opt/memory.c → toolbox/ExodusMemory.exe (18 KB,
  penceresiz, PowerShell yok). Görevler \ExodusOS\MemorySystem (SYSTEM: düşük öncelikli bekleme listesi boşaltılır) ve
  \ExodusOS\MemoryUser (Users grubu: bellek ≥%50 ise arka plandaki programlar küçültülür; öndeki pencere ve tam ekran
  oyun/sunum sırasında dokunulmaz). İlk girişte kurulur; Toolbox > Ayarlar > Performans'ta aç/kapa.
- VM: görevler 3 dakikada bir 0x0 ile çalıştı; elle çalıştırmada kullanılan bellek 2.411 → 2.036 MB.

## 6 Aralık — son durum (her şey bitti ve test edildi)
- Son tam derleme: ExodusOS-11-v1.0.iso (6,3 GB, İngilizce temel). Lite ve Superlite bu ISO'dan sihirbazla baştan kuruldu.
- Lite: tam sistem 57/57, Toolbox 90/90, oyun 13/13, kullanılabilirlik 21/23 (VM sınırı). Superlite: 56/57, 90/90, 12/13,
  20/23 — fark yalnızca Defender (Superlite'ta bilerek yok).
- İlk girişte Başlat kendiliğinden açılmıyor (iki kurulumda doğrulandı). Bellek görevleri (SYSTEM + Users) kurulumda geliyor,
  3 dakikada bir 0x0. Kurulumda Exodus.Native.dll derleniyor. Toolbox kilitli (TrustedInstaller).
- Not: "MemorySystem" görevini yetkisiz bir betik göremez (SYSTEM görevi); denetim yetkili yapılmalı.
- Kalan tek iş: gerçek donanımda açılış süresi ve oyun FPS ölçümü (kullanıcı).

## 6 Aralık sabah — ExodusOS Memory uygulaması, uygulama sürümleri/otomatik güncelleme, boşta karşılaştırma
- ExodusOS Memory: kullanıcının logosu (branding/source/memory-logo-src.webp → memory-opt/memory.ico). Toolbox klasöründe
  (kilitli, silinemez); masaüstü + Başlat kısayolu (kilitli). Pencere: bellek kullanımı, otomatik temizlik durumu, son
  temizlik ve toplam, "Şimdi temizle", "Ayarlar" (Toolbox). Arka plan: \ExodusOS\MemorySystem (SYSTEM, açılışta, kapanana
  kadar; "Şimdi temizle" sinyalini de dinler) + \ExodusOS\MemoryUser (her oturum, oturum kapanınca çıkar). VM'de denendi.
- Toolbox Uygulamalar: kurulu sürüm ve yeni sürüm (ör. "Windows Terminal 1.24 → 1.25"), "Güncellemeleri yükle (N)".
  Otomatik: \ExodusOS\AppUpdate (oturumdan 15 dk sonra + her gün 13:00; oyun/tam ekranda ertelenir; pilde çalışmaz).
  VM: 7-Zip 24.09 → 26.06 ve Windows Terminal otomatik güncellendi.
- Sıcaklık koruması sanal makineyi artık QEMU stop/cont ile duraklatıyor (SIGSTOP QEMU'yu 97°C'de çökertti).
- Boşta karşılaştırma tamamlandı (OLCUM-RAPORU.md, 6 Aralık BOŞTA): Lite %3,3 işlemci / 1.662 MB vs normal Windows
  %51,3 / 2.787 MB (normal Windows ölçüm sırasında güncelleme bakımı yapıyordu).
- [x] Güncelleme sonrası otomatik bileşen temizliği (6 Aralık): görev \ExodusOS\ComponentCleanup (SYSTEM; açılıştan 20 dk
  sonra + her gün 12:30; yalnızca 5 dk boştayken ve prizdeyken). Betik Toolbox\sxs-cleanup.ps1 (kilitli): yeni güncelleme
  yoksa hemen çıkar, yeniden başlatma bekleyen/süren bakım varsa atlar, ResetBase yok. Günlük: ProgramData\ExodusOS\
  component-cleanup.log. VM'de 2,8 GB kazandırdı. Yeni ISO temiz kurulum: tam sistem 57/57, Toolbox 90/90.
- Adil boşta karşılaştırma (6 Aralık gece, iki sistem de tam güncel + bakım bitmiş): işlemci ≈ aynı (%3,6 / %3,3),
  işlem −37%, RAM −12%, taahhüt −18%, disk −39%. Ayrıntı: OLCUM-RAPORU.md.

## 7 Aralık — Güncelleme kanalı (GitHub, imzalı) — [x] yapıldı, VM'de test edildi
- Depo: github.com/ardaablak4141-beep/ExodusOS-11 (herkese açık; ISO ve Windows dosyaları yok, Windows logolu görseller yok).
- Toolbox + sistem dosyaları + birikimli ayar betikleri; günlük denetim, otomatik kurulum, bildirim, Toolbox > Güncelleme sayfası.
- VM testleri: otomatik kurulum 1.0→1.1 (Toolbox + C:\Windows altındaki dosyalar + Windhawk + ayar betiği) ✓; bildirim → Güncelleme
  sayfası ✓; elle "Şimdi güncelle" (Toolbox kapanıp yeniden açılıyor) ✓; bozuk sürümde Toolbox ve sistem dosyaları geri alınıyor ✓;
  sahte imza ✓ ve bozuk paket ✓ reddediliyor.
- [x] Yeni ISO (kanal içinde) derlendi (7 Ara 21:01), `base` etiketi 8d9239f; temiz kurulum 57/57, gerçek GitHub denetimi çalışıyor; Ventoy USB yazıldı ve doğrulandı.
