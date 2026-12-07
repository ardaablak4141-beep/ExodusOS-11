# ExodusOS Toolbox - katalog
# Arayüz tamamen bu listeden üretilir. Yeni bir özellik eklemek için bir öğe eklemek yeter.
#
# Öğe türleri:
#   toggle : Get -> $true/$false,  On / Off scriptblock'ları
#   choice : Options = @(...),  Get -> seçili metin,  Set -> $Value ile çalışır
#   button : Run scriptblock'u,  Label = düğme yazısı
# Ortak alanlar: Section, Title, Desc, Reboot ($true ise yeniden başlatma önerilir), Warn (onay sorulur)
# On/Off/Set/Run arka planda çalışır; Get arayüzde anında çalışır (hızlı olmalı).

# $Adv ve $Pers lib.ps1'de tanımlıdır (arka plan iş parçacığında da geçerli olsun diye).

# ============================================================ BİLEŞENLER
$Global:Components = @(
    # ---------------------------------------------------- Güvenlik ve güncelleme
    @{ Section = 'Güvenlik ve güncelleme'; Kind = 'toggle'; Reboot = $true
       Title = 'Windows Defender'
       Desc  = 'Gerçek zamanlı virüs koruması. Kapatmak için önce Windows Güvenliği''nde Kurcalama Koruması kapatılmalıdır.'
       Get   = { (Get-ServiceStart 'WinDefend') -ne 4 }
       On    = {
           foreach ($s in @{WinDefend=2; WdNisSvc=3; WdNisDrv=3; WdFilter=0; WdBoot=0; Sense=3; MDCoreSvc=2;
                            SecurityHealthService=3; wscsvc=2; webthreatdefsvc=3}.GetEnumerator()) {
               Set-ServiceStart $s.Key $s.Value
           }
           Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender'
           Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' 'SecurityHealth' '%windir%\system32\SecurityHealthSystray.exe' 'ExpandString'
           Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue | Enable-ScheduledTask | Out-Null
           Write-Log 'Defender açıldı. Yeniden başlattıktan sonra Windows Güvenliği''ni kontrol edin.'
       }
       Off   = {
           if (Test-TamperProtection) {
               Write-Log '✗ Kurcalama Koruması açık. Windows Güvenliği açılıyor: Virüs ve tehdit koruması > Ayarları yönet > Kurcalama Koruması''nı kapatın, sonra tekrar deneyin.'
               Start-Process 'windowsdefender://threatsettings'
               return
           }
           $wd = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender'
           Set-Reg $wd 'DisableAntiSpyware' 1
           Set-Reg "$wd\Real-Time Protection" 'DisableRealtimeMonitoring' 1
           Set-Reg "$wd\Spynet" 'SpynetReporting' 0
           Set-Reg "$wd\Spynet" 'SubmitSamplesConsent' 2
           foreach ($s in 'WinDefend','WdNisSvc','WdNisDrv','WdFilter','WdBoot','Sense','MDCoreSvc','SecurityHealthService','wscsvc','webthreatdefsvc') {
               Set-ServiceStart $s 4
           }
           Remove-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' 'SecurityHealth'
           Get-ScheduledTask -TaskPath '\Microsoft\Windows\Windows Defender\' -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null
           Write-Log 'Defender kapatıldı. Bilgisayar korumasız; güvenmediğiniz dosyaları açmayın.'
       }
       Warn  = 'Defender kapatılırsa bilgisayarınızda virüs koruması olmaz. Devam edilsin mi?' }

    @{ Section = 'Güvenlik ve güncelleme'; Kind = 'choice'; Reboot = $true
       Title = 'Windows Update'
       Desc  = 'Otomatik: güncellemeler kendiliğinden iner. Elle: sadece siz "Güncellemeleri denetle" deyince. Kapalı: hiç güncelleme yok (Store indirmeleri de durur).'
       Options = @('Otomatik', 'Elle', 'Kapalı')
       Get   = {
           if ((Get-ServiceStart 'wuauserv') -eq 4) { 'Kapalı' }
           elseif ((Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 0) -eq 1) { 'Elle' }
           else { 'Otomatik' }
       }
       Set   = {
           $au = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
           switch ($Value) {
               'Otomatik' { Remove-Reg $au 'NoAutoUpdate'; Set-ServiceStart wuauserv 3; Set-ServiceStart UsoSvc 2; Set-ServiceStart WaaSMedicSvc 3 }
               'Elle'     { Set-Reg $au 'NoAutoUpdate' 1;  Set-ServiceStart wuauserv 3; Set-ServiceStart UsoSvc 2; Set-ServiceStart WaaSMedicSvc 4 }
               'Kapalı'   { Set-Reg $au 'NoAutoUpdate' 1;  Set-ServiceStart WaaSMedicSvc 4; Set-ServiceStart UsoSvc 4; Set-ServiceStart wuauserv 4
                            Stop-Service wuauserv -Force -ErrorAction SilentlyContinue }
           }
           Write-Log "Windows Update: $Value"
       } }

    @{ Section = 'Güvenlik ve güncelleme'; Kind = 'toggle'
       Title = 'Sürücü güncellemeleri (Windows Update)'
       Desc  = 'Kapalıyken Windows Update ekran kartı vb. sürücüleri değiştirmez.'
       Get   = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 0) -ne 1 }
       On    = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' }
       Off   = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 1 } }

    @{ Section = 'Güvenlik ve güncelleme'; Kind = 'toggle'
       Title = 'SmartScreen'
       Desc  = 'İnternetten indirilen tanınmayan programlar için uyarı.'
       Get   = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' 1) -ne 0 }
       On    = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' }
       Off   = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' 0 } }

    # ---------------------------------------------------- Microsoft uygulamaları
    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Microsoft Edge'
       Desc  = 'Tarayıcı. WebView2 (uygulamaların kullandığı motor) her durumda kalır.'
       Get   = { Test-Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" }
       On    = { Remove-Reg 'HKLM\SOFTWARE\Microsoft\EdgeUpdate' 'DoNotUpdateToEdgeWithChromium'; Install-App 'Microsoft.Edge' 'Microsoft Edge' }
       Off   = {
           $setup = Get-ChildItem "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\*\Installer\setup.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
           if (-not $setup) { Write-Log 'Edge kurulu değil.'; return }
           $stub = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe"
           if (-not (Test-Path $stub)) { New-Item -ItemType Directory $stub -Force | Out-Null }
           New-Item "$stub\MicrosoftEdge.exe" -ItemType File -Force | Out-Null
           Start-Process $setup.FullName '--uninstall --system-level --force-uninstall --delete-profile' -Wait
           Remove-Item "$stub\MicrosoftEdge.exe" -Force -ErrorAction SilentlyContinue
           Set-Reg 'HKLM\SOFTWARE\Microsoft\EdgeUpdate' 'DoNotUpdateToEdgeWithChromium' 1
           Write-Log $(if (Test-Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe") { '✗ Edge kaldırılamadı.' } else { '✓ Edge kaldırıldı.' })
       } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'OneDrive'
       Desc  = 'Bulut depolama ve dosya eşitleme.'
       Get   = { (Test-Path "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") -or (Test-Path "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe") }
       On    = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC'; Install-App 'Microsoft.OneDrive' 'OneDrive' }
       Off   = { Uninstall-App 'Microsoft.OneDrive' 'OneDrive'; Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1 } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Xbox ve oyun çubuğu'
       Desc  = 'Xbox uygulaması, Game Bar (Win+G) ve Xbox oturum açma. Game Pass ve bazı oyunlar için gerekir.'
       Get   = { Test-Appx 'Microsoft.GamingApp' }
       On    = { Install-App '9MV0B5HZVK9Z' 'Xbox'; Install-App '9NZKPSTSNW4P' 'Xbox Game Bar'; Install-App '9WZDNCRFJBD8' 'Xbox Identity Provider' }
       Off   = { foreach ($p in 'Microsoft.GamingApp','Microsoft.XboxGamingOverlay','Microsoft.XboxGameOverlay','Microsoft.Xbox.TCUI','Microsoft.XboxSpeechToTextOverlay') { Remove-AppxEverywhere $p } } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Fotoğraflar'; Desc = 'Microsoft Fotoğraflar görüntüleyici.'
       Get = { Test-Appx 'Microsoft.Windows.Photos' }
       On  = { Install-App '9WZDNCRFJBH4' 'Fotoğraflar' }
       Off = { Remove-AppxEverywhere 'Microsoft.Windows.Photos' } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Kamera'; Desc = 'Windows Kamera uygulaması.'
       Get = { Test-Appx 'Microsoft.WindowsCamera' }
       On  = { Install-App '9WZDNCRFJBBG' 'Kamera' }
       Off = { Remove-AppxEverywhere 'Microsoft.WindowsCamera' } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Ekran Alıntısı Aracı'; Desc = 'Win+Shift+S ile ekran görüntüsü.'
       Get = { Test-Appx 'Microsoft.ScreenSketch' }
       On  = { Install-App '9MZ95KL8MR0L' 'Ekran Alıntısı Aracı' }
       Off = { Remove-AppxEverywhere 'Microsoft.ScreenSketch' } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'toggle'
       Title = 'Widgets (Pencere öğeleri)'; Desc = 'Görev çubuğundaki haber ve hava durumu paneli.'
       Get = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 1) -ne 0 -and (Test-Appx 'MicrosoftWindows.Client.WebExperience') }
       On  = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests'; Install-App '9MSSGKG348SP' 'Windows Web Experience Pack'; Set-Reg $Adv 'TaskbarDa' 1 }
       Off = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0; Remove-AppxEverywhere 'MicrosoftWindows.Client.WebExperience' } }

    @{ Section = 'Microsoft uygulamaları'; Kind = 'button'; Label = 'Onar'
       Title = 'Microsoft Store''u onar'
       Desc  = 'Mağaza açılmıyor veya indirme yapmıyorsa önbelleği sıfırlar ve yeniden kaydeder.'
       Run   = {
           Get-AppxPackage -AllUsers Microsoft.WindowsStore | ForEach-Object {
               Add-AppxPackage -DisableDevelopmentMode -Register "$($_.InstallLocation)\AppXManifest.xml" -ErrorAction SilentlyContinue }
           Start-Process wsreset.exe '-i' -Wait -WindowStyle Hidden
           Write-Log '✓ Microsoft Store sıfırlandı.'
       } }

    # ---------------------------------------------------- Windows özellikleri
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'NetFx3'; Reboot = $true
       Title = '.NET Framework 3.5'; Desc = 'Eski programlar ve oyunlar için (2.0 ve 3.0 dahil).' }
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'DirectPlay'; Reboot = $true
       Title = 'DirectPlay'; Desc = '2000''lerin bazı oyunları için gerekli eski DirectX bileşeni.' }
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'Microsoft-Windows-Subsystem-Linux'; Reboot = $true
       Title = 'Linux için Windows Alt Sistemi (WSL)'; Desc = 'Windows içinde Linux çalıştırır. Sonra: wsl --install -d Ubuntu'
       Also = @('VirtualMachinePlatform') }
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'Microsoft-Hyper-V-All'; Reboot = $true
       Title = 'Hyper-V'; Desc = 'Sanal makine platformu (Pro ve üstü).' }
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'Containers-DisposableClientVM'; Reboot = $true
       Title = 'Windows Sandbox'; Desc = 'Programları tek kullanımlık, yalıtılmış bir masaüstünde dener (Pro ve üstü).' }
    @{ Section = 'Windows özellikleri'; Kind = 'feature'; Feature = 'SMB1Protocol'; Reboot = $true
       Title = 'SMB 1.0'; Desc = 'Çok eski NAS/ağ paylaşımları için. Güvensizdir; gerekmedikçe açmayın.' }
)

