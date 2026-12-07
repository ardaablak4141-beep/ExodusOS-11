# ExodusOS Lite - kurulumun "specialize" aşamasında SYSTEM olarak çalışır.
# Log: C:\Windows\Setup\Scripts\lite.log
$ErrorActionPreference = 'Continue'
Start-Transcript -Path 'C:\Windows\Setup\Scripts\lite.log' -Append | Out-Null
$mode = (Get-Content 'C:\Windows\Setup\Scripts\mode.txt' -ErrorAction SilentlyContinue | Select-Object -First 1)
if (-not $mode) { $mode = 'lite' }
$modeName = if ($mode -eq 'superlite') { 'Superlite' } else { 'Lite' }
Write-Output "ExodusOS mod: $modeName"

# ---------------- 1. Gereksiz uygulamalar ----------------
# Store, Fotoğraflar, Hesap Makinesi, Not Defteri, Paint, Terminal, Ekran Alıntısı, winget KORUNUR.
$remove = @(
  'Clipchamp.Clipchamp'
  'Microsoft.549981C3F5F10'            # Cortana
  'Microsoft.BingNews'
  'Microsoft.BingSearch'
  'Microsoft.BingWeather'
  'Microsoft.Copilot'
  'Microsoft.Windows.Ai.Copilot.Provider'
  'Microsoft.GamingApp'
  'Microsoft.GetHelp'
  'Microsoft.Getstarted'
  'Microsoft.MicrosoftOfficeHub'
  'Microsoft.MicrosoftSolitaireCollection'
  'Microsoft.MicrosoftStickyNotes'
  'Microsoft.OutlookForWindows'
  'Microsoft.People'
  'Microsoft.PowerAutomateDesktop'
  'Microsoft.Todos'
  'Microsoft.WindowsAlarms'
  'microsoft.windowscommunicationsapps'
  'Microsoft.WindowsFeedbackHub'
  'Microsoft.WindowsMaps'
  'Microsoft.WindowsSoundRecorder'
  'Microsoft.Xbox.TCUI'
  'Microsoft.XboxApp'
  'Microsoft.XboxGameOverlay'
  'Microsoft.XboxGamingOverlay'
  'Microsoft.XboxSpeechToTextOverlay'
  'Microsoft.YourPhone'
  'Microsoft.ZuneMusic'
  'Microsoft.ZuneVideo'
  'MicrosoftCorporationII.MicrosoftFamily'
  'MicrosoftCorporationII.QuickAssist'
  'MicrosoftTeams'
  'MSTeams'
  'Microsoft.Windows.DevHome'
  'MicrosoftWindows.Client.WebExperience'   # Widgets
  'MicrosoftWindows.CrossDevice'            # Telefon bağlantısı arka plan servisi
  'Microsoft.StartExperiencesApp'
  'Microsoft.Edge.GameAssist'
)
if ($mode -eq 'superlite') {
  $remove += @(
    'Microsoft.WindowsCamera'
    'Microsoft.Windows.Photos'
    'Microsoft.ScreenSketch'
    'Microsoft.MicrosoftEdge.Stable'
    'Microsoft.Xbox.IdentityProvider'
    'Microsoft.XboxIdentityProvider'
    'Microsoft.WidgetsPlatformRuntime'
  )
}
Get-AppxProvisionedPackage -Online | Where-Object { $remove -contains $_.DisplayName } | ForEach-Object {
  Write-Output "Kaldırılıyor: $($_.DisplayName)"
  Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null
}

