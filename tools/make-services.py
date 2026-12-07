#!/usr/bin/env python3
"""ExodusOS arka plan hizmetleri listesi -> toolbox/services.json

Kurulum betiği (lite.ps1) sürüme göre hedefi uygular; Toolbox aynı listeyle Windows varsayılanına geri döndürür.
Başlangıç: 2 otomatik, 3 elle (gerekince tetiklenir), 4 devre dışı. None = o sürümde dokunma.
Ses, ağ, Wi-Fi, güvenlik duvarı, Store, tema, klavye/IME, bildirim, Hyper-V konuk hizmetlerine dokunulmaz.
Xbox hizmetleri iki sürümde de elle kalır (Game Pass oyunları ve Xbox girişi bozulmasın).
"""
import json
from pathlib import Path

# (ad, Windows varsayılanı, Lite, Superlite, açıklama)
S = [
    # Telemetri ve tanılama
    ("DiagTrack", 2, 4, 4, "Bağlı Kullanıcı Deneyimleri ve Telemetri"),
    ("wuqisvc", 3, 4, 4, "Kullanım ve kalite içgörüleri (telemetri)"),
    ("WSAIFabricSvc", 2, 4, 4, "Windows yapay zekâ bileşenleri (Copilot+/Recall)"),
    ("dmwappushservice", 3, 4, 4, "WAP push ileti yönlendirme (telemetri)"),
    ("InventorySvc", 3, 4, 4, "Envanter ve uyumluluk değerlendirmesi"),
    ("PcaSvc", 2, 4, 4, "Program Uyumluluk Yardımcısı"),
    ("WerSvc", 3, 4, 4, "Windows Hata Raporlama"),
    ("wercplsupport", 3, 4, 4, "Sorun raporları desteği"),
    ("diagsvc", 3, 4, 4, "Tanılama yürütme hizmeti"),
    ("DPS", 2, 4, 4, "Tanılama İlkesi Hizmeti"),
    ("WdiServiceHost", 3, 4, 4, "Tanılama hizmeti ana bilgisayarı"),
    ("WdiSystemHost", 3, 4, 4, "Tanılama sistemi ana bilgisayarı"),
    ("TroubleshootingSvc", 3, 4, 4, "Önerilen sorun giderme"),
    ("whesvc", 3, 4, 4, "Windows Sağlık ve İyileştirilmiş Deneyimler"),
    ("Wecsvc", 3, 4, 4, "Windows Olay Toplayıcı"),
    # Az kullanılan özellikler
    ("MapsBroker", 2, 4, 4, "İndirilen haritalar yöneticisi"),
    ("lfsvc", 3, None, 4, "Konum hizmeti"),
    ("RetailDemo", 3, 4, 4, "Mağaza tanıtım modu"),
    ("Fax", 3, 4, 4, "Faks"),
    ("WMPNetworkSvc", 3, 4, 4, "Windows Media Player ağ paylaşımı"),
    ("wisvc", 3, 4, 4, "Windows Insider hizmeti"),
    ("WpcMonSvc", 3, 4, 4, "Ebeveyn denetimleri"),
    ("PhoneSvc", 3, 4, 4, "Telefon hizmeti"),
    ("SmsRouter", 3, 4, 4, "SMS yönlendirici"),
    ("autotimesvc", 3, 4, 4, "Hücresel saat"),
    ("TrkWks", 2, 4, 4, "Dağıtılmış bağlantı izleme istemcisi"),
    ("WalletService", 3, 4, 4, "Cüzdan hizmeti"),
    ("SEMgrSvc", 3, 4, 4, "Ödemeler ve NFC/SE yöneticisi"),
    ("AJRouter", 3, 4, 4, "AllJoyn yönlendirici"),
    ("ALG", 3, 4, 4, "Uygulama katmanı ağ geçidi"),
    ("CscService", 3, 4, 4, "Çevrimdışı dosyalar"),
    ("WebClient", 3, 4, 4, "WebDAV istemcisi"),
    ("PeerDistSvc", 3, 4, 4, "BranchCache"),
    ("workfolderssvc", 3, 4, 4, "İş klasörleri"),
    ("PushToInstall", 3, 4, 4, "Uzaktan uygulama yükleme"),
    ("spectrum", 3, 4, 4, "Windows algılama (karma gerçeklik)"),
    ("MixedRealityOpenXRSvc", 3, 4, 4, "Karma gerçeklik OpenXR"),
    ("perceptionsimulation", 3, 4, 4, "Algılama simülasyonu"),
    ("SharedRealitySvc", 3, 4, 4, "Uzamsal veri hizmeti"),
    ("MessagingService", 3, 4, 4, "Mesajlaşma (SMS eşitleme)"),
    ("OneSyncSvc", 2, 4, 4, "Posta/kişi/takvim eşitleme"),
    ("AarSvc", 3, 4, 4, "Sesli asistan etkinleştirme"),
    ("edgeupdate", 2, 4, 4, "Edge güncelleyici"),
    ("edgeupdatem", 3, 4, 4, "Edge güncelleyici (elle)"),
    ("MicrosoftEdgeElevationService", 3, 4, 4, "Edge yükseltme hizmeti"),
    # Superlite: cihaz/ağ keşfi ve eşitleme (Lite'ta varsayılan kalır)
    ("LanmanServer", 2, 3, 4, "Bu bilgisayarın klasörlerini ağda paylaşma (sunucu)"),
    ("SharedAccess", 3, None, 4, "İnternet bağlantısı paylaşımı"),
    ("icssvc", 3, None, 4, "Mobil etkin nokta"),
    ("SCardSvr", 3, None, 4, "Akıllı kart"),
    ("ScDeviceEnum", 3, None, 4, "Akıllı kart cihaz numaralandırma"),
    ("SCPolicySvc", 3, None, 4, "Akıllı kart kaldırma ilkesi"),
    ("SSDPSRV", 3, None, 4, "SSDP keşfi"),
    ("upnphost", 3, None, 4, "UPnP cihaz ana bilgisayarı"),
    ("fdPHost", 3, None, 4, "İşlev keşfi sağlayıcısı"),
    ("FDResPub", 3, None, 4, "İşlev keşfi kaynak yayımı"),
    ("lltdsvc", 3, None, 4, "Ağ topolojisi eşleyicisi"),
    ("QWAVE", 3, None, 4, "Kaliteli ses video deneyimi"),
    ("CDPSvc", 2, 4, 4, "Bağlı cihazlar platformu (Phone Link, yakın paylaşım)"),
    ("CDPUserSvc", 2, 4, 4, "Bağlı cihazlar kullanıcı hizmeti"),
    ("BcastDVRUserService", 3, None, 4, "Oyun kaydı (Game DVR)"),
    ("WSearch", 2, 4, 4, "Arama dizini (dosya içeriği arama)"),
    ("Spooler", 2, None, 3, "Yazdırma biriktiricisi (yazıcı)"),
    ("SysMain", 2, 4, 4, "SysMain (önceden belleğe alma)"),
    ("DoSvc", 2, None, 3, "Teslim iyileştirme"),
    ("uhssvc", 3, None, 4, "Microsoft Update sağlık hizmeti"),
]


def main():
    data = [{"name": n, "default": d, "lite": l, "superlite": s, "desc": t} for n, d, l, s, t in S]
    p = Path(__file__).resolve().parent.parent / "toolbox" / "services.json"
    p.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    lite = sum(1 for x in data if x["lite"] is not None)
    sup = sum(1 for x in data if x["superlite"] is not None)
    print(p, f"{len(data)} hizmet; Lite {lite}, Superlite {sup} hizmete dokunur")


if __name__ == "__main__":
    main()
