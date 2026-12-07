#!/usr/bin/env python3
"""ExodusOS Toolbox İngilizce metinleri -> toolbox/strings-en.ps1 (python3 tools/make-strings.py)

Anahtar: Toolbox'taki Türkçe metin (aynen). {0} {1} içeren anahtarlar değişkenli kalıp olur
(ör. '✓ {0} yüklendi.' -> '✓ Firefox yüklendi.' de çevrilir).
"""
import re
from pathlib import Path

EN = {
    # --- Pencere, gezinme, genel
    "Ana sayfa": "Home", "Uygulamalar": "Apps", "Bileşenler": "Components", "Ayarlar": "Settings",
    "Görünüm": "Appearance", "Bakım": "Maintenance", "Hakkında": "About", "Hazır": "Ready",
    "Uygulama ara...": "Search apps...", "Günlüğü göster": "Show log", "Günlüğü gizle": "Hide log",
    "Yeniden başlat": "Restart", "Açık": "On", "Kapalı": "Off", "Otomatik": "Automatic", "Elle": "Manual",
    "Derleme {0} · Toolbox {1}": "Build {0} · Toolbox {1}",
    "Başka bir işlem sürüyor, bitmesini bekleyin.": "Another task is running. Please wait for it to finish.",
    "Değişikliğin tamamlanması için bilgisayarı yeniden başlatın.": "Restart the PC to complete the change.",
    "yeniden başlatma": "restart", "bu sürümde yok": "not in this edition",
    "açılıyor": "turning on", "kapatılıyor": "turning off", "Çalıştır": "Run",
    "✗ Hata: {0}": "✗ Error: {0}", "Sayfa hatası: {0}": "Page error: {0}",
    "{0} tamamen kapatılsın mı? Güvenlik güncellemeleri gelmez.": "Turn off {0} completely? You will not get security updates.",
    "Bilgisayar şimdi yeniden başlatılsın mı? Açık işlerinizi kaydedin.": "Restart the PC now? Save your open work.",
    "Bir işlem hâlâ sürüyor. Yine de kapatılsın mı?": "A task is still running. Close anyway?",
    "ExodusOS Toolbox {0} açıldı ({1}, derleme {2}).": "ExodusOS Toolbox {0} started ({1}, build {2}).",
    "  {0} etkinleştiriliyor...": "  Enabling {0}...", "  {0} kapatılıyor...": "  Disabling {0}...", "✓ Tamam.": "✓ Done.",
    # --- Ana sayfa
    "Sisteminizin özeti ve sık kullanılan işlemler.": "Your system at a glance and common actions.",
    "Hafif, hızlı, senin.": "Light, fast, yours.", "Sürüm {0} · Derleme {1}": "Version {0} · Build {1}",
    "İşlemci": "Processor", "Ekran kartı": "Graphics", "Bellek": "Memory", "Disk {0}": "Disk {0}",
    "{0} GB boş / {1} GB": "{0} GB free / {1} GB", "Çalışma süresi": "Uptime",
    "{0} gün {1} sa {2} dk": "{0} d {1} h {2} min", "Koruma / Güncelleme": "Protection / Updates",
    "Hızlı işlemler": "Quick actions", "Oyuncu paketi seç": "Pick the gamer pack", "İpucu": "Tip",
    "Büyük değişikliklerden önce geri yükleme noktası oluşturun": "Create a restore point before big changes",
    "Bileşenler veya Ayarlar sayfasında bir şeyi değiştirmeden önce Bakım > Geri yükleme noktası oluştur ile güvenli bir dönüş noktası alın.":
        "Before changing anything on the Components or Settings pages, use Maintenance > Create a restore point to have a safe way back.",
    # --- Uygulamalar
    "Seçtiklerinizi winget ile sessizce, resmî kaynaklarından kurar. Reklam ve ek yazılım yok.":
        "Installs your picks silently from their official sources with winget. No ads, no bundled extras.",
    "Seçimi temizle": "Clear selection", "{0} uygulama yükleniyor": "Installing {0} apps", "Seçilenleri yükle ({0})": "Install selected ({0})", "Hazır paketler:": "Ready-made packs:",
    "Oyuncu": "Gamer", "Temel": "Essentials", "Öğrenci": "Student", "Yayıncı": "Streamer",
    "Tarayıcılar": "Browsers", "İletişim": "Communication", "Oyun": "Gaming", "Oyun için gerekenler": "Game requirements",
    "Medya": "Media", "Araçlar": "Tools", "Ofis": "Office", "Donanım": "Hardware", "Geliştirici": "Developer",
    "DirectX (Haziran 2010)": "DirectX (June 2010)",
    "✓ Kurulum listesi bitti ({0} uygulama).": "✓ Install list finished ({0} apps).",
    "✗ {0} yüklenemedi: {1}": "✗ {0} could not be installed: {1}",
    "  Bu uygulama yönetici olmadan kurulmalı; kullanıcı adına kuruluyor...": "  This app must be installed without admin rights; installing as the user...",
    "Kuruluyor (yönetici olmadan)": "Installing (without admin rights)",
    "  Başlat menüsüne eklendi: {0}": "  Added to Start: {0}",
    "✓ {0} yüklendi (yeniden başlatınca tamamlanır).": "✓ {0} installed (finishes after a restart).",
    "paket bulunamadı (kimlik değişmiş olabilir)": "package not found (its ID may have changed)",
    "indirilen dosya doğrulanamadı (yayıncı dosyayı değiştirmiş); daha sonra tekrar deneyin": "the download could not be verified (the publisher changed the file); try again later",
    "uygulama şu an açık; kapatıp tekrar deneyin": "the app is open; close it and try again",
    "başka bir kurulum sürüyor; bitince tekrar deneyin": "another installation is running; try again when it finishes",
    "gerekli bir dosya kullanımda; kapatıp tekrar deneyin": "a required file is in use; close it and try again",
    "yeterli disk alanı yok": "not enough disk space", "internet bağlantısı yok": "no internet connection",
    "indirme başarısız (internet bağlantısını kontrol edin)": "download failed (check your internet connection)",
    "kurulum programı yönetici olarak çalışmayı reddetti": "the installer refused to run as administrator",
    "zaman aşımı": "timed out", "kod {0} (0x{1})": "code {0} (0x{1})",
    "ExodusOS Memory (otomatik bellek iyileştirme)": "ExodusOS Memory (automatic memory optimization)",
    "Sistemle açılır, kapanınca kapanır. 3 dakikada bir, bildirim göstermeden kullanılmayan önbelleği boşaltır; bellek %50'yi geçince arka plandaki programları küçültür. Öndeki pencereye ve oyunlara dokunmaz.": "Starts with the system and stops at shutdown. Every 3 minutes, silently frees unused cache; when memory use passes 50% it trims background apps. Never touches the app in front or games.",
    "Sürümler okunuyor...": "Reading versions...", "Hepsi güncel": "All up to date",
    "Güncellemeleri yükle ({0})": "Install updates ({0})", "{0} uygulama güncelleniyor": "Updating {0} apps",
    "Yüklü: {0} · Yeni sürüm: {1}": "Installed: {0} · New version: {1}", "Yüklü: {0} (güncel)": "Installed: {0} (up to date)",
    "Güncelleniyor: {0}": "Updating: {0}", "✓ {0} güncellendi ({1}).": "✓ {0} updated ({1}).", "✓ {0} güncel.": "✓ {0} is up to date.",
    "✓ {0} güncellendi (yeniden başlatınca tamamlanır).": "✓ {0} updated (finishes after a restart).",
    "✗ {0} güncellenemedi: {1}": "✗ {0} could not be updated: {1}", "✓ Tüm uygulamalar güncel.": "✓ All apps are up to date.",
    "Otomatik güncelleme: {0} uygulama": "Automatic update: {0} apps",
    "Otomatik güncelleme ertelendi (tam ekran uygulama açık).": "Automatic update postponed (a full-screen app is open).",
    "Uygulamaları otomatik güncelle": "Update apps automatically",
    "Toolbox'tan kurulan uygulamalar oturum açıldıktan 15 dakika sonra ve her gün sessizce güncellenir. Oyun veya tam ekran uygulama açıkken beklenir.": "Apps installed from Toolbox update silently 15 minutes after sign-in and once a day. Waits while a game or full-screen app is open.",
    "  Bulundu: sürüm {0}": "  Found: version {0}", "  İndiriliyor...": "  Downloading...", "  Kuruluyor...": "  Installing...",
    "  Güncel, yükseltme yok.": "  Up to date, no upgrade.", "  Yüklü değil.": "  Not installed.",
    "Yükleniyor: {0}": "Installing: {0}", "✓ {0} yüklendi.": "✓ {0} installed.", "✓ {0} zaten yüklü.": "✓ {0} is already installed.",
    "✗ {0} yüklenemedi (kod {1}).": "✗ {0} could not be installed (code {1}).", "Kaldırılıyor: {0}": "Removing: {0}",
    "  Kaldırılıyor: {0}": "  Removing: {0}",
    "✓ {0} kaldırıldı.": "✓ {0} removed.", "✗ {0} kaldırılamadı (kod {1}).": "✗ {0} could not be removed (code {1}).",
    "Bulundu: sürüm {0}": "Found: version {0}", "İndiriliyor...": "Downloading...", "Kuruluyor...": "Installing...",
    "Güncel, yükseltme yok.": "Up to date, no upgrade.", "Yüklü değil.": "Not installed.",
    "Uygulamalar güncelleniyor": "Updating apps", "Uygulamalar güncelleniyor {0}": "Updating apps {0}",
    "winget bulunamadı. Microsoft Store'dan 'Uygulama Yükleyicisi'ni güncelleyin.": "winget was not found. Update 'App Installer' from the Microsoft Store.",
    "winget bulunamadı.": "winget was not found.",
    # --- Bileşenler
    "ExodusOS'ta kaldırılan veya kapatılan Windows parçalarını geri getirin ya da kaldırın.":
        "Bring back or remove the parts of Windows that ExodusOS removed or turned off.",
    "Windows özellikleri okunamadı: {0}": "Could not read Windows features: {0}",
    "Güvenlik ve güncelleme": "Security and updates",
    "Gerçek zamanlı virüs koruması. Kapatmak için önce Windows Güvenliği'nde Kurcalama Koruması kapatılmalıdır.":
        "Real-time virus protection. To turn it off, first turn off Tamper Protection in Windows Security.",
    "Defender açıldı. Yeniden başlattıktan sonra Windows Güvenliği'ni kontrol edin.": "Defender turned on. Check Windows Security after restarting.",
    "✗ Kurcalama Koruması açık. Windows Güvenliği açılıyor: Virüs ve tehdit koruması > Ayarları yönet > Kurcalama Koruması'nı kapatın, sonra tekrar deneyin.":
        "✗ Tamper Protection is on. Opening Windows Security: Virus & threat protection > Manage settings > turn off Tamper Protection, then try again.",
    "Defender kapatıldı. Bilgisayar korumasız; güvenmediğiniz dosyaları açmayın.": "Defender turned off. The PC is unprotected; do not open files you do not trust.",
    "Defender kapatılırsa bilgisayarınızda virüs koruması olmaz. Devam edilsin mi?": "If Defender is turned off, your PC has no virus protection. Continue?",
    "Otomatik: güncellemeler kendiliğinden iner. Elle: sadece siz \"Güncellemeleri denetle\" deyince. Kapalı: hiç güncelleme yok (Store indirmeleri de durur).":
        "Automatic: updates download on their own. Manual: only when you click \"Check for updates\". Off: no updates at all (Store downloads stop too).",
    "Windows Update: {0}": "Windows Update: {0}",
    "Sürücü güncellemeleri (Windows Update)": "Driver updates (Windows Update)",
    "Kapalıyken Windows Update ekran kartı vb. sürücüleri değiştirmez.": "When off, Windows Update does not replace graphics and other drivers.",
    "İnternetten indirilen tanınmayan programlar için uyarı.": "Warns about unrecognized programs downloaded from the internet.",
    "Microsoft uygulamaları": "Microsoft apps",
    "Tarayıcı. WebView2 (uygulamaların kullandığı motor) her durumda kalır.": "Browser. WebView2 (the engine apps use) always stays.",
    "Edge kurulu değil.": "Edge is not installed.", "✗ Edge kaldırılamadı.": "✗ Edge could not be removed.", "✓ Edge kaldırıldı.": "✓ Edge removed.",
    "Bulut depolama ve dosya eşitleme.": "Cloud storage and file sync.",
    "Xbox ve oyun çubuğu": "Xbox and Game Bar",
    "Xbox uygulaması, Game Bar (Win+G) ve Xbox oturum açma. Game Pass ve bazı oyunlar için gerekir.":
        "Xbox app, Game Bar (Win+G) and Xbox sign-in. Needed for Game Pass and some games.",
    "Fotoğraflar": "Photos", "Microsoft Fotoğraflar görüntüleyici.": "Microsoft Photos viewer.",
    "Kamera": "Camera", "Windows Kamera uygulaması.": "Windows Camera app.",
    "Ekran Alıntısı Aracı": "Snipping Tool", "Win+Shift+S ile ekran görüntüsü.": "Screenshots with Win+Shift+S.",
    "Widgets (Pencere öğeleri)": "Widgets", "Görev çubuğundaki haber ve hava durumu paneli.": "The news and weather panel on the taskbar.",
    "Microsoft Store'u onar": "Repair Microsoft Store",
    "Mağaza açılmıyor veya indirme yapmıyorsa önbelleği sıfırlar ve yeniden kaydeder.": "Resets the cache and re-registers the Store if it does not open or download.",
    "Onar": "Repair", "✓ Microsoft Store sıfırlandı.": "✓ Microsoft Store reset.",
    "Windows özellikleri": "Windows features",
    "Eski programlar ve oyunlar için (2.0 ve 3.0 dahil).": "For older programs and games (includes 2.0 and 3.0).",
    "2000'lerin bazı oyunları için gerekli eski DirectX bileşeni.": "Legacy DirectX component needed by some 2000s games.",
    "Linux için Windows Alt Sistemi (WSL)": "Windows Subsystem for Linux (WSL)",
    "Windows içinde Linux çalıştırır. Sonra: wsl --install -d Ubuntu": "Runs Linux inside Windows. Then: wsl --install -d Ubuntu",
    "Sanal makine platformu (Pro ve üstü).": "Virtual machine platform (Pro and above).",
    "Programları tek kullanımlık, yalıtılmış bir masaüstünde dener (Pro ve üstü).": "Tries programs on a disposable, isolated desktop (Pro and above).",
    "Çok eski NAS/ağ paylaşımları için. Güvensizdir; gerekmedikçe açmayın.": "For very old NAS/network shares. Insecure; do not turn it on unless needed.",
    # --- Ayarlar
    "Gizlilik, Gezgin, performans ve oyun ayarları. Her anahtar anında uygulanır ve geri alınabilir.":
        "Privacy, File Explorer, performance and gaming settings. Every switch applies instantly and can be undone.",
    "Gizlilik": "Privacy", "Performans": "Performance", "Telemetri": "Telemetry",
    "Microsoft'a tanılama verisi gönderimi ve izleme servisleri.": "Sending diagnostic data to Microsoft and tracking services.",
    "Reklam kimliği": "Advertising ID", "Uygulamaların size kişisel reklam göstermesi.": "Lets apps show you personalized ads.",
    "Etkinlik geçmişi": "Activity history", "Açtığınız dosya ve uygulamaların zaman çizelgesi.": "A timeline of the files and apps you open.",
    "Windows Copilot yapay zekâ asistanı.": "Windows Copilot AI assistant.",
    "Recall (Anımsa)": "Recall", "Ekranınızın düzenli görüntüsünü alan yapay zekâ özelliği.": "AI feature that regularly takes snapshots of your screen.",
    "Başlat'ta Bing web araması": "Bing web search in Start", "Başlat menüsünde aradığınızda internet sonuçları.": "Internet results when you search in the Start menu.",
    "Öneriler ve ipuçları": "Suggestions and tips",
    "Başlat, Ayarlar ve kilit ekranında önerilen içerik ve uygulamalar.": "Suggested content and apps in Start, Settings and the lock screen.",
    "Gezgin ve görev çubuğu": "File Explorer and taskbar",
    "ExodusOS tasarımı": "ExodusOS design",
    "Görev çubuğu ve Başlat menüsü ExodusOS stilinde, Başlat düğmesinde X logosu. Kapatınca standart görünüme döner.":
        "ExodusOS-styled taskbar and Start menu with the X logo on the Start button. Turn off for the standard look.",
    "Klasik sağ tık menüsü": "Classic right-click menu",
    "Windows 10 tarzı tam menü; \"Daha fazla seçenek göster\" gerekmez.": "Full Windows 10 style menu; no need for \"Show more options\".",
    "Dosya uzantılarını göster": "Show file extensions", ".exe, .jpg gibi uzantılar görünür (güvenlik için önerilir).": "Extensions such as .exe and .jpg are visible (recommended for safety).",
    "Gizli dosyaları göster": "Show hidden files", "Gizli dosya ve klasörler görünür.": "Hidden files and folders are visible.",
    "Görev çubuğu solda": "Taskbar on the left", "Başlat düğmesi ve simgeler Windows 10'daki gibi solda.": "Start button and icons on the left like Windows 10.",
    "Gezgin \"Bu Bilgisayar\" ile açılsın": "Open File Explorer to \"This PC\"",
    "Dosya Gezgini Giriş yerine sürücülerle açılır.": "File Explorer opens to your drives instead of Home.",
    "Saatte saniyeleri göster": "Show seconds in the clock", "Görev çubuğu saati saniyeyle.": "Taskbar clock with seconds.",
    "Ayrıntılı kopyalama penceresi": "Detailed copy dialog", "Dosya kopyalarken hız grafiği ve ayrıntılar baştan açık.": "Speed graph and details are shown when copying files.",
    "Nihai Performans güç planı": "Ultimate Performance power plan",
    "Masaüstü bilgisayarlar için en yüksek performans. Dizüstünde pil ömrünü kısaltır.": "Maximum performance for desktops. Shortens battery life on laptops.",
    "✓ Nihai Performans etkin.": "✓ Ultimate Performance is active.", "✗ Güç planı oluşturulamadı.": "✗ The power plan could not be created.",
    "Dengeli güç planı etkin.": "Balanced power plan is active.",
    "Hazırda bekletme": "Hibernation", "Kapalıyken diskte RAM kadar yer açılır; Hızlı Başlangıç da kapanır.": "When off, frees disk space equal to your RAM; Fast Startup turns off too.",
    "Hızlı Başlangıç": "Fast Startup", "Açılışı hızlandırır; çift önyüklemede ve bazı sürücülerde soruna yol açabilir.": "Speeds up boot; can cause problems with dual boot and some drivers.",
    "Animasyonlar ve saydamlık": "Animations and transparency", "Kapatınca pencereler anında açılır, zayıf ekran kartlarında akıcılık artar.": "When off, windows open instantly and weak graphics cards feel smoother.",
    "Arka plan uygulamaları": "Background apps", "Mağaza uygulamalarının kapalıyken arka planda çalışması.": "Store apps running in the background when closed.",
    "Arama dizini": "Search indexing", "Dosya içeriği aramasını hızlandırır ama diski ve işlemciyi kullanır.": "Speeds up file content search but uses disk and CPU.",
    "Sık kullanılan uygulamaları önceden belleğe alır. SSD'li sistemlerde kapatılabilir.": "Preloads frequently used apps into memory. Can be turned off on SSD systems.",
    "Bellek bütünlüğü (HVCI)": "Memory integrity (HVCI)",
    "Güvenlik özelliği; kapatmak oyunlarda birkaç FPS kazandırabilir ama korumayı azaltır.": "Security feature; turning it off can gain a few FPS in games but reduces protection.",
    "Bellek bütünlüğünü kapatmak çekirdek düzeyindeki korumayı azaltır. Devam edilsin mi?": "Turning off memory integrity reduces kernel-level protection. Continue?",
    "Oyun Modu": "Game Mode", "Klasör seç": "Choose folder",
    "Oyun klasörünü Defender taramasından hariç tut": "Exclude a game folder from Defender scans",
    "Seçtiğiniz oyun klasörü (ör. Steam\\steamapps) taranmaz: oyunlar daha hızlı yüklenir, takılma azalır. Koruma diğer her yerde açık kalır.":
        "The game folder you choose (e.g. Steam\\steamapps) is not scanned: games load faster and stutter less. Protection stays on everywhere else.",
    "Defender kapalı; hariç tutmaya gerek yok.": "Defender is off; no exclusion needed.",
    "Defender taramasından hariç tutulacak oyun klasörünü seçin": "Choose the game folder to exclude from Defender scans",
    "✓ Taramadan hariç tutuldu: {0}": "✓ Excluded from scans: {0}", "İptal edildi.": "Canceled.", "Oyun açıkken arka plan işlerini ve güncellemeleri kısar.": "Limits background work and updates while you play.",
    "Arka planda oyun kaydı (Game DVR)": "Background game recording (Game DVR)", "Son anları sürekli kaydeder; kapatmak performansı artırır.": "Constantly records recent moments; turning it off improves performance.",
    "Fare hızlandırma": "Mouse acceleration", "\"İşaretçi hassasiyetini artır\". Oyunlarda tutarlı nişan için kapatın.": "\"Enhance pointer precision\". Turn off for consistent aim in games.",
    "Donanım hızlandırmalı GPU zamanlama": "Hardware-accelerated GPU scheduling", "Destekleyen ekran kartlarında gecikmeyi azaltır.": "Reduces latency on supported graphics cards.",
    "Pencereli oyun iyileştirmeleri": "Optimizations for windowed games",
    "Pencereli/kenarlıksız oyunlarda gecikmeyi azaltır ve Otomatik HDR'ı mümkün kılar.": "Reduces latency in windowed/borderless games and enables Auto HDR.",
    "ExodusOS tasarımı açılıyor": "Turning on ExodusOS design",
    "Gereksiz arka plan hizmetleri kapalı": "Unneeded background services off",
    "Telemetri, tanılama ve az kullanılan hizmetler çalışmaz; daha az RAM ve işlemci. Kapatınca tüm hizmetler Windows varsayılanına döner.":
        "Telemetry, diagnostics and rarely used services do not run; less RAM and CPU. Turn off to restore all services to Windows defaults.",
    "Devre dışı": "Disabled",
    # --- Bakım
    "Temizlik, onarım ve güncelleme araçları.": "Cleanup, repair and update tools.",
    "Temizlik": "Cleanup", "Onarım": "Repair", "Güncelleme": "Updates", "Güvenlik ağı": "Safety net",
    "Temizle": "Clean", "Küçült": "Shrink", "Sıfırla": "Reset", "Oluştur": "Create", "Aç": "Open", "Güncelle": "Update", "Denetle": "Check",
    "Geçici dosyaları temizle": "Clean temporary files",
    "Kullanıcı ve Windows geçici dosyaları, güncelleme indirmeleri, küçük resim önbelleği, çöp kutusu.": "User and Windows temp files, update downloads, thumbnail cache, Recycle Bin.",
    "✓ Temizlik bitti. Açılan alan: {0} MB": "✓ Cleanup finished. Space freed: {0} MB",
    "Bileşen deposunu küçült (WinSxS)": "Shrink the component store (WinSxS)",
    "Eski güncelleme dosyalarını siler. Birkaç GB açabilir; sonrasında yüklü güncellemeler kaldırılamaz.": "Deletes old update files. Can free several GB; installed updates can no longer be removed afterwards.",
    "Bu işlemden sonra yüklü güncellemeler geri alınamaz ve 10-30 dakika sürebilir. Devam edilsin mi?": "After this, installed updates cannot be rolled back, and it can take 10-30 minutes. Continue?",
    "DISM çalışıyor, uzun sürebilir...": "DISM is running, this may take a while...",
    "Sistem dosyalarını onar": "Repair system files",
    "DISM ile Windows görüntüsünü, ardından SFC ile sistem dosyalarını onarır (internet gerekir).": "Repairs the Windows image with DISM, then system files with SFC (needs internet).",
    "SFC taraması...": "SFC scan...", "✓ Onarım bitti.": "✓ Repair finished.",
    "Ağı sıfırla": "Reset network", "İnternet bağlantı sorunlarında: Winsock, TCP/IP ve DNS önbelleğini sıfırlar.": "For internet problems: resets Winsock, TCP/IP and the DNS cache.",
    "✓ Ağ ayarları sıfırlandı.": "✓ Network settings reset.",
    "Windows Update'i sıfırla": "Reset Windows Update", "Güncellemeler takılıyor veya hata veriyorsa güncelleme önbelleğini sıfırlar.": "Resets the update cache if updates get stuck or fail.",
    "✓ Windows Update önbelleği sıfırlandı.": "✓ Windows Update cache reset.",
    "Gezgin'i yeniden başlat": "Restart File Explorer", "Görev çubuğu veya masaüstü takıldığında.": "When the taskbar or desktop gets stuck.",
    "✓ Gezgin yeniden başlatıldı.": "✓ File Explorer restarted.",
    "Geri yükleme noktası oluştur": "Create a restore point",
    "Büyük değişikliklerden önce önerilir. Sorun çıkarsa sistemi bu ana döndürebilirsiniz.": "Recommended before big changes. If something goes wrong, you can return the system to this point.",
    "✓ Geri yükleme noktası oluşturuldu.": "✓ Restore point created.",
    "Sistem Geri Yükleme": "System Restore", "Önceki bir geri yükleme noktasına dönmek için Windows aracını açar.": "Opens the Windows tool to go back to an earlier restore point.",
    "Tüm uygulamaları güncelle": "Update all apps", "winget ile yüklü tüm programların yeni sürümlerini kurar.": "Installs new versions of all installed programs with winget.",
    "✓ Uygulama güncellemesi bitti.": "✓ App updates finished.",
    "Ekran kartı sürücüsü": "Graphics driver",
    "Ekran kartınızı tanır ve üreticinin (NVIDIA, AMD, Intel) resmi sürücü sayfasını açar. Oyunlar için en güncel sürücü önerilir.":
        "Detects your graphics card and opens the official driver page of its maker (NVIDIA, AMD, Intel). The latest driver is recommended for games.",
    "✗ Ekran kartı tanınamadı. Windows Update sürücüyü otomatik kurar.": "✗ The graphics card was not recognized. Windows Update installs the driver automatically.",
    "✗ Bu bilgisayar hazırda bekletmeyi desteklemiyor (donanım veya sanal makine).": "✗ This PC does not support hibernation (hardware or virtual machine).",
    "Windows güncellemelerini denetle": "Check for Windows updates", "Windows Update ayarlarını açar (Elle modunda güncellemek için).": "Opens Windows Update settings (to update in Manual mode).",
    "✗ Windows Update kapalı. Bileşenler sayfasından \"Elle\" veya \"Otomatik\" yapın.": "✗ Windows Update is off. Set it to \"Manual\" or \"Automatic\" on the Components page.",
    # --- Görünüm
    "Duvar kağıdını ve kilit ekranını seçin. Ayarlar > Kişiselleştirme'den de değiştirebilirsiniz.": "Choose your wallpaper and lock screen. You can also change them in Settings > Personalization.",
    "ExodusOS duvar kağıtları": "ExodusOS wallpapers", "Duvar kağıdı klasörü bulunamadı: {0}": "Wallpaper folder not found: {0}",
    "Ufuk": "Horizon", "Gezegen": "Planet", "Dalga": "Wave", "Neon Şehir": "Neon City", "Galaksi": "Galaxy", "Göl": "Lake",
    "Masaüstü": "Desktop", "Kilit ekranı": "Lock screen", "Masaüstü arka planı": "Desktop background",
    "Kendi resmimi seç...": "Choose my own picture...", "Masaüstü için Evet, kilit ekranı için Hayır.": "Yes for the desktop, No for the lock screen.",
    "✓ Masaüstü arka planı: {0}": "✓ Desktop background: {0}", "✗ Masaüstü arka planı ayarlanamadı.": "✗ The desktop background could not be set.",
    "✓ Kilit ekranı: {0}": "✓ Lock screen: {0}", "✗ Kilit ekranı ayarlanamadı: {0}": "✗ The lock screen could not be set: {0}",
    "Renkler": "Colors", "Tema": "Theme", "Koyu mod": "Dark mode", "Windows ve uygulamalar koyu renkte.": "Windows and apps in dark colors.",
    "Saydamlık efektleri": "Transparency effects", "Başlat ve görev çubuğunda buzlu cam görünümü.": "Frosted glass look in Start and the taskbar.",
    "Görev çubuğunda vurgu rengi": "Accent color on the taskbar", "Başlat ve görev çubuğu ExodusOS moru tonunda.": "Start and the taskbar in ExodusOS purple.",
    "Windows temaları": "Windows themes",
    "ExodusOS temaları (her duvar kağıdı ve slayt gösterisi) Ayarlar > Kişiselleştirme > Temalar'da.": "ExodusOS themes (each wallpaper and a slideshow) are in Settings > Personalization > Themes.",
    # --- Hakkında
    "ExodusOS Toolbox {0}": "ExodusOS Toolbox {0}",
    "ExodusOS 11 {0} için yardımcı araç. Tüm işlemler Windows'un kendi araçlarıyla (kayıt defteri, servisler, DISM, winget) yapılır ve geri alınabilir.":
        "Companion tool for ExodusOS 11 {0}. Everything is done with Windows' own tools (registry, services, DISM, winget) and can be undone.",
    "Günlük dosyası": "Log file", "Kurulum günlüğü": "Setup log", "ExodusOS kurulumu sırasında yapılan temizliğin kaydı.": "A record of the cleanup done during ExodusOS setup.",
    "Lisans": "License",
    "ExodusOS kişisel kullanım için resmi Windows 11 kurulumundan üretilir. Windows lisansınız geçerliliğini korur; değiştirilmiş kurulum dosyalarını başkalarıyla paylaşmayın.":
        "ExodusOS is built for personal use from the official Windows 11 installation. Your Windows license stays valid; do not share modified installation files with others.",
    # --- lib
    "  {0} servisi bu sistemde yok, atlandı.": "  Service {0} is not on this system, skipped.",
    "  (TI komutu {0} koduyla bitti: {1})": "  (TI command finished with code {0}: {1})",
    # --- Güncelleme
    "Güncelleme": "Updates",
    "ExodusOS araçları (Toolbox, Memory ve ayarları) GitHub'dan imzalı paketlerle güncellenir. Windows'un kendi güncellemeleri Windows Update'ten gelir.": "ExodusOS tools (Toolbox, Memory and their settings) are updated from GitHub with signed packages. Windows itself is updated by Windows Update.",
    "Güncelleme kanalı açılıyor": "Turning on updates", "Güncellemeler kapalı": "Updates are off",
    "ExodusOS güncellemeleri denetlenmiyor.": "ExodusOS updates are not being checked.", "henüz yok": "not yet",
    "ExodusOS {0} kuruluyor...": "Installing ExodusOS {0}...", "Toolbox birazdan yeniden açılacak.": "Toolbox will reopen shortly.",
    "Şimdi güncelle": "Update now", "Şimdi denetle": "Check now",
    "Toolbox kapanacak, güncelleme kurulacak ve Toolbox yeniden açılacak (yarım dakika kadar). Devam edilsin mi?": "Toolbox will close, install the update and reopen (about half a minute). Continue?",
    "ExodusOS {0} hazır": "ExodusOS {0} is ready", "Kurulu sürüm: {0} · Son denetim: {1}": "Installed version: {0} · Last check: {1}",
    "Güncellemeler denetleniyor": "Checking for updates", "✓ ExodusOS {0} hazır.": "✓ ExodusOS {0} is ready.", "✓ ExodusOS güncel.": "✓ ExodusOS is up to date.",
    "ExodusOS güncel": "ExodusOS is up to date", "Son sorun": "Last problem", "Yenilikler": "What's new",
    "Otomatik güncelleme: {0}": "Automatic updates: {0}", "Güncellemeleri otomatik kur": "Install updates automatically",
    "Yeni sürüm gelince arka planda kurulur ve bildirim gösterilir. Toolbox açıkken kurulmaz; bir sorun çıkarsa eski sürüm kendiliğinden geri yüklenir.": "New versions install in the background and show a notification. Nothing installs while Toolbox is open; if something goes wrong, the previous version is restored automatically.",
    "Güncelleme günlüğü": "Update log", "Denetim ve kurulum kayıtları.": "Check and install records.",
}