# ============================================================ AYARLAR
$Global:Tweaks = @(
    # ---------------------------------------------------- Gizlilik
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Telemetri'; Desc = 'Microsoft''a tanılama verisi gönderimi ve izleme servisleri.'
       Get = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 3) -ne 0 }
       On  = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'; Set-ServiceStart DiagTrack 2; Set-ServiceStart dmwappushservice 3 }
       Off = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0; Set-ServiceStart DiagTrack 4; Set-ServiceStart dmwappushservice 4
               Stop-Service DiagTrack -Force -ErrorAction SilentlyContinue } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Reklam kimliği'; Desc = 'Uygulamaların size kişisel reklam göstermesi.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 1) -ne 0 }
       On  = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 1 }
       Off = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0 } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Etkinlik geçmişi'; Desc = 'Açtığınız dosya ve uygulamaların zaman çizelgesi.'
       Get = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 1) -ne 0 }
       On  = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' }
       Off = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities' 0; Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'UploadUserActivities' 0 } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Copilot'; Desc = 'Windows Copilot yapay zekâ asistanı.'
       Get = { (Get-Reg 'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 0) -ne 1 }
       On  = { Remove-Reg 'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot'; Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot'; Install-App '9NHT9RB2F4HD' 'Copilot' }
       Off = { Set-Reg 'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1; Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1; Remove-AppxEverywhere 'Microsoft.Copilot' } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Recall (Anımsa)'; Desc = 'Ekranınızın düzenli görüntüsünü alan yapay zekâ özelliği.'
       Get = { (Get-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 0) -ne 1 }
       On  = { Remove-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' }
       Off = { Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1 } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Başlat''ta Bing web araması'; Desc = 'Başlat menüsünde aradığınızda internet sonuçları.'
       Get = { (Get-Reg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 0) -ne 1 }
       On  = { Remove-Reg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' }
       Off = { Set-Reg 'HKCU\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1 } }
    @{ Section = 'Gizlilik'; Kind = 'toggle'
       Title = 'Öneriler ve ipuçları'; Desc = 'Başlat, Ayarlar ve kilit ekranında önerilen içerik ve uygulamalar.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'SubscribedContentEnabled' 1) -ne 0 }
       On  = { foreach ($n in 'SubscribedContentEnabled','SystemPaneSuggestionsEnabled','SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled') { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n 1 }; Set-Reg $Adv 'Start_IrisRecommendations' 1 }
       Off = { foreach ($n in 'SubscribedContentEnabled','SystemPaneSuggestionsEnabled','SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled') { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' $n 0 }; Set-Reg $Adv 'Start_IrisRecommendations' 0 } }

    # ---------------------------------------------------- Gezgin ve görev çubuğu
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'
       Title = 'ExodusOS tasarımı'; Desc = 'Görev çubuğu ve Başlat menüsü ExodusOS stilinde, Başlat düğmesinde X logosu. Kapatınca standart görünüme döner.'
       Get = { (Get-Reg 'HKLM\SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler' 'Disabled' 1) -eq 0 }
       On  = { foreach ($m in 'windows-11-taskbar-styler', 'windows-11-start-menu-styler') { Set-Reg "HKLM\SOFTWARE\Windhawk\Engine\Mods\$m" 'Disabled' 0 }
               & "$env:ProgramFiles\Windhawk\windhawk.exe" -restart -tray-only; Start-Sleep 3; Restart-Explorer
               Get-Process StartMenuExperienceHost -ErrorAction SilentlyContinue | Stop-Process -Force }
       Off = { foreach ($m in 'windows-11-taskbar-styler', 'windows-11-start-menu-styler') { Set-Reg "HKLM\SOFTWARE\Windhawk\Engine\Mods\$m" 'Disabled' 1 }
               & "$env:ProgramFiles\Windhawk\windhawk.exe" -restart -tray-only; Start-Sleep 3; Restart-Explorer
               Get-Process StartMenuExperienceHost -ErrorAction SilentlyContinue | Stop-Process -Force } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Klasik sağ tık menüsü'; Desc = 'Windows 10 tarzı tam menü; "Daha fazla seçenek göster" gerekmez.'
       Get = { Test-Path 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' }
       On  = { New-Item -Path 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' -Force | Out-Null
               Set-ItemProperty 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' -Name '(Default)' -Value '' }
       Off = { Remove-Reg 'HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Dosya uzantılarını göster'; Desc = '.exe, .jpg gibi uzantılar görünür (güvenlik için önerilir).'
       Get = { (Get-Reg $Adv 'HideFileExt' 1) -eq 0 }
       On  = { Set-Reg $Adv 'HideFileExt' 0 }
       Off = { Set-Reg $Adv 'HideFileExt' 1 } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Gizli dosyaları göster'; Desc = 'Gizli dosya ve klasörler görünür.'
       Get = { (Get-Reg $Adv 'Hidden' 2) -eq 1 }
       On  = { Set-Reg $Adv 'Hidden' 1 }
       Off = { Set-Reg $Adv 'Hidden' 2 } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Görev çubuğu solda'; Desc = 'Başlat düğmesi ve simgeler Windows 10''daki gibi solda.'
       Get = { (Get-Reg $Adv 'TaskbarAl' 1) -eq 0 }
       On  = { Set-Reg $Adv 'TaskbarAl' 0 }
       Off = { Set-Reg $Adv 'TaskbarAl' 1 } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Gezgin "Bu Bilgisayar" ile açılsın'; Desc = 'Dosya Gezgini Giriş yerine sürücülerle açılır.'
       Get = { (Get-Reg $Adv 'LaunchTo' 2) -eq 1 }
       On  = { Set-Reg $Adv 'LaunchTo' 1 }
       Off = { Set-Reg $Adv 'LaunchTo' 2 } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'; Explorer = $true
       Title = 'Saatte saniyeleri göster'; Desc = 'Görev çubuğu saati saniyeyle.'
       Get = { (Get-Reg $Adv 'ShowSecondsInSystemClock' 0) -eq 1 }
       On  = { Set-Reg $Adv 'ShowSecondsInSystemClock' 1 }
       Off = { Set-Reg $Adv 'ShowSecondsInSystemClock' 0 } }
    @{ Section = 'Gezgin ve görev çubuğu'; Kind = 'toggle'
       Title = 'Ayrıntılı kopyalama penceresi'; Desc = 'Dosya kopyalarken hız grafiği ve ayrıntılar baştan açık.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager' 'EnthusiastMode' 0) -eq 1 }
       On  = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager' 'EnthusiastMode' 1 }
       Off = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager' 'EnthusiastMode' 0 } }

    # ---------------------------------------------------- Performans
    @{ Section = 'Performans'; Kind = 'toggle'; Reboot = $true
       Title = 'Gereksiz arka plan hizmetleri kapalı'
       Desc  = 'Telemetri, tanılama ve az kullanılan hizmetler çalışmaz; daha az RAM ve işlemci. Kapatınca tüm hizmetler Windows varsayılanına döner.'
       Get = { $l = Get-ExodusServices; $m = if ((Get-ExodusMode) -eq 'Superlite') { 'superlite' } else { 'lite' }
               $t = @($l | Where-Object { $null -ne $_.$m }); $ok = 0
               foreach ($x in $t) { if ((Get-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$($x.name)" 'Start' -1) -eq $x.$m) { $ok++ } }
               $t.Count -gt 0 -and $ok -ge [math]::Ceiling($t.Count / 2) }
       On  = { $m = if ((Get-ExodusMode) -eq 'Superlite') { 'superlite' } else { 'lite' }
               foreach ($x in Get-ExodusServices) { if ($null -ne $x.$m -and (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$($x.name)")) { Set-ServiceStart $x.name $x.$m } } }
       Off = { foreach ($x in Get-ExodusServices) { if (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$($x.name)") { Set-ServiceStart $x.name $x.default } } } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'ExodusOS Memory (otomatik bellek iyileştirme)'
       Desc  = 'Sistemle açılır, kapanınca kapanır. 3 dakikada bir, bildirim göstermeden kullanılmayan önbelleği boşaltır; bellek %50''yi geçince arka plandaki programları küçültür. Öndeki pencereye ve oyunlara dokunmaz.'
       Get = { Test-MemoryOptimizer }
       On  = { Set-MemoryOptimizer $true }
       Off = { Set-MemoryOptimizer $false } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'Nihai Performans güç planı'; Desc = 'Masaüstü bilgisayarlar için en yüksek performans. Dizüstünde pil ömrünü kısaltır.'
       Get = { (powercfg /getactivescheme) -match 'Nihai|Ultimate|ExodusOS' }
       On  = {
           $out = powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61
           $guid = [regex]::Match("$out", '[0-9a-f]{8}-[0-9a-f-]{27}').Value
           if ($guid) { powercfg -changename $guid 'ExodusOS Nihai Performans' | Out-Null; powercfg -setactive $guid; Write-Log '✓ Nihai Performans etkin.' }
           else { Write-Log '✗ Güç planı oluşturulamadı.' } }
       Off = { powercfg -setactive 381b4222-f694-41f0-9685-ff5bb260df2e; Write-Log 'Dengeli güç planı etkin.' } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'Hazırda bekletme'; Desc = 'Kapalıyken diskte RAM kadar yer açılır; Hızlı Başlangıç da kapanır.'
       Get = { Test-Path "$env:SystemDrive\hiberfil.sys" }
       On  = { powercfg /hibernate on 2>&1 | Out-Null
               if (-not (Test-Path "$env:SystemDrive\hiberfil.sys")) { Write-Log '✗ Bu bilgisayar hazırda bekletmeyi desteklemiyor (donanım veya sanal makine).' } }
       Off = { powercfg /hibernate off } }
    @{ Section = 'Performans'; Kind = 'toggle'; Reboot = $true
       Title = 'Hızlı Başlangıç'; Desc = 'Açılışı hızlandırır; çift önyüklemede ve bazı sürücülerde soruna yol açabilir.'
       Get = { (Get-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 1) -eq 1 }
       On  = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 1 }
       Off = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0 } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'Animasyonlar ve saydamlık'; Desc = 'Kapatınca pencereler anında açılır, zayıf ekran kartlarında akıcılık artar.'
       Get = { (Get-Reg 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1') -eq '1' }
       On  = { Set-Reg 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1' 'String'; Set-Reg $Adv 'TaskbarAnimations' 1; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 1; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 0 }
       Off = { Set-Reg 'HKCU\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String'; Set-Reg $Adv 'TaskbarAnimations' 0; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' 'VisualFXSetting' 3 } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'Arka plan uygulamaları'; Desc = 'Mağaza uygulamalarının kapalıyken arka planda çalışması.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 0) -ne 1 }
       On  = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 0 }
       Off = { Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1 } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'Arama dizini'; Desc = 'Dosya içeriği aramasını hızlandırır ama diski ve işlemciyi kullanır.'
       Get = { (Get-ServiceStart 'WSearch') -ne 4 }
       On  = { Set-ServiceStart WSearch 2; Start-Service WSearch -ErrorAction SilentlyContinue }
       Off = { Stop-Service WSearch -Force -ErrorAction SilentlyContinue; Set-ServiceStart WSearch 4 } }
    @{ Section = 'Performans'; Kind = 'toggle'
       Title = 'SysMain (Superfetch)'; Desc = 'Sık kullanılan uygulamaları önceden belleğe alır. SSD''li sistemlerde kapatılabilir.'
       Get = { (Get-ServiceStart 'SysMain') -ne 4 }
       On  = { Set-ServiceStart SysMain 2; Start-Service SysMain -ErrorAction SilentlyContinue }
       Off = { Stop-Service SysMain -Force -ErrorAction SilentlyContinue; Set-ServiceStart SysMain 4 } }
    @{ Section = 'Performans'; Kind = 'toggle'; Reboot = $true
       Title = 'Bellek bütünlüğü (HVCI)'; Desc = 'Güvenlik özelliği; kapatmak oyunlarda birkaç FPS kazandırabilir ama korumayı azaltır.'
       Get = { (Get-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 0) -eq 1 }
       On  = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 1 }
       Off = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 0 }
       Warn = 'Bellek bütünlüğünü kapatmak çekirdek düzeyindeki korumayı azaltır. Devam edilsin mi?' }

    # ---------------------------------------------------- Oyun
    @{ Section = 'Oyun'; Kind = 'button'; Label = 'Klasör seç'
       Title = 'Oyun klasörünü Defender taramasından hariç tut'
       Desc  = 'Seçtiğiniz oyun klasörü (ör. Steam\steamapps) taranmaz: oyunlar daha hızlı yüklenir, takılma azalır. Koruma diğer her yerde açık kalır.'
       Run   = { if ((Get-Service WinDefend -ErrorAction SilentlyContinue).Status -ne 'Running') { Write-Log 'Defender kapalı; hariç tutmaya gerek yok.'; return }
                 Add-Type -AssemblyName System.Windows.Forms
                 $d = New-Object System.Windows.Forms.FolderBrowserDialog
                 $d.Description = L 'Defender taramasından hariç tutulacak oyun klasörünü seçin'
                 if ($d.ShowDialog() -eq 'OK' -and $d.SelectedPath) {
                     Add-MpPreference -ExclusionPath $d.SelectedPath
                     Write-Log "✓ Taramadan hariç tutuldu: $($d.SelectedPath)"
                 } else { Write-Log 'İptal edildi.' } } }
    @{ Section = 'Oyun'; Kind = 'toggle'
       Title = 'Oyun Modu'; Desc = 'Oyun açıkken arka plan işlerini ve güncellemeleri kısar.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1) -ne 0 }
       On  = { Set-Reg 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1 }
       Off = { Set-Reg 'HKCU\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0 } }
    @{ Section = 'Oyun'; Kind = 'toggle'
       Title = 'Arka planda oyun kaydı (Game DVR)'; Desc = 'Son anları sürekli kaydeder; kapatmak performansı artırır.'
       Get = { (Get-Reg 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 1) -ne 0 }
       On  = { Set-Reg 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 1; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 1 }
       Off = { Set-Reg 'HKCU\System\GameConfigStore' 'GameDVR_Enabled' 0; Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0 } }
    @{ Section = 'Oyun'; Kind = 'toggle'
       Title = 'Fare hızlandırma'; Desc = '"İşaretçi hassasiyetini artır". Oyunlarda tutarlı nişan için kapatın.'
       Get = { (Get-Reg 'HKCU\Control Panel\Mouse' 'MouseSpeed' '1') -ne '0' }
       On  = { Set-Reg 'HKCU\Control Panel\Mouse' 'MouseSpeed' '1' 'String'; Set-Reg 'HKCU\Control Panel\Mouse' 'MouseThreshold1' '6' 'String'; Set-Reg 'HKCU\Control Panel\Mouse' 'MouseThreshold2' '10' 'String' }
       Off = { Set-Reg 'HKCU\Control Panel\Mouse' 'MouseSpeed' '0' 'String'; Set-Reg 'HKCU\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'; Set-Reg 'HKCU\Control Panel\Mouse' 'MouseThreshold2' '0' 'String' } }
    @{ Section = 'Oyun'; Kind = 'toggle'; Reboot = $true
       Title = 'Donanım hızlandırmalı GPU zamanlama'; Desc = 'Destekleyen ekran kartlarında gecikmeyi azaltır.'
       Get = { (Get-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 1) -eq 2 }
       On  = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2 }
       Off = { Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 1 } }
    @{ Section = 'Oyun'; Kind = 'toggle'
       Title = 'Pencereli oyun iyileştirmeleri'; Desc = 'Pencereli/kenarlıksız oyunlarda gecikmeyi azaltır ve Otomatik HDR''ı mümkün kılar.'
       Get = { (Get-Reg 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings' '') -match 'SwapEffectUpgradeEnable=1' }
       On  = { Set-Reg 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable=1;' 'String' }
       Off = { Set-Reg 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable=0;' 'String' } }
)

# ============================================================ BAKIM
$Global:Maintenance = @(
    @{ Section = 'Temizlik'; Kind = 'button'; Label = 'Temizle'
       Title = 'Geçici dosyaları temizle'
       Desc  = 'Kullanıcı ve Windows geçici dosyaları, güncelleme indirmeleri, küçük resim önbelleği, çöp kutusu.'
       Run   = {
           $before = (Get-PSDrive C).Free
           foreach ($p in "$env:TEMP\*", "$env:SystemRoot\Temp\*", "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db",
                          "$env:LOCALAPPDATA\CrashDumps\*", "$env:SystemRoot\Logs\CBS\*.log") {
               Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue }
           Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue
           Remove-Item "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
           Start-Service bits -ErrorAction SilentlyContinue
           Clear-RecycleBin -Force -ErrorAction SilentlyContinue
           $freed = [math]::Round(((Get-PSDrive C).Free - $before) / 1MB)
           Write-Log "✓ Temizlik bitti. Açılan alan: $freed MB"
       } }
    @{ Section = 'Temizlik'; Kind = 'button'; Label = 'Küçült'
       Title = 'Bileşen deposunu küçült (WinSxS)'
       Desc  = 'Eski güncelleme dosyalarını siler. Birkaç GB açabilir; sonrasında yüklü güncellemeler kaldırılamaz.'
       Warn  = 'Bu işlemden sonra yüklü güncellemeler geri alınamaz ve 10-30 dakika sürebilir. Devam edilsin mi?'
       Run   = { Write-Log 'DISM çalışıyor, uzun sürebilir...'
                 & dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase 2>&1 | Where-Object { "$_" -match '\S' -and "$_" -notmatch '^\[' } | ForEach-Object { Write-Log "  $_" } } }
    @{ Section = 'Onarım'; Kind = 'button'; Label = 'Onar'
       Title = 'Sistem dosyalarını onar'
       Desc  = 'DISM ile Windows görüntüsünü, ardından SFC ile sistem dosyalarını onarır (internet gerekir).'
       Run   = { Write-Log 'DISM RestoreHealth...'
                 & dism.exe /Online /Cleanup-Image /RestoreHealth 2>&1 | Where-Object { "$_" -match 'işlem|operation|hata|error' } | ForEach-Object { Write-Log "  $_" }
                 Write-Log 'SFC taraması...'
                 $out = & sfc.exe /scannow 2>&1 | Out-String
                 $out = $out -replace "`0", ''
                 Write-Log ("  " + (($out -split "`r?`n") | Where-Object { $_ -match '\S' } | Select-Object -Last 2) -join ' ')
                 Write-Log '✓ Onarım bitti.' } }
    @{ Section = 'Onarım'; Kind = 'button'; Label = 'Sıfırla'; Reboot = $true
       Title = 'Ağı sıfırla'
       Desc  = 'İnternet bağlantı sorunlarında: Winsock, TCP/IP ve DNS önbelleğini sıfırlar.'
       Run   = { ipconfig /flushdns | Out-Null; netsh winsock reset | Out-Null; netsh int ip reset | Out-Null; ipconfig /release | Out-Null; ipconfig /renew | Out-Null
                 Write-Log '✓ Ağ ayarları sıfırlandı.' } }
    @{ Section = 'Onarım'; Kind = 'button'; Label = 'Sıfırla'
       Title = 'Windows Update''i sıfırla'
       Desc  = 'Güncellemeler takılıyor veya hata veriyorsa güncelleme önbelleğini sıfırlar.'
       Run   = { Stop-Service wuauserv, bits, cryptsvc -Force -ErrorAction SilentlyContinue
                 Remove-Item "$env:SystemRoot\SoftwareDistribution.old", "$env:SystemRoot\System32\catroot2.old" -Recurse -Force -ErrorAction SilentlyContinue
                 Rename-Item "$env:SystemRoot\SoftwareDistribution" 'SoftwareDistribution.old' -ErrorAction SilentlyContinue
                 Rename-Item "$env:SystemRoot\System32\catroot2" 'catroot2.old' -ErrorAction SilentlyContinue
                 Start-Service cryptsvc, bits -ErrorAction SilentlyContinue
                 if ((Get-ServiceStart wuauserv) -ne 4) { Start-Service wuauserv -ErrorAction SilentlyContinue }
                 Write-Log '✓ Windows Update önbelleği sıfırlandı.' } }
    @{ Section = 'Onarım'; Kind = 'button'; Label = 'Yeniden başlat'
       Title = 'Gezgin''i yeniden başlat'; Desc = 'Görev çubuğu veya masaüstü takıldığında.'
       Run   = { Restart-Explorer; Write-Log '✓ Gezgin yeniden başlatıldı.' } }
    @{ Section = 'Güvenlik ağı'; Kind = 'button'; Label = 'Oluştur'
       Title = 'Geri yükleme noktası oluştur'
       Desc  = 'Büyük değişikliklerden önce önerilir. Sorun çıkarsa sistemi bu ana döndürebilirsiniz.'
       Run   = { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
                 Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0
                 Checkpoint-Computer -Description ("ExodusOS Toolbox " + (Get-Date -Format 'yyyy-MM-dd HH:mm')) -RestorePointType MODIFY_SETTINGS
                 Write-Log '✓ Geri yükleme noktası oluşturuldu.' } }
    @{ Section = 'Güvenlik ağı'; Kind = 'button'; Label = 'Aç'
       Title = 'Sistem Geri Yükleme'; Desc = 'Önceki bir geri yükleme noktasına dönmek için Windows aracını açar.'
       Run   = { Start-Process rstrui.exe } }
    @{ Section = 'Güncelleme'; Kind = 'button'; Label = 'Güncelle'
       Title = 'Tüm uygulamaları güncelle'; Desc = 'winget ile yüklü tüm programların yeni sürümlerini kurar.'
       Run   = { if (-not (Test-Winget)) { Write-Log 'winget bulunamadı.'; return }
                 Invoke-Winget -Name 'Uygulamalar güncelleniyor' -WingetArgs @('upgrade', '--all', '--silent', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
                 Write-Log '✓ Uygulama güncellemesi bitti.' } }
    @{ Section = 'Güncelleme'; Kind = 'button'; Label = 'Aç'
       Title = 'Ekran kartı sürücüsü'
       Desc  = 'Ekran kartınızı tanır ve üreticinin (NVIDIA, AMD, Intel) resmi sürücü sayfasını açar. Oyunlar için en güncel sürücü önerilir.'
       Run   = { $g = (Get-CimInstance Win32_VideoController | ForEach-Object Name) -join ' '
                 $u = if ($g -match 'NVIDIA') { 'https://www.nvidia.com/software/nvidia-app/' }
                      elseif ($g -match 'AMD|Radeon') { 'https://www.amd.com/support/download/drivers.html' }
                      elseif ($g -match 'Intel') { 'https://www.intel.com/content/www/us/en/support/detect.html' }
                      else { $null }
                 Write-Log "  $g"
                 if ($u) { Start-Process $u } else { Write-Log '✗ Ekran kartı tanınamadı. Windows Update sürücüyü otomatik kurar.' } } }
    @{ Section = 'Güncelleme'; Kind = 'toggle'
       Title = 'Uygulamaları otomatik güncelle'
       Desc  = 'Toolbox''tan kurulan uygulamalar oturum açıldıktan 15 dakika sonra ve her gün sessizce güncellenir. Oyun veya tam ekran uygulama açıkken beklenir.'
       Get = { Test-AppAutoUpdate }
       On  = { Set-AppAutoUpdate $true }
       Off = { Set-AppAutoUpdate $false } }
    @{ Section = 'Güncelleme'; Kind = 'button'; Label = 'Denetle'
       Title = 'Windows güncellemelerini denetle'; Desc = 'Windows Update ayarlarını açar (Elle modunda güncellemek için).'
       Run   = { if ((Get-ServiceStart wuauserv) -eq 4) { Write-Log '✗ Windows Update kapalı. Bileşenler sayfasından "Elle" veya "Otomatik" yapın.'; return }
                 Start-Process 'ms-settings:windowsupdate-action' } }
)

# ============================================================ UYGULAMALAR (winget)
# Id: winget kimliği; 12 haneli olanlar Microsoft Store kimliğidir.
$Global:Apps = [ordered]@{
    'Tarayıcılar'        = @(
        @{ Name = 'Firefox';          Id = 'Mozilla.Firefox' }
        @{ Name = 'Google Chrome';    Id = 'Google.Chrome' }
        @{ Name = 'Brave';            Id = 'Brave.Brave' }
        @{ Name = 'Opera GX';         Id = 'Opera.OperaGX' }
        @{ Name = 'Microsoft Edge';   Id = 'Microsoft.Edge' }
        @{ Name = 'LibreWolf';        Id = 'LibreWolf.LibreWolf' })
    'İletişim'           = @(
        @{ Name = 'Discord';          Id = 'Discord.Discord' }
        @{ Name = 'Telegram';         Id = 'Telegram.TelegramDesktop' }
        @{ Name = 'WhatsApp';         Id = '9NKSQGP7F2NH' }
        @{ Name = 'Zoom';             Id = 'Zoom.Zoom' }
        @{ Name = 'Microsoft Teams';  Id = 'Microsoft.Teams' })
    'Oyun'               = @(
        @{ Name = 'Steam';            Id = 'Valve.Steam' }
        @{ Name = 'Epic Games';       Id = 'EpicGames.EpicGamesLauncher' }
        @{ Name = 'EA App';           Id = 'ElectronicArts.EADesktop' }
        @{ Name = 'Ubisoft Connect';  Id = 'Ubisoft.Connect' }
        @{ Name = 'GOG Galaxy';       Id = 'GOG.Galaxy' }
        @{ Name = 'Battle.net';       Id = 'Blizzard.BattleNet' }
        @{ Name = 'Xbox';             Id = '9MV0B5HZVK9Z' }
        @{ Name = 'MSI Afterburner';  Id = 'Guru3D.Afterburner' })
    'Oyun için gerekenler' = @(
        @{ Name = 'Visual C++ 2015-2022 (x64)'; Id = 'Microsoft.VCRedist.2015+.x64' }
        @{ Name = 'Visual C++ 2015-2022 (x86)'; Id = 'Microsoft.VCRedist.2015+.x86' }
        @{ Name = 'Visual C++ 2013 (x64)';      Id = 'Microsoft.VCRedist.2013.x64' }
        @{ Name = 'Visual C++ 2010 (x64)';      Id = 'Microsoft.VCRedist.2010.x64' }
        @{ Name = 'DirectX (Haziran 2010)';     Id = 'Microsoft.DirectX' }
        @{ Name = '.NET Desktop Runtime 8';     Id = 'Microsoft.DotNet.DesktopRuntime.8' }
        @{ Name = '.NET Desktop Runtime 9';     Id = 'Microsoft.DotNet.DesktopRuntime.9' }
        @{ Name = 'Java (Temurin 21)';          Id = 'EclipseAdoptium.Temurin.21.JRE' })
    'Medya'              = @(
        @{ Name = 'VLC';              Id = 'VideoLAN.VLC' }
        @{ Name = 'Spotify';          Id = 'Spotify.Spotify' }
        @{ Name = 'OBS Studio';       Id = 'OBSProject.OBSStudio' }
        @{ Name = 'K-Lite Codec';     Id = 'CodecGuide.K-LiteCodecPack.Standard' }
        @{ Name = 'GIMP';             Id = 'GIMP.GIMP.3' }
        @{ Name = 'Audacity';         Id = 'Audacity.Audacity' }
        @{ Name = 'HandBrake';        Id = 'HandBrake.HandBrake' })
    'Araçlar'            = @(
        @{ Name = '7-Zip';            Id = '7zip.7zip' }
        @{ Name = 'Notepad++';        Id = 'Notepad++.Notepad++' }
        @{ Name = 'Everything';       Id = 'voidtools.Everything' }
        @{ Name = 'PowerToys';        Id = 'Microsoft.PowerToys' }
        @{ Name = 'ShareX';           Id = 'ShareX.ShareX' }
        @{ Name = 'qBittorrent';      Id = 'qBittorrent.qBittorrent' }
        @{ Name = 'Bitwarden';        Id = 'Bitwarden.Bitwarden' }
        @{ Name = 'AnyDesk';          Id = 'AnyDesk.AnyDesk' }
        @{ Name = 'Rufus';            Id = 'Rufus.Rufus' }
        @{ Name = 'Ventoy';           Id = 'Ventoy.Ventoy' })
    'Ofis'               = @(
        @{ Name = 'LibreOffice';      Id = 'TheDocumentFoundation.LibreOffice' }
        @{ Name = 'OnlyOffice';       Id = 'ONLYOFFICE.DesktopEditors' }
        @{ Name = 'Adobe Acrobat Reader'; Id = 'Adobe.Acrobat.Reader.64-bit' }
        @{ Name = 'SumatraPDF';       Id = 'SumatraPDF.SumatraPDF' }
        @{ Name = 'Obsidian';         Id = 'Obsidian.Obsidian' })
    'Donanım'            = @(
        @{ Name = 'CPU-Z';            Id = 'CPUID.CPU-Z' }
        @{ Name = 'GPU-Z';            Id = 'TechPowerUp.GPU-Z' }
        @{ Name = 'HWiNFO';           Id = 'REALiX.HWiNFO' }
        @{ Name = 'CrystalDiskInfo';  Id = 'CrystalDewWorld.CrystalDiskInfo' }
        @{ Name = 'CrystalDiskMark';  Id = 'CrystalDewWorld.CrystalDiskMark' }
        @{ Name = 'AMD Software';     Id = 'AMD.AMDSoftwareCloudEdition' })
    'Geliştirici'        = @(
        @{ Name = 'Visual Studio Code'; Id = 'Microsoft.VisualStudioCode' }
        @{ Name = 'Git';              Id = 'Git.Git' }
        @{ Name = 'Python 3.13';      Id = 'Python.Python.3.13' }
        @{ Name = 'Node.js LTS';      Id = 'OpenJS.NodeJS.LTS' }
        @{ Name = 'Windows Terminal'; Id = 'Microsoft.WindowsTerminal' })
}

# Hazır paketler: tek tıkla birden çok uygulama seç
$Global:AppBundles = [ordered]@{
    'Oyuncu'    = @('Valve.Steam', 'EpicGames.EpicGamesLauncher', 'Discord.Discord', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86', 'Microsoft.DirectX', 'Microsoft.DotNet.DesktopRuntime.8', 'Guru3D.Afterburner')
    'Temel'     = @('Mozilla.Firefox', '7zip.7zip', 'VideoLAN.VLC', 'Notepad++.Notepad++', 'SumatraPDF.SumatraPDF', 'Microsoft.VCRedist.2015+.x64')
    'Öğrenci'   = @('Google.Chrome', 'TheDocumentFoundation.LibreOffice', 'Zoom.Zoom', 'Obsidian.Obsidian', '7zip.7zip')
    'Yayıncı'   = @('OBSProject.OBSStudio', 'Discord.Discord', 'Spotify.Spotify', 'ShareX.ShareX', 'Audacity.Audacity')
}
