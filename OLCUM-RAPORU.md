# ExodusOS ölçüm raporu (5 Aralık 2026)

Aynı koşullar: QEMU/KVM sanal makine, 2 çekirdek, 4 GB RAM, aynı İngilizce Windows 11 derlemesi (26300.9457),
temiz kurulum, kurulumdan 30–47 dakika sonra, ekstra uygulama yok. Ölçüm betiği: `vm/share/measure.ps1`,
ham sonuçlar: `vm/results/`. Normal Windows, Microsoft'un resmî ISO'sundan değiştirilmeden (yanıt dosyasıyla) kuruldu.

| Ölçüm | Normal Windows 11 | ExodusOS Lite | ExodusOS Superlite |
|---|---:|---:|---:|
| Kullanılan RAM | 2.502 MB | 2.047 MB (**−18%**) | 1.705 MB (**−32%**) |
| Taahhüt edilen bellek (commit) | 2.336 MB | 1.764 MB (**−24%**) | 1.264 MB (**−46%**) |
| Çalışan işlem | 127 | 109 (**−14%**) | 96 (**−24%**) |
| Çalışan hizmet | 87 | 75 (**−14%**) | 65 (**−25%**) |
| Disk kullanımı (C:) | 22,9 GB | 11,9 GB (**−48%**) | 10,9 GB (**−52%**) |
| Uygulama paketi (Appx) | 109 | 79 (**−28%**) | 75 (**−31%**) |
| Etkin zamanlanmış görev | 212 | 169 (**−20%**) | 164 (**−23%**) |
| Başlangıçta açılan öğe | 4 | 3 | 2 |
| Hazır sabitli reklam/uygulama | Edge, Outlook, LinkedIn, WhatsApp, Solitaire, Adobe Express, Copilot, Xbox | yok | yok |

Notlar
- Lite'ta Defender (≈265 MB) ve Windows Update bilerek açık; Superlite'ta kapalı.
- Arama (SearchHost + WebView2, ≈300–430 MB) Başlat menüsü araması için gerekli olduğu için kaldı; web/Bing içeriği kapalı.
- Açılış süresi: Normal Windows 121,5 sn (ilk açılış, güncelleme indirirken). Superlite'ta açılış ölçümünü kaydeden
  tanılama hizmeti bilerek kapalı olduğu için ölçülemedi; Lite küçültme öncesi 119,7 sn (ilk açılış). Sanal makinede
  ilk açılış süresi güvenilir değil; gerçek donanımda ayrıca ölçülmeli.
- Ölçüm sırasında açık olan iki PowerShell penceresi (ölçüm betiği, ~110–240 MB) her üç sistemde de vardı.

Küçültmeler (bu sürümde)
- Sıkıştırılmış kurulum (CompactOS), 62 hizmet listesi (Lite 45 / Superlite 62), 44 telemetri/deneyim görevi kapalı,
  "telefondan devam" ayarı kapalı (süreç yine açılıyor, aşağıya bakın), arama web içeriği kapalı, hazırda bekletme dosyası küçük tür, ilk girişten sonra
  gereksiz bileşen kaldırma (Steps Recorder, IE, yüz tanıma, Math Input, eski Media Player, PowerShell ISE,
  el yazısı/konuşma, Work Folders, SMB Direct) + bileşen deposu küçültme.