# ---------------- 2. Sistem geneli kayıt ayarları ----------------
function Set-Reg($path, $name, $value, $type = 'DWord') {
  # PowerShell kayıt sağlayıcısı: reg.exe'nin aksine tırnakları (JSON vb.) bozmaz
  $p = 'Registry::' + ($path -replace '^HKLM\\', 'HKEY_LOCAL_MACHINE\' -replace '^HKCU\\', 'HKEY_CURRENT_USER\' -replace '^HKU\\', 'HKEY_USERS\')
  if (-not (Test-Path -LiteralPath $p)) { New-Item -Path $p -Force | Out-Null }
  $pt = if ($type -eq 'String') { 'String' } else { 'DWord' }
  try { New-ItemProperty -LiteralPath $p -Name $name -Value $value -PropertyType $pt -Force -ErrorAction Stop | Out-Null }
  catch { Write-Output "Not: $name yazılamadı (Windows tarafından korunuyor), atlandı." }
}
function Invoke-Reg {
  # reg.exe başarı mesajını hata akışına yazar; günlükte sahte hata görünmesin diye sessiz çalıştırılır
  $a = ($args | ForEach-Object { '"' + $_ + '"' }) -join ' '
  & cmd.exe /c "reg.exe $a >nul 2>&1"
}

# Telemetri / reklam / önerilen uygulamalar
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection'  'AllowTelemetry' 0
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent'    'DisableWindowsConsumerFeatures' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 1
# Copilot, Recall, Widgets, Teams sohbet
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'  'TurnOffWindowsCopilot' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'       'DisableAIDataAnalysis' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Dsh'                     'AllowNewsAndInterests' 0
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Chat'    'ChatIcon' 3
# OneDrive ve Edge geri gelmesin
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive'        'DisableFileSyncNGSC' 1
Set-Reg 'HKLM\SOFTWARE\Microsoft\EdgeUpdate'                       'DoNotUpdateToEdgeWithChromium' 1
# Ayrılmış depolamayı kapat (~7 GB geri kazanılır)
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\ReserveManager' 'ShippedWithReserves' 0
# İnternet olmadan kurulum seçeneği
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE'      'BypassNRO' 1

# Telemetri servisleri
foreach ($svc in 'DiagTrack', 'dmwappushservice') {
  & sc.exe config $svc start= disabled | Out-Null
}

# Telemetri zamanlanmış görevleri
$tasks = @(
  '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
  '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
  '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
  '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
  '\Microsoft\Windows\Feedback\Siuf\DmClient'
  '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
)
foreach ($t in $tasks) {
  $tp = ($t -replace '[^\\]+$', ''); $tn = ($t -split '\\')[-1]
  $task = Get-ScheduledTask -TaskPath $tp -TaskName $tn -ErrorAction SilentlyContinue
  if ($task) { $task | Disable-ScheduledTask | Out-Null }
}

# ---------------- 3. Yeni kullanıcılar için varsayılan ayarlar ----------------
Invoke-Reg load 'HKU\DefaultUser' 'C:\Users\Default\NTUSER.DAT'
$u = 'HKU\DefaultUser\Software'
Set-Reg "$u\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration" 'IsResumeAllowed' 0   # telefondan devam (46 MB) yok
Set-Reg "$u\Microsoft\Windows\CurrentVersion\SearchSettings" 'IsDynamicSearchBoxEnabled' 0            # arama vurguları yok
# Duvar kağıdı Windows tarafından %85 kaliteyle yeniden sıkıştırılmasın (koyu geçişlerde kareleşme yapar)
Set-Reg 'HKU\DefaultUser\Control Panel\Desktop' 'JPEGImportQuality' 100
Invoke-Reg delete "$u\Microsoft\Windows\CurrentVersion\Run" /v OneDriveSetup /f
$cdm = "$u\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
foreach ($n in 'ContentDeliveryAllowed','OemPreInstalledAppsEnabled','PreInstalledAppsEnabled',
               'SilentInstalledAppsEnabled','SoftLandingEnabled','SubscribedContentEnabled',
               'SystemPaneSuggestionsEnabled','SubscribedContent-338388Enabled',
               'SubscribedContent-338389Enabled','SubscribedContent-353694Enabled',
               'SubscribedContent-353696Enabled') {
  Set-Reg $cdm $n 0
}
$adv = "$u\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
Set-Reg $adv 'TaskbarMn' 0            # Sohbet butonu
Set-Reg $adv 'ShowCopilotButton' 0
Set-Reg $adv 'Start_IrisRecommendations' 0
Set-Reg $adv 'HideFileExt' 0          # Dosya uzantılarını göster
Set-Reg "$u\Microsoft\Windows\CurrentVersion\Search" 'SearchboxTaskbarMode' 1   # Arama: sadece ikon
Set-Reg "$u\Policies\Microsoft\Windows\Explorer" 'DisableSearchBoxSuggestions' 1 # Başlat'ta Bing yok
Set-Reg "$u\Policies\Microsoft\Windows\WindowsCopilot" 'TurnOffWindowsCopilot' 1
Set-Reg "$u\Microsoft\Windows\CurrentVersion\AdvertisingInfo" 'Enabled' 0
$theme = "$u\Microsoft\Windows\CurrentVersion\Themes\Personalize"
Set-Reg $theme 'AppsUseLightTheme' 0     # Koyu tema
Set-Reg $theme 'SystemUsesLightTheme' 0
Set-Reg $theme 'EnableTransparency' 1
$wpDir = 'C:\Windows\Web\Wallpaper\ExodusOS'
Set-Reg "$u\Control Panel\Desktop" 'WallPaper' "$wpDir\exodus.jpg" 'String'
Set-Reg "$u\Control Panel\Desktop" 'WallpaperStyle' '10' 'String'   # Doldur
# Ayarlar > Arka plan'daki "son resimler" listesi: seçenekler tek tıkla seçilsin
$hist = "$u\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers"
$i = 0
foreach ($n in 'exodus','ufuk','gezegen','galaksi','gol') {
  Set-Reg $hist "BackgroundHistoryPath$i" "$wpDir\$n.jpg" 'String'
  $i++
}
# Kilit ekranında Spotlight yerine ExodusOS resmi (img100); kullanıcı istediğini seçebilir
Set-Reg $cdm 'RotatingLockScreenEnabled' 0
Set-Reg $cdm 'RotatingLockScreenOverlayEnabled' 0
[gc]::Collect()
Invoke-Reg unload 'HKU\DefaultUser'

# ---------------- ExodusOS kimliği ----------------
$oem = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
Set-Reg $oem 'Manufacturer' 'ExodusOS' 'String'
Set-Reg $oem 'Model' "ExodusOS 11 $modeName" 'String'
Set-Reg $oem 'Logo' 'C:\Windows\Web\ExodusOS\oemlogo.bmp' 'String'
Set-Reg $oem 'SupportHours' "ExodusOS 11 $modeName - kişisel kullanım derlemesi" 'String'
# Kilit ekranı politika ile ZORLANMAZ: varsayılan img100.jpg (ExodusOS), kullanıcı Ayarlar'dan
# C:\Windows\Web\Screen içindeki 6 resimden birini ya da kendi resmini seçebilir.

# ---------------- Gereksiz arka plan hizmetleri ----------------
# Liste: Toolbox\services.json (Toolbox aynı listeyle geri alabilir). Telemetri, tanılama, az kullanılan özellikler
# kapanır; Superlite'ta keşif/eşitleme/önbellekleme hizmetleri de. Ses, ağ, güvenlik, Store, Xbox girişi kalır.
$svcList = 'C:\Program Files\ExodusOS\Toolbox\services.json'
if (Test-Path $svcList) {
  $n = 0; $skip = @()
  foreach ($sv in (Get-Content $svcList -Raw -Encoding UTF8 | ConvertFrom-Json)) {
    $target = if ($mode -eq 'superlite') { $sv.superlite } else { $sv.lite }
    if ($null -eq $target) { continue }
    $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$($sv.name)"
    if (-not (Test-Path $k)) { continue }
    try { Set-ItemProperty -Path $k -Name Start -Value ([int]$target) -Type DWord -ErrorAction Stop; $n++ }
    catch { $skip += $sv.name }
  }
  Write-Output "Arka plan hizmetleri: $n hizmet ayarlandı."
  if ($skip) { Write-Output ("Not: korumalı, atlandı: " + ($skip -join ', ')) }
}

# ---------------- Maksimum hafiflik: görevler, arama içeriği, hazırda bekletme ----------------
# Hizmetler aynı svchost süreçlerinde gruplanır: ~30 daha az süreç, daha az bellek (yalıtım biraz azalır)
Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control' 'SvcHostSplitThresholdInKB' 67108864
# Güncellemeler başka bilgisayarlarla eşler arası paylaşılmaz (arka planda yükleme trafiği yok)
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'ConnectedSearchUseWeb' 0
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' 1
# Telemetri, deneyim ve tanılama amaçlı zamanlanmış görevler (güncelleme, saat, TRIM/defrag, dil, .NET, TPM'e dokunulmaz)
$tasks = @(
  'Application Experience\MareBackup', 'Application Experience\Microsoft Compatibility Appraiser Exp', 'Application Experience\PcaPatchDbTask',
  'Application Experience\StartupAppTask', 'Application Experience\Microsoft Compatibility Appraiser', 'Application Experience\ProgramDataUpdater',
  'Autochk\Proxy', 'CloudExperienceHost\CreateObjectTask', 'ConsentUX\UnifiedConsent\UnifiedConsentSyncTask', 'CloudRestore\Backup', 'CloudRestore\Restore',
  'Customer Experience Improvement Program\Consolidator', 'Customer Experience Improvement Program\UsbCeip', 'Customer Experience Improvement Program\KernelCeipTask',
  'Device Information\Device', 'Device Information\Device User', 'DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector', 'DiskFootprint\Diagnostics',
  'Feedback\Siuf\DmClient', 'Feedback\Siuf\DmClientOnScenarioDownload',
  'Flighting\FeatureConfig\BootstrapUsageDataReporting', 'Flighting\FeatureConfig\GovernedFeatureUsageProcessing', 'Flighting\FeatureConfig\UsageDataFlushing',
  'Flighting\FeatureConfig\UsageDataReceiver', 'Flighting\FeatureConfig\UsageDataReporting', 'Flighting\OneSettings\RefreshCache',
  'Maintenance\WinSAT', 'Maps\MapsToastTask', 'Maps\MapsUpdateTask', 'MemoryDiagnostic\ProcessMemoryDiagnosticEvents', 'MemoryDiagnostic\AutomaticOfflineMemoryDiagnostic',
  'PerformanceTrace\ShowFeedbackToast', 'PerformanceTrace\WhesvcToast', 'PI\Sqm-Tasks', 'Power Efficiency Diagnostics\AnalyzeSystem',
  'Sustainability\SustainabilityTelemetry', 'Sustainability\PowerGridForecastTask', 'Speech\SpeechModelDownloadTask', 'Windows Error Reporting\QueueReporting',
  'Shell\FamilySafetyMonitor', 'Shell\FamilySafetyRefreshTask', 'RemoteAssistance\RemoteAssistanceTask', 'Diagnosis\RecommendedTroubleshootingScanner',
  'Diagnosis\Scheduled', 'AccountHealth\RecoverabilityToastTask', 'Work Folders\Work Folders Logon Synchronization', 'Work Folders\Work Folders Maintenance Work')
$nt = 0
foreach ($t in $tasks) {
  $path = '\Microsoft\Windows\' + (Split-Path $t -Parent) + '\'; $name = Split-Path $t -Leaf
  if (Get-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction SilentlyContinue) {
    try { Disable-ScheduledTask -TaskPath $path -TaskName $name -ErrorAction Stop | Out-Null; $nt++ } catch {} }
}
Write-Output "Zamanlanmış görevler: $nt kapatıldı."
# Hazırda bekletme dosyası küçük tür: Hızlı Başlangıç (hızlı açılış) kalır, dosya ~%60 küçülür
& cmd.exe /c "powercfg.exe /hibernate /type reduced >nul 2>&1"

# İlk açılıştan sonra bir kez, düşük öncelikle: gereksiz Windows bileşenlerini kaldır ve bileşen deposunu küçült
@'
$ErrorActionPreference = 'SilentlyContinue'
Start-Transcript 'C:\Windows\Setup\Scripts\slim.log' -Append | Out-Null
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'
$caps = 'App.StepsRecorder', 'Browser.InternetExplorer', 'Hello.Face', 'MathRecognizer', 'Media.WindowsMediaPlayer',
        'Microsoft.Windows.PowerShell.ISE', 'Print.Management.Console', 'Microsoft.Wallpapers.Extended', 'Language.Handwriting', 'Language.Speech', 'OneCoreUAP.OneSync'
foreach ($c in Get-WindowsCapability -Online | Where-Object { $_.State -eq 'Installed' }) {
  foreach ($k in $caps) { if ($c.Name -like "$k*") { "Kaldırılıyor: $($c.Name)"; Remove-WindowsCapability -Online -Name $c.Name | Out-Null } } }
foreach ($f in 'WorkFolders-Client', 'WindowsMediaPlayer', 'SmbDirect') {
  if ((Get-WindowsOptionalFeature -Online -FeatureName $f).State -eq 'Enabled') { "Kapatılıyor: $f"; Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart | Out-Null } }
"Bileşen deposu küçültülüyor"
& dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase /Quiet
"Bitti"
Stop-Transcript | Out-Null
'@ | Set-Content 'C:\Windows\Setup\Scripts\exodus-slim.ps1' -Encoding UTF8
Write-Output 'Hafifletme betiği hazır (ilk girişten 2 dk sonra, bir kez).'

# ---------------- ExodusOS Toolbox kısayolları ----------------
$tb = 'C:\Program Files\ExodusOS\Toolbox'
if (Test-Path "$tb\ExodusToolbox.exe") {
  # Toolbox'ın yerel çağrıları bir kez derlenir: Toolbox her açılışta derleme yapmaz (birkaç saniye kazanç)
  try {
    Add-Type -TypeDefinition (Get-Content "$tb\native.cs" -Raw -Encoding UTF8) -OutputAssembly "$tb\Exodus.Native.dll" -OutputType Library -ErrorAction Stop
    Write-Output 'Toolbox yerel DLL derlendi.'
  } catch { Write-Output "Not: Exodus.Native.dll derlenemedi (Toolbox yine açılır, biraz yavaş): $_" }
  $wsh = New-Object -ComObject WScript.Shell
  foreach ($lnk in 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\ExodusOS Toolbox.lnk',
                   'C:\Users\Public\Desktop\ExodusOS Toolbox.lnk') {
    $sc = $wsh.CreateShortcut($lnk)
    $sc.TargetPath = "$tb\ExodusToolbox.exe"
    $sc.Arguments = ''
    $sc.IconLocation = "$tb\ExodusToolbox.exe,0"
    $sc.WorkingDirectory = $tb
    $sc.Description = 'ExodusOS Toolbox'
    $sc.Save()
  }
  # Kısayollara uygulama kimliği: görev çubuğunda Toolbox penceresiyle aynı düğme ve aynı simge
  Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
namespace ExodusLnk {
  [StructLayout(LayoutKind.Sequential)] public struct PK { public Guid fmtid; public uint pid; }
  [StructLayout(LayoutKind.Explicit)] public struct PV { [FieldOffset(0)] public ushort vt; [FieldOffset(8)] public IntPtr p; }
  [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface IPropertyStore { int GetCount(out uint c); int GetAt(uint i, out PK k); int GetValue(ref PK k, out PV v);
    int SetValue(ref PK k, ref PV v); int Commit(); }
  public static class Aumid {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    static extern int SHGetPropertyStoreFromParsingName(string path, IntPtr bc, int flags, ref Guid riid, out IPropertyStore ps);
    public static int Set(string lnk, string id) {
      Guid g = typeof(IPropertyStore).GUID; IPropertyStore ps;
      int hr = SHGetPropertyStoreFromParsingName(lnk, IntPtr.Zero, 2, ref g, out ps); if (hr != 0) return hr;
      PK k = new PK { fmtid = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), pid = 5 };
      PV v = new PV { vt = 31, p = Marshal.StringToCoTaskMemUni(id) };
      hr = ps.SetValue(ref k, ref v); if (hr == 0) hr = ps.Commit();
      Marshal.FreeCoTaskMem(v.p); Marshal.ReleaseComObject(ps); return hr;
    }
  }
}
'@
  foreach ($lnk in 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\ExodusOS Toolbox.lnk', 'C:\Users\Public\Desktop\ExodusOS Toolbox.lnk') {
    $hr = [ExodusLnk.Aumid]::Set($lnk, 'ExodusOS.Toolbox'); if ($hr -ne 0) { Write-Output ("Not: kısayol kimliği yazılamadı 0x{0:X}" -f $hr) }
  }
  Write-Output 'Toolbox kısayolları oluşturuldu.'
  # ExodusOS Memory: masaüstü + Başlat (penceresi bellek durumunu gösterir; arka plan görevleri ilk girişte kurulur)
  foreach ($lnk in 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\ExodusOS Memory.lnk', 'C:\Users\Public\Desktop\ExodusOS Memory.lnk') {
    $sc = $wsh.CreateShortcut($lnk)
    $sc.TargetPath = "$tb\ExodusMemory.exe"; $sc.Arguments = ''; $sc.IconLocation = "$tb\ExodusMemory.exe,0"
    $sc.WorkingDirectory = $tb; $sc.Description = 'ExodusOS Memory'; $sc.Save()
  }
  Write-Output 'ExodusOS Memory kısayolları oluşturuldu.'

  # Toolbox silinemez: System32 gibi sahibi TrustedInstaller, herkes (yöneticiler dahil) sadece okuyup çalıştırır.
  # SID'ler dil bağımsızdır: TrustedInstaller, SYSTEM, Administrators, Users, ALL APPLICATION PACKAGES
  $ti = '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
  $ro = @('*S-1-5-18:(RX)', '*S-1-5-32-544:(RX)', '*S-1-5-32-545:(RX)', '*S-1-15-2-1:(RX)')
  $eo = 'C:\Program Files\ExodusOS'
  # 1) Klasör: devralmayı kes, TrustedInstaller tam; diğerleri okuma+çalıştırma (alt öğelere de geçer)
  # (SYSTEM tam yetkili kalır: kurulum betiği alt öğeleri sıfırlayabilsin; System32'de de böyledir)
  & icacls.exe $eo /inheritance:r /grant:r "$($ti):(OI)(CI)F" '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)RX' '*S-1-5-32-545:(OI)(CI)RX' '*S-1-15-2-1:(OI)(CI)RX' /C /Q | Out-Null
  # 2) İçindeki her şey izinleri klasörden devralsın
  & icacls.exe "$eo\*" /reset /T /C /Q | Out-Null
  # 3) Sahiplik en son TrustedInstaller'a (sahibi olmayan izin değiştiremez, silemez)
  & icacls.exe $eo /setowner $ti /T /C /Q | Out-Null
  foreach ($lnk in 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\ExodusOS Toolbox.lnk',
                   'C:\Users\Public\Desktop\ExodusOS Toolbox.lnk',
                   'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\ExodusOS Memory.lnk',
                   'C:\Users\Public\Desktop\ExodusOS Memory.lnk') {
    & icacls.exe $lnk /inheritance:r /grant:r "$($ti):F" $ro /C /Q | Out-Null
    & icacls.exe $lnk /setowner $ti /C /Q | Out-Null
  }
  # Doğrulama: herkes okuyabilmeli
  if (-not (Get-Content "$eo\Toolbox\lib.ps1" -TotalCount 1 -ErrorAction SilentlyContinue)) { Write-Output 'UYARI: Toolbox dosyaları okunamıyor!' }
  Write-Output 'Toolbox kilitlendi (silinemez).'
}

# ---------------- ExodusOS tasarımı: Windhawk (görev çubuğu + Başlat menüsü + X logolu Başlat düğmesi) ----------------
$wh = 'C:\Windows\Setup\Scripts\windhawk'
if (Test-Path "$wh\windhawk_setup_offline.exe") {
  $p = Start-Process "$wh\windhawk_setup_offline.exe" -ArgumentList '/S /STANDARD' -Wait -PassThru
  Write-Output "Windhawk kurulumu: $($p.ExitCode)"
  Stop-Service Windhawk -Force -ErrorAction SilentlyContinue
  $pd = 'C:\ProgramData\Windhawk'
  foreach ($d in 'Engine\Mods\64', 'Engine\Mods\32', 'ModsSource') { New-Item -ItemType Directory "$pd\$d" -Force | Out-Null }
  Copy-Item "$wh\golden\Engine\Mods\64\*" "$pd\Engine\Mods\64\" -Force
  Copy-Item "$wh\golden\Engine\Mods\32\*" "$pd\Engine\Mods\32\" -Force
  Copy-Item "$wh\golden\ModsSource\*" "$pd\ModsSource\" -Force
  Invoke-Reg import "$wh\exodus-windhawk.reg"
  New-Item -ItemType Directory 'C:\Windows\Web\ExodusOS' -Force | Out-Null
  Copy-Item "$wh\start*.png" 'C:\Windows\Web\ExodusOS\' -Force
  # Kullanıcı Windhawk'ı değil ExodusOS'u görsün: masaüstü kısayolu yok
  Remove-Item 'C:\Users\Public\Desktop\Windhawk.lnk' -Force -ErrorAction SilentlyContinue
  Start-Service Windhawk -ErrorAction SilentlyContinue
  Remove-Item "$wh\windhawk_setup_offline.exe" -Force -ErrorAction SilentlyContinue
  Write-Output 'ExodusOS tasarımı (Windhawk) kuruldu.'
}

# ---------------- Varsayılan görünüm: tema, Spotlight, görev çubuğu, Başlat ----------------
# Yeni kullanıcılar ExodusOS temasıyla (koyu mod + ExodusOS duvar kağıdı) başlar. Desteklenen OEM yolu.
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes' 'InstallTheme' 'C:\Windows\Resources\Themes\exodus.theme' 'String'
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes' 'DefaultStartupTheme' 'C:\Windows\Resources\Themes\exodus.theme' 'String'
# Masaüstü Spotlight (günlük değişen Bing fotoğrafı) yerine ExodusOS duvar kağıdı
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSpotlightCollectionOnDesktop' 1
Invoke-Reg load 'HKU\DefaultUser' 'C:\Users\Default\NTUSER.DAT'
Set-Reg 'HKU\DefaultUser\Software\Policies\Microsoft\Windows\CloudContent' 'DisableSpotlightCollectionOnDesktop' 1
Set-Reg 'HKU\DefaultUser\Software\Microsoft\Windows\CurrentVersion\DesktopSpotlight\Settings' 'EnabledState' 0
[gc]::Collect()
Invoke-Reg unload 'HKU\DefaultUser'
# Arama: görev çubuğunda sadece simge (0 gizli, 1 simge, 2 simge+etiket, 3 kutu)
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'SearchOnTaskbarMode' 1

# Görev çubuğu sabitlemeleri: Dosya Gezgini, Store, Toolbox (Outlook/Copilot tanıtımları yok)
New-Item -ItemType Directory 'C:\Windows\OEM' -Force | Out-Null
@'
<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification"
    xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout"
    xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout"
    xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout" Version="1">
  <CustomTaskbarLayoutCollection PinListPlacement="Replace">
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
        <taskbar:DesktopApp DesktopApplicationID="Microsoft.Windows.Explorer" />
        <taskbar:UWA AppUserModelID="Microsoft.WindowsStore_8wekyb3d8bbwe!App" />
        <taskbar:DesktopApp DesktopApplicationLinkPath="%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\ExodusOS Toolbox.lnk" />
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
'@ | Set-Content 'C:\Windows\OEM\TaskbarLayoutModification.xml' -Encoding UTF8
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'LayoutXMLPath' 'C:\Windows\OEM\TaskbarLayoutModification.xml' 'String'

# Başlat sabitlemeleri: temiz liste. Politika sadece ilk oturum için; sonra kaldırılır ki kullanıcı değiştirebilsin.
$pins = @{ pinnedList = @(
    @{ desktopAppLink = '%APPDATA%\Microsoft\Windows\Start Menu\Programs\File Explorer.lnk' }
    @{ packagedAppId = 'windows.immersivecontrolpanel_cw5n1h2txyewy!microsoft.windows.immersivecontrolpanel' }
    @{ desktopAppLink = '%ALLUSERSPROFILE%\Microsoft\Windows\Start Menu\Programs\ExodusOS Toolbox.lnk' }
    @{ packagedAppId = 'Microsoft.WindowsStore_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.WindowsTerminal_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.WindowsNotepad_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.WindowsCalculator_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.Paint_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.Windows.Photos_8wekyb3d8bbwe!App' }
    @{ packagedAppId = 'Microsoft.ScreenSketch_8wekyb3d8bbwe!App' }
) } | ConvertTo-Json -Compress -Depth 4
$pm = 'HKLM\SOFTWARE\Microsoft\PolicyManager\current\device\Start'
Set-Reg $pm 'ConfigureStartPins' $pins 'String'
Set-Reg $pm 'ConfigureStartPins_ProviderSet' 1
Set-Reg $pm 'ConfigureStartPins_WinningProvider' 'B5292708-1619-419B-9923-E5D9F3925E71' 'String'
# İlk oturumdan 2 dk sonra politikayı kaldır (sabitlemeler kalır, kullanıcı serbestçe değiştirir)
@'
# Kurulumda seçilen görüntü dili imajda yoksa arka planda indirilip kurulur
if (Test-Path 'C:\Windows\Setup\Scripts\language.txt') {
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Windows\Setup\Scripts\exodus-language.ps1'
}
# Toolbox onay penceresi olmadan açılsın: bu kullanıcı için görev
try { . 'C:\Program Files\ExodusOS\Toolbox\lib.ps1'; Register-ToolboxTask } catch {}
# Otomatik bellek iyileştirme (3 dk, bildirimsiz, tüm kullanıcılar). HKLM RunOnce yönetici hesabında yetkili çalışır.
try { Set-MemoryOptimizer $true } catch {}
# Toolbox'tan kurulan uygulamalar otomatik güncellensin (tüm kullanıcılar)
try { Set-AppAutoUpdate $true } catch {}
# Güncellemeden sonra eski bileşen sürümleri boştayken silinsin (Windows ~30 gün bekliyor; VM'de 2,8 GB)
try { Set-ComponentCleanup $true } catch {}
# ExodusOS katman güncellemeleri: GitHub'dan imzalı paket, günlük denetim + bildirim, varsayılan otomatik kurulum
try { Set-UpdateChannel $true } catch {}
Start-Sleep -Seconds 120
# Gereksiz bileşen kaldırma + bileşen deposu küçültme: arka planda, düşük öncelikle, bir kez
if (-not (Test-Path 'C:\Windows\Setup\Scripts\slim.log')) {
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Windows\Setup\Scripts\exodus-slim.ps1'
}
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start' -Name ConfigureStartPins, ConfigureStartPins_ProviderSet, ConfigureStartPins_WinningProvider -ErrorAction SilentlyContinue
'@ | Set-Content 'C:\Windows\Setup\Scripts\exodus-firstlogon.ps1' -Encoding UTF8
# Görüntü dili indirme betiği (kurulum sihirbazı language.txt yazdıysa çalışır)
@'
$f = 'C:\Windows\Setup\Scripts\language.txt'
$l = (Get-Content $f -ErrorAction SilentlyContinue | Select-Object -First 1)
if (-not $l) { return }
$l = $l.Trim()
Start-Transcript 'C:\Windows\Setup\Scripts\language.log' -Append | Out-Null
Add-Type -AssemblyName PresentationFramework
# İnternet bağlantısını en çok 2 saat bekle
$deadline = (Get-Date).AddHours(2)
while ((Get-Date) -lt $deadline) {
  try { if ((Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 10).Content -match 'Microsoft') { break } } catch {}
  Start-Sleep -Seconds 30
}
try {
  "Dil paketi kuruluyor: $l"
  # Windows Update ilk açılışta büyük güncellemeleri indirirken dil paketi sırada bekleyip zaman aşımına düşebilir
  # (0x80070102, 0x8024001E): 6 kez, 5 dakika arayla dene (toplam ~30 dk)
  for ($try = 1; $try -le 6; $try++) {
    try { Install-Language -Language $l -CopyToSettings -ErrorAction Stop | Out-Null; break }
    catch { "Deneme $try başarısız: $($_.Exception.Message)"; if ($try -eq 6) { throw }; Start-Sleep -Seconds 300 }
  }
  # Kurulumda seçilen klavye düzeni korunur: yeni dilin başına taşınır
  $old = Get-WinUserLanguageList
  $tips = @($old[0].InputMethodTips)
  $new = New-WinUserLanguageList $l
  if ($tips) { $new[0].InputMethodTips.Clear(); foreach ($t in $tips) { $new[0].InputMethodTips.Add($t) } }
  foreach ($x in $old) { if ($x.LanguageTag -ne $l) { $new.Add($x) } }
  Set-WinUserLanguageList $new -Force
  Set-WinUILanguageOverride -Language $l
  Set-SystemPreferredUILanguage -Language $l -ErrorAction SilentlyContinue
  if ($tips) { Set-WinDefaultInputMethodOverride -InputTip $tips[0] }
  Remove-Item $f -Force
  # Mesaj seçilen dilde (Türkçe veya İngilizce); Evet derse oturum kapanır, açılınca yeni dil gelir
  $q = if ($l -like 'tr*') { "Türkçe görüntü dili kuruldu. Kullanmak için oturum kapatılıp açılmalı.`n`nŞimdi oturumu kapatalım mı? (Açık işlerinizi kaydedin.)" }
       else { "The display language ($l) is installed. You need to sign out and back in to use it.`n`nSign out now? (Save your open work first.)" }
  if ([Windows.MessageBox]::Show($q, 'ExodusOS', 'YesNo', 'Information') -eq 'Yes') { & shutdown.exe /l }
} catch {
  "HATA: $($_.Exception.Message)"
  $w = if ($l -like 'tr*') { "Türkçe dil paketi şu an indirilemedi. İnternet bağlantınızı kontrol edip Ayarlar > Saat ve dil > Dil ve bölge'den ekleyebilirsiniz." }
       else { "The language pack ($l) could not be downloaded. You can add it later in Settings > Time & language > Language & region." }
  [void][Windows.MessageBox]::Show($w, 'ExodusOS', 'OK', 'Warning')
}
Stop-Transcript | Out-Null
'@ | Set-Content 'C:\Windows\Setup\Scripts\exodus-language.ps1' -Encoding UTF8
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce' 'ExodusStartPins' 'conhost.exe --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File C:\Windows\Setup\Scripts\exodus-firstlogon.ps1' 'String'

# Reklam/tanıtım sabitlemeleri (yeni Outlook, WhatsApp, LinkedIn, Adobe vb.) gelmesin
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 1
# Yeni Outlook kurulumda yeniden yüklenmesin (Microsoft Learn: control-install)
Set-Reg 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe' 'BlockedOobeUpdaters' '["MS_Outlook"]' 'String'
Set-Reg 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe' 'OutlookUpdate' 0
Write-Output 'Varsayılan görünüm ayarlandı.'

# ---------------- Akıcılık ve oyun varsayılanları (her iki sürüm) ----------------
# İlk oturumdaki "Merhaba / Her şeyi hazırlıyoruz" animasyonu yok: doğrudan masaüstü
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableFirstLogonAnimation' 0
# Ekran kartı zamanlaması (destekleyen kartlarda daha düşük gecikme)
Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
# Oyunlar ve çoklu ortam için CPU önceliği (varsayılan 20)
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 6
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category' 'High' 'String'
# Ses/görüntü oynatılırken ağ trafiği kısılmasın (online oyunda gecikme). -1 = 0xFFFFFFFF = kısıtlama yok
Set-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1
# Güncellemeler oyunu bölmesin: etkin saatler 08:00-02:00, oturum açıkken zorla yeniden başlatma yok,
# arka plan indirmesi bağlantının en fazla yarısını kullanır. Güncellemeler yine iner ve kurulur.
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'SetActiveHours' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ActiveHoursStart' 8
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ActiveHoursEnd' 2
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1
Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DOPercentageMaxBackgroundBandwidth' 50

Invoke-Reg load 'HKU\DefaultUser' 'C:\Users\Default\NTUSER.DAT'
$du = 'HKU\DefaultUser'
Set-Reg "$du\Software\Microsoft\GameBar" 'AutoGameModeEnabled' 1                       # Oyun Modu açık
Set-Reg "$du\System\GameConfigStore" 'GameDVR_Enabled' 0                                # Arka plan oyun kaydı kapalı
Set-Reg "$du\Software\Microsoft\Windows\CurrentVersion\GameDVR" 'AppCaptureEnabled' 0
Set-Reg "$du\Software\Microsoft\DirectX\UserGpuPreferences" 'DirectXUserGlobalSettings' 'SwapEffectUpgradeEnable=1;' 'String'
Set-Reg "$du\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" 'GlobalUserDisabled' 1   # Arka plan uygulamaları kapalı
Set-Reg "$du\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize" 'StartupDelayInMSec' 0             # Başlangıç programları beklemeden
Set-Reg "$du\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" 'StartShownOnUpgrade' 1          # ilk girişte Başlat kendiliğinden açılmasın
Set-Reg "$du\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" 'LaunchTo' 1                        # Gezgin "Bu Bilgisayar"
# Fare hızlandırma kapalı ("İşaretçi hassasiyetini artır"): oyunlarda tutarlı nişan. Toolbox'tan açılabilir.
Set-Reg "$du\Control Panel\Mouse" 'MouseSpeed' '0' 'String'
Set-Reg "$du\Control Panel\Mouse" 'MouseThreshold1' '0' 'String'
Set-Reg "$du\Control Panel\Mouse" 'MouseThreshold2' '0' 'String'
[gc]::Collect()
Invoke-Reg unload 'HKU\DefaultUser'

# Güç planı: pilsiz (masaüstü) bilgisayarda Nihai Performans, dizüstünde Dengeli
if (-not (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)) {
  $out = & powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null
  $guid = [regex]::Match("$out", '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
  if ($guid) { & powercfg.exe -changename $guid 'ExodusOS Nihai Performans' | Out-Null; & powercfg.exe -setactive $guid; Write-Output 'Güç planı: Nihai Performans' }
  # Masaüstünde arka plandaki uygulamaların işlemcisi kısılmasın (Discord/OBS/tarayıcı açıkken takılma olmasın)
  Set-Reg 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1
} else { Write-Output 'Güç planı: Dengeli (dizüstü)' }


# ---------------- Superlite ekstraları ----------------
if ($mode -eq 'superlite') {
  # Defender (servisler çevrimdışı kapatıldı; burada politika + tepsi ikonu)
  $wd = 'HKLM\SOFTWARE\Policies\Microsoft\Windows Defender'
  Set-Reg $wd 'DisableAntiSpyware' 1
  Set-Reg "$wd\Spynet" 'SpynetReporting' 0
  Set-Reg "$wd\Spynet" 'SubmitSamplesConsent' 2
  Set-Reg "$wd\Real-Time Protection" 'DisableRealtimeMonitoring' 1
  Invoke-Reg delete 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' /v SecurityHealth /f
  foreach ($t in 'Windows Defender Cache Maintenance','Windows Defender Cleanup',
                 'Windows Defender Scheduled Scan','Windows Defender Verification') {
    & schtasks.exe /Change /TN "\Microsoft\Windows\Windows Defender\$t" /Disable 2>$null | Out-Null
  }
  # SmartScreen
  Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' 0

  # Otomatik güncelleme kapalı (Ayarlar'dan elle güncelleme ve Store çalışır)
  $wu = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
  Set-Reg "$wu\AU" 'NoAutoUpdate' 1
  Set-Reg $wu 'ExcludeWUDriversInQualityUpdate' 1
  Set-Reg 'HKLM\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings' 'FlightSettingsMaxPauseDays' 3650

  # Hazırda bekletme kapalı (RAM boyutu kadar disk kazancı)
  & powercfg.exe /hibernate off | Out-Null
  # Delivery Optimization (P2P güncelleme paylaşımı) kapalı
  Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 0
  # Uyumluluk telemetrisi, hata raporlama
  Set-Reg 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1
  & sc.exe config WerSvc start= disabled | Out-Null
}

# ---------------- 4. Kalan Edge / OneDrive izleri ----------------
Remove-Item 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk' -Force -ErrorAction SilentlyContinue
Remove-Item 'C:\Users\Default\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk' -Force -ErrorAction SilentlyContinue

Write-Output "ExodusOS $modeName temizliği tamamlandı."
Stop-Transcript | Out-Null