def ps(s):
    return "'" + s.replace("'", "''") + "'"


def main():
    exact, patterns = [], []
    for tr, en in EN.items():
        if re.search(r"\{\d\}", tr):
            rx = "^" + re.sub(r"\\\{(\d)\\\}", r"(.+?)", re.escape(tr)) + "$"
            rep = re.sub(r"\{(\d)\}", lambda m: "${" + str(int(m.group(1)) + 1) + "}", en)
            patterns.append((rx, rep))
        exact.append((tr, en))  # biçim dizesi olarak da (L '...{0}' -f ...) doğrudan bulunur
    out = ["# tools/make-strings.py tarafından üretildi; elle düzenlemeyin.",
           "$Global:ExodusDict = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)"]
    out += [f"$Global:ExodusDict[{ps(t)}] = {ps(e)}" for t, e in exact]
    out += ["$Global:ExodusPatterns = @("]
    out += [f"    ,@({ps(r)}, {ps(p)})" for r, p in patterns]
    out += [")", ""]
    p = Path(__file__).resolve().parent.parent / "toolbox" / "strings-en.ps1"
    p.write_bytes(("﻿" + "\r\n".join(out)).encode("utf-8"))
    print(p, len(exact), "metin,", len(patterns), "kalıp")


if __name__ == "__main__":
    main()