Test sonuçları (küçültmelerden sonra)
- Lite: tam sistem testi 56/57 (tek başarısızlık sanal makinede hazırda bekletme desteklenmemesi; düzeltildi), Toolbox 89/89.
- Superlite: tam sistem testi 56/57 (tek başarısızlık "Defender açık" — Superlite'ta beklenen), Toolbox 89/89.

## Ek hafifletme (5 Aralık akşam) — ExodusOS Lite, temiz kurulum, 32 dk sonra
| Ölçüm | Önceki Lite | Yeni Lite | Normal Windows |
|---|---:|---:|---:|
| Çalışan işlem | 109 | **84** | 127 (−34%) |
| Çalışan hizmet | 75 | **70** | 87 (−20%) |
| Taahhüt edilen bellek | 1.764 MB | **1.677 MB** | 2.336 MB (−28%) |
| Kullanılan RAM | 2.047 MB | 2.108 MB* | 2.502 MB (−16%) |
| Disk | 11,9 GB | 11,9 GB | 22,9 GB |
*Ölçüm anındaki güncelleme indirmesine göre ±100 MB oynuyor.

Eklenenler: hizmetlerin svchost gruplaması (svchost 67 → 36), Windows yapay zekâ bileşenleri hizmeti, kullanım/kalite
telemetrisi, ağ klasör paylaşım sunucusu (elle), SysMain (Lite'ta da kapalı), eşler arası güncelleme paylaşımı kapalı.
Kullanılabilirlik kontrolü: ses/ağ hizmetleri, internet, Store, Ayarlar, Başlat araması, Windhawk, winget — hepsi çalışıyor.
Testler: tam sistem 57/57, Toolbox 89/89. CrossDeviceResume (~48 MB) Windows kabuğu tarafından açılıyor, desteklenen
bir kapatma yolu yok; bırakıldı.

## 6 Aralık — son sürüm (son ISO, temiz kurulum; Lite 34 dk, Superlite 18 dk sonra)
| Ölçüm | Normal Windows | Lite | Superlite |
|---|---:|---:|---:|
| Kullanılan RAM | 2.502 MB | 2.222 MB (−11%) | 1.974 MB (−21%) |
| Taahhüt edilen bellek | 2.336 MB | 1.952 MB (−16%) | 1.470 MB (−37%) |
| Çalışan işlem | 127 | 88 (−31%) | 78 (−39%) |
| Çalışan hizmet | 87 | 78 (−10%) | 68 (−22%) |
| Disk (C:) | 22,9 GB | 12,2 GB (−47%) | 11,2 GB (−51%) |
Ölçüm anında arka planda bileşen bakımı (TiWorker) ve test betikleri çalışıyordu (±150 MB).
Yeni: otomatik bellek iyileştirme (ExodusMemory, 3 dk). Elle çalıştırmada kullanılan bellek 2.411 → 2.036 MB (−375 MB).
Toolbox açılışı (tıklamadan pencereye, VM): 10,5 sn → 5,8–8,2 sn.
Testler — Lite: tam sistem 57/57, Toolbox 90/90, oyun 13/13, kullanılabilirlik 21/23 (VM'de ses kartı yok; CrossDeviceResume).
Superlite: tam sistem 56/57, Toolbox 90/90, oyun 12/13, kullanılabilirlik 20/23 — Superlite'taki fazladan başarısızlıklar
yalnızca "Defender açık" kontrolü (Superlite'ta bilerek kapalı). Toolbox açılışı Superlite'ta 5,5–8,3 sn.

## 6 Aralık — BOŞTA karşılaştırma (aynı VM: 2 çekirdek, 4 GB; açılıştan ~38 dk sonra, 5 dk boyunca 5 sn'de bir örnek)
Betik: vm/share/idlecomp.ps1 · ham sonuçlar: vm/results/idlecomp-*.txt · ExodusOS: son ISO'dan temiz Lite kurulumu.

| Boşta ölçüm | Normal Windows 11 | ExodusOS Lite | Fark |
|---|---:|---:|---:|
| Ortalama işlemci | %51,3 | **%3,3** | 15 kat daha az |
| Tepe işlemci | %99,7 | **%4,9** | |
| Kullanılan RAM | 2.787 MB | **1.662 MB** | −40% |
| Taahhüt edilen bellek | 2.607 MB | **1.263 MB** | −52% |
| Disk etkinliği | 30.956 KB/sn | **16 KB/sn** | ~1.900 kat daha az |
| Disk işlemi | 294,5 /sn | **1,5 /sn** | |
| Bağlam değişimi | 5.084 /sn | **67 /sn** | |
| Kesme | 3.063 /sn | **994 /sn** | −68% |
| Sayfa hatası (diskten) | 4.131 /sn | **0,06 /sn** | |
| Çalışan işlem | 130 | **72** | −45% |
| İş parçacığı | 1.310 | **832** | −36% |
| Çalışan hizmet | 87 | **65** | −25% |
| Disk kullanımı (C:) | 29,3 GB | **12,3 GB** | −58% |

Not (dürüst okuma): Normal Windows bu ölçümde "boşta" iken arka planda Windows Update ve bileşen bakımı yapıyordu
(svchost 552 sn, DismHost, MoUsoCoreWorker, wuaucltcore). Bu, normal Windows'un gerçek boşta davranışıdır ama günden güne
değişir; bakım bitmiş bir anda işlemci farkı daha küçük olur. RAM, işlem, hizmet ve disk farkları bakımdan bağımsızdır.
Lite'ta en çok işlemci kullanan Defender (MsMpEng 32 sn / 5 dk); Superlite'ta o da yok.

## 6 Aralık gece — ADİL boşta karşılaştırma (ikisi de tam güncel, bakımı bitmiş)
Önceki ölçümde normal Windows güncelleme bakımı yapıyordu. Bu sefer iki sisteme de aynı işlem yapıldı:
Windows Update ile bekleyen her şey kuruldu (ikisi de **26300.9974**), yeniden başlatıldı, .NET derleme kuyruğu ve
boşta görevleri (ProcessIdleTasks) bitirildi, "yeniden başlatma bekliyor" yok. Sonra açılıştan 45–54 dk sonra
5 dk boyunca 5 sn'de bir örnek alındı. Betikler: vm/share/wuall.ps1, idlecomp.ps1 · ham: vm/results/idlecomp-*-083911/022402.txt

| Boşta ölçüm | Normal Windows 11 | ExodusOS Lite | Fark |
|---|---:|---:|---:|
| Ortalama işlemci | %3,60 | %3,34 | ≈ aynı |
| Tepe işlemci | %8,4 | %10,9 | ≈ aynı |
| Kullanılan RAM | 2.499 MB | **2.197 MB** | −12% |
| Taahhüt edilen bellek | 2.260 MB | **1.845 MB** | −18% |
| Çalışan işlem | 123 | **77** | −37% |
| İş parçacığı | 1.209 | **842** | −30% |
| Tanıtıcı (handle) | 47.693 | **33.258** | −30% |
| Çalışan hizmet | 83 | **69** | −17% |
| Bağlam değişimi | 142 /sn | **102 /sn** | −28% |
| Sayfa hatası (diskten) | 4,99 /sn | **0,13 /sn** | |
| Disk etkinliği | 36 KB/sn | **16 KB/sn** | −56% |
| Disk kullanımı (C:) | 30,3 GB | **18,6 GB** | −39% |

Dürüst okuma
- Bakım bittikten sonra **boştaki işlemci farkı kalmıyor** (%3,6'ya %3,3). Önceki "15 kat" fark Windows'un arka plan
  bakımından geliyordu; bu bakım normal Windows'ta ilk günlerde ve her aylık güncellemeden sonra tekrar olur.
- İki sistemde de işlemciyi en çok **Defender (MsMpEng)** kullanıyor; Lite'ta Defender bilerek açık. Superlite'ta yok.
- **Kalıcı farklar:** işlem −37%, iş parçacığı/tanıtıcı −30%, hizmet −17%, taahhüt −18%, RAM −12%, disk −39%.
- Lite'ta RAM, Defender'ın güncelleme sonrası taraması nedeniyle (MsMpEng 451 MB) önceki ölçümden yüksek.
- **Bulgu:** aylık toplu güncellemeden sonra Lite'ın diski 12,3 → 18,6 GB büyüdü (eski bileşen sürümleri). Windows
  bunu ancak ~30 gün sonra temizliyor. Elle `DISM /StartComponentCleanup` 4,4 dk sürdü ve **2,8 GB** geri kazandırdı
  (18,6 → 15,8 GB). **Eklendi:** artık ExodusOS bu temizliği güncellemeden sonra, bilgisayar boştayken kendisi yapıyor.
- Lite'ta saat 8 saat geri görünüyordu: test kurulumunda bölge ABD seçildiği için saat dilimi Doğu ABD; hata değil.
