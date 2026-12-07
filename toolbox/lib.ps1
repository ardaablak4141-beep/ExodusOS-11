# ExodusOS Toolbox - yardımcı fonksiyonlar
# Hem arayüz hem de arka plan iş parçacığı bu dosyayı yükler.

$Global:Adv  = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$Global:Pers = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$Global:ExodusDataDir = Join-Path $env:ProgramData 'ExodusOS'
$Global:ExodusLogFile = Join-Path $ExodusDataDir 'toolbox.log'
if (-not (Test-Path $ExodusDataDir)) { New-Item -ItemType Directory -Path $ExodusDataDir -Force | Out-Null }

# ---------------------------------------------------------------- Dil
# Kaynak metinler Türkçe; kullanıcı arayüzü Türkçe değilse strings-en.ps1'den İngilizcesi gösterilir.
$Global:ExodusLibPath = $MyInvocation.MyCommand.Path
$Global:ExodusEN = -not ((Get-UICulture).Name -like 'tr*')
if ($Global:ExodusEN -and -not $Global:ExodusDict) {
    $sf = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'strings-en.ps1'
    if (Test-Path $sf) { . $sf } else { $Global:ExodusEN = $false }
}
function L([string]$s) {
    if (-not $Global:ExodusEN -or -not $s) { return $s }
    $v = $null
    if ($Global:ExodusDict.TryGetValue($s, [ref]$v)) { return $v }
    foreach ($p in $Global:ExodusPatterns) { if ($s -cmatch $p[0]) { return ($s -creplace $p[0], $p[1]) } }
    return $s
}

# ---------------------------------------------------------------- Log
function Write-Log {
    param([string]$Message, [switch]$StatusOnly)
    $Message = L $Message
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    if (-not $StatusOnly) { try { Add-Content -Path $ExodusLogFile -Value $line -Encoding UTF8 } catch {} }
    if ($Global:Sync -and $Global:Sync.Window) {
        $Global:Sync.Window.Dispatcher.Invoke([action[string, string, bool]]{
            param($l, $m, $so)
            if (-not $so) { $Global:Sync.Log.AppendText($l + "`r`n"); $Global:Sync.Log.ScrollToEnd() }
            $Global:Sync.Status.Text = $m
        }, $line, $Message, [bool]$StatusOnly)
    } else {
        Write-Host $line
    }
}

# ---------------------------------------------------------------- Kayıt defteri
function Set-Reg {
    param([string]$Path, [string]$Name, $Value, [ValidateSet('DWord','String','ExpandString','QWord')][string]$Type = 'DWord')
    $p = $Path -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
    if (-not (Test-Path $p)) { New-Item -Path $p -Force | Out-Null }
    New-ItemProperty -Path $p -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

function Remove-Reg {
    param([string]$Path, [string]$Name)
    $p = $Path -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
    if ($Name) { Remove-ItemProperty -Path $p -Name $Name -ErrorAction SilentlyContinue }
    else { Remove-Item -Path $p -Recurse -Force -ErrorAction SilentlyContinue }
}

function Get-Reg {
    param([string]$Path, [string]$Name, $Default = $null)
    $p = $Path -replace '^HKLM\\', 'HKLM:\' -replace '^HKCU\\', 'HKCU:\'
    try {
        $v = Get-ItemPropertyValue -Path $p -Name $Name -ErrorAction Stop
        if ($null -eq $v) { return $Default } else { return $v }
    } catch { return $Default }
}

# ---------------------------------------------------------------- Yerel çağrılar (Win32)
# Kurulumda derlenmiş Exodus.Native.dll yüklenir (derleme yok, hızlı açılış). Yoksa native.cs tek seferde derlenir.
if (-not ('Exodus.TI' -as [type])) {
    $nd = Split-Path -Parent $Global:ExodusLibPath
    if (Test-Path "$nd\Exodus.Native.dll") { Add-Type -Path "$nd\Exodus.Native.dll" }
    else { Add-Type -TypeDefinition (Get-Content "$nd\native.cs" -Raw -Encoding UTF8) }
}

# ---------------------------------------------------------------- TrustedInstaller
# Defender ve Update onarım servisi gibi korumalı kayıtlar Yönetici'ye bile kapalıdır.
# Komutu TrustedInstaller servisini ebeveyn yaparak çalıştırırız (NSudo yöntemi).

function Invoke-TI {
    <# Bir komutu TrustedInstaller yetkisiyle çalıştırır. Örn: Invoke-TI 'reg add ...' #>
    param([string]$Command, [int]$TimeoutSec = 120)
    [System.Diagnostics.Process]::EnterDebugMode()
    $svc = Get-Service TrustedInstaller
    if ($svc.Status -ne 'Running') { Start-Service TrustedInstaller; Start-Sleep -Milliseconds 800 }
    $ti = Get-Process -Name TrustedInstaller -ErrorAction Stop | Select-Object -First 1
    $code = [Exodus.TI]::Run($ti.Id, "cmd.exe /c $Command", [uint32]($TimeoutSec * 1000))
    if ($code -ne 0) { Write-Log "  (TI komutu $code koduyla bitti: $Command)" }
    return $code
}

# ---------------------------------------------------------------- Servisler
$Global:StartNames = @{ 0 = 'Boot'; 1 = 'System'; 2 = 'Otomatik'; 3 = 'Elle'; 4 = 'Devre dışı' }

function Set-ServiceStart {
    <# Servis başlangıç türünü kayıttan ayarlar; korumalıysa TrustedInstaller ile. #>
    param([string]$Name, [ValidateRange(0,4)][int]$Start)
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (-not (Test-Path $key)) { Write-Log "  $Name servisi bu sistemde yok, atlandı."; return }
    try {
        Set-ItemProperty -Path $key -Name Start -Value $Start -Type DWord -ErrorAction Stop
    } catch {
        Invoke-TI "reg add `"HKLM\SYSTEM\CurrentControlSet\Services\$Name`" /v Start /t REG_DWORD /d $Start /f" | Out-Null
    }
    $now = Get-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$Name" 'Start'
    Write-Log ("  {0}: {1}" -f $Name, (L $StartNames[[int]$now]))
}

function Register-ToolboxTask {
    <# Bu kullanıcı için "\ExodusOS\Toolbox_<kullanıcı>" görevi: Toolbox'ı onay penceresi olmadan yönetici açar.
       Yalnızca Toolbox'ı başlatır; Toolbox dosyaları TrustedInstaller kilitli olduğu için değiştirilemez. #>
    $name = "Toolbox_$env:USERNAME"
    $tbx = Split-Path -Parent $Global:ExodusLibPath
    # Görev, başlatıcıyı yönetici modunda (/elevated) çalıştırır: onaylı açılışla aynı, kanıtlanmış yol
    $act = New-ScheduledTaskAction -Execute (Join-Path $tbx 'ExodusToolbox.exe') -Argument '/elevated' -WorkingDirectory $tbx
    $pr  = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Highest
    $st  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances Parallel
    Register-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -Action $act -Principal $pr -Settings $st -Force | Out-Null
}

function Get-ExodusServices {
    <# Toolbox\services.json: ad, Windows varsayılanı, Lite ve Superlite hedefleri #>
    $f = Join-Path (Split-Path -Parent $Global:ExodusLibPath) 'services.json'
    if (Test-Path $f) { return (Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json) } else { return @() }
}

function Get-ServiceStart {
    param([string]$Name)
    return Get-Reg "HKLM\SYSTEM\CurrentControlSet\Services\$Name" 'Start' -1
}

# ---------------------------------------------------------------- Uygulamalar
function Test-Winget { return [bool](Get-Command winget.exe -ErrorAction SilentlyContinue) }

function Invoke-Winget {
    <# winget'i çalıştırır; çıktıyı UTF-8 okur, ilerleme çubuğunu günlüğe değil durum satırına yazar. #>
    param([string]$Name, [string[]]$WingetArgs)
    $wargs = $WingetArgs
    $prev = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    $last = ''
    try {
        & winget.exe @wargs 2>&1 | ForEach-Object {
            $l = ("$_" -replace '[\u2580-\u259F\u2500-\u257F]', ' ').Trim()
            if (-not $l) { return }
            if ($l -match '(\d{1,3})\s*%$' -or $l -match '\d+(\.\d+)?\s*(KB|MB|GB)\s*/') {
                $pct = if ($l -match '(\d{1,3})\s*%$') { " %$($Matches[1])" } else { '' }
                Write-Log "$Name$pct" -StatusOnly; return
            }
            if ($l -match '^[\s\-\\|/]+$') { return }                      # dönen çark
            if (([regex]::Matches($l, '[\p{L}\p{N}]')).Count -lt $l.Length * 0.5) { return }
            # winget'in İngilizce/Türkçe kalıp mesajlarını kısa Türkçe satırlara çevir
            $t = switch -Regex ($l) {
                '^(Found|Bulundu)\s.*\[(.+?)\]\s+(Version|Sürüm)\s+(\S+)' { "Bulundu: sürüm $($Matches[4])"; break }
                'licensed to you|lisans(lan|ı)|not responsible|sorumlu değil|third-party|üçüncü taraf' { $null; break }
                '^(Downloading|İndiriliyor)\s' { 'İndiriliyor...'; break }
                'verified installer hash|karması başarıyla doğrulandı' { $null; break }
                'Starting package install|paket yüklemesi başlatılıyor' { 'Kuruluyor...'; break }
                '^(Successfully installed|Başarıyla yüklendi)' { $null; break }
                'No available upgrade|yükseltme bulunamadı' { 'Güncel, yükseltme yok.'; break }
                'No installed package found|yüklü paket bulunamadı' { 'Yüklü değil.'; break }
                default { $l }
            }
            if ($t -and $t -ne $last) { Write-Log "  $t"; $last = $t }
        }
    } finally { try { [Console]::OutputEncoding = $prev } catch {} }
}

function Invoke-WingetAsUser {
    <# Bazı kurulum programları (ör. Spotify) yönetici olarak kurulmayı reddeder. winget'i aynı kullanıcı adına,
       yönetici olmadan (zamanlanmış görevle) çalıştırır ve çıkış kodunu döndürür. #>
    param([string[]]$WingetArgs, [int]$TimeoutMin = 20)
    $id = [guid]::NewGuid().ToString('N').Substring(0, 8)
    $res = Join-Path $env:TEMP "exodus-winget-$id.txt"
    $q = ($WingetArgs | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ','
    $cmd = "`$a = @($q); & winget.exe @a *> `$null; Set-Content -LiteralPath '$res' -Value `$LASTEXITCODE"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    $name = "ExodusWinget_$id"
    try {
        $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand $enc"
        $pr = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
        $st = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::FromMinutes($TimeoutMin))
        Register-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -Action $act -Principal $pr -Settings $st -Force | Out-Null
        Start-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\'
        $until = (Get-Date).AddMinutes($TimeoutMin); $n = 0
        while (-not (Test-Path -LiteralPath $res) -and (Get-Date) -lt $until) {
            Start-Sleep -Seconds 1; $n++
            if ($n % 2 -eq 0) { Write-Log ((L 'Kuruluyor (yönetici olmadan)') + ' ' + ('.' * (($n / 2) % 4 + 1))) -StatusOnly }
        }
        if (Test-Path -LiteralPath $res) { return [int]((Get-Content -LiteralPath $res -Raw).Trim()) }
        return -1
    } catch { Write-Log "  $_"; return -1 }
    finally {
        Unregister-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $res -Force -ErrorAction SilentlyContinue
    }
}

function Get-StartMenuDir { Join-Path ([Environment]::GetFolderPath('Programs')) '' }

function Add-PortableShortcut {
    <# winget taşınabilir (kurulumsuz) programları gizli bir klasöre koyar, Başlat menüsüne eklemez.
       Paket klasöründe programı bulup Başlat menüsüne kısayol ekler. #>
    param([string]$Id, [string]$Name)
    $roots = @("$env:LOCALAPPDATA\Microsoft\WinGet\Packages", "$env:ProgramFiles\WinGet\Packages", "${env:ProgramFiles(x86)}\WinGet\Packages")
    $dir = $roots | Where-Object { Test-Path $_ } | ForEach-Object { Get-ChildItem $_ -Directory -Filter "$($Id)_*" -ErrorAction SilentlyContinue } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $dir) { return }                                     # taşınabilir değil: kurulum programı kısayolu kendisi ekler
    $key = ($Name -replace '[^\p{L}\p{N}]', '').ToLower()
    $exes = Get-ChildItem $dir.FullName -Recurse -Filter *.exe -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notmatch '(?i)unins|setup|update|crash|helper|vcredist' }
    $exe = $exes | Where-Object { ($_.BaseName -replace '[^\p{L}\p{N}]', '').ToLower() -like "*$key*" -or
                                  $key -like "*$(($_.BaseName -replace '[^\p{L}\p{N}]', '').ToLower())*" } |
        Sort-Object Length -Descending | Select-Object -First 1
    $pref = @{ 'Ventoy.Ventoy' = 'Ventoy2Disk.exe' }           # birden çok programı olan paketlerde ana program
    if ($pref[$Id]) { $exe = $exes | Where-Object Name -eq $pref[$Id] | Sort-Object { $_.FullName.Length } | Select-Object -First 1 }
    if (-not $exe) { $exe = $exes | Sort-Object Length -Descending | Select-Object -First 1 }
    if (-not $exe) { return }
    $lnk = Join-Path (Get-StartMenuDir) "$Name.lnk"
    $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    $sc.TargetPath = $exe.FullName; $sc.WorkingDirectory = $exe.DirectoryName; $sc.IconLocation = "$($exe.FullName),0"; $sc.Save()
    Write-Log "  Başlat menüsüne eklendi: $Name"
}

function Install-App {
    <# winget ile kurar. Id: winget kimliği veya Microsoft Store kimliği (9XXXXXXXXXXX). #>
    param([string]$Id, [string]$Name = $Id)
    if (-not (Test-Winget)) { Write-Log "winget bulunamadı. Microsoft Store'dan 'Uygulama Yükleyicisi'ni güncelleyin."; return }
    $source = if ($Id -match '^[0-9A-Z]{12}$') { 'msstore' } else { 'winget' }
    Write-Log "Yükleniyor: $Name"
    $wargs = @('install', '--id', $Id, '-e', '--source', $source, '--silent',
               '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
    Invoke-Winget -Name $Name -WingetArgs $wargs
    $code = $LASTEXITCODE
    if ($code -eq -1978335146) {                                  # kurulum programı yönetici olarak kurulmayı reddediyor
        Write-Log '  Bu uygulama yönetici olmadan kurulmalı; kullanıcı adına kuruluyor...'
        $code = Invoke-WingetAsUser -WingetArgs $wargs
    }
    switch ($code) {
        0           { Add-PortableShortcut -Id $Id -Name $Name; Write-Log "✓ $Name yüklendi." }
        -1978335189 { Add-PortableShortcut -Id $Id -Name $Name; Write-Log "✓ $Name zaten yüklü." }
        -1978335135 { Add-PortableShortcut -Id $Id -Name $Name; Write-Log "✓ $Name zaten yüklü." }
        -1978334967 { $Global:Sync.NeedReboot = $true; Write-Log "✓ $Name yüklendi (yeniden başlatınca tamamlanır)." }
        3010        { $Global:Sync.NeedReboot = $true; Write-Log "✓ $Name yüklendi (yeniden başlatınca tamamlanır)." }
        default     { Write-Log ("✗ $Name yüklenemedi: " + (Get-WingetError $code)) }
    }
}

function Get-WingetError([int]$Code) {
    switch ($Code) {
        -1978335212 { L 'paket bulunamadı (kimlik değişmiş olabilir)' }
        -1978335215 { L 'indirilen dosya doğrulanamadı (yayıncı dosyayı değiştirmiş); daha sonra tekrar deneyin' }
        -1978334975 { L 'uygulama şu an açık; kapatıp tekrar deneyin' }
        -1978334974 { L 'başka bir kurulum sürüyor; bitince tekrar deneyin' }
        -1978334973 { L 'gerekli bir dosya kullanımda; kapatıp tekrar deneyin' }
        -1978334971 { L 'yeterli disk alanı yok' }
        -1978334969 { L 'internet bağlantısı yok' }
        -1978335224 { L 'indirme başarısız (internet bağlantısını kontrol edin)' }
        -1978335146 { L 'kurulum programı yönetici olarak çalışmayı reddetti' }
        -1          { L 'zaman aşımı' }
        default     { L ('kod {0} (0x{1:X8})' -f $Code, $Code) }
    }
}

function Invoke-WingetText([string[]]$WingetArgs) {
    <# winget çıktısını UTF-8 satırlar olarak döndürür (ilerleme çarkı \r ile yazılır: satırın son parçası alınır) #>
    $prev = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    try { @(& winget.exe @WingetArgs 2>&1 | ForEach-Object { ("$_" -split "`r")[-1] }) }
    finally { try { [Console]::OutputEncoding = $prev } catch {} }
}

function Get-AppVersions {
    <# Kurulu uygulamaların sürümleri ve varsa yeni sürüm: @{ <winget kimliği> = @{ Version; Available } } #>
    $r = @{}
    if (-not (Test-Winget)) { return $r }
    $tmp = Join-Path $env:TEMP "exodus-export-$PID-$(Get-Random).json"
    Invoke-WingetText @('export', '-o', $tmp, '--include-versions', '--accept-source-agreements', '--disable-interactivity') | Out-Null
    if (Test-Path $tmp) {
        try {
            $j = Get-Content $tmp -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($src in $j.Sources) { foreach ($p in $src.Packages) { $r[$p.PackageIdentifier] = @{ Version = "$($p.Version)"; Available = $null } } }
        } catch {}
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    }
    # Yeni sürümler: "winget upgrade" tablosu. Sütunlar başlık sözcüklerinin konumlarından okunur (dil bağımsız);
    # uzun kimlikler '…' ile kısalabilir, bu yüzden kurulu kimliklerle önekten eşleştirilir.
    $lines = Invoke-WingetText @('upgrade', '--accept-source-agreements', '--disable-interactivity')
    $i = -1; for ($k = 0; $k -lt $lines.Count; $k++) { if ($lines[$k] -match '^-{10,}') { $i = $k; break } }
    if ($i -ge 1) {
        $starts = @([regex]::Matches($lines[$i - 1], '\S+') | ForEach-Object Index)
        if ($starts.Count -ge 5) {
            for ($k = $i + 1; $k -lt $lines.Count; $k++) {
                $l = $lines[$k]
                if ($l.Length -le $starts[4] -or $l -match '^\d+ ') { continue }
                $id = $l.Substring($starts[1], $starts[2] - $starts[1]).Trim()
                $ver = $l.Substring($starts[2], $starts[3] - $starts[2]).Trim()
                $av = $l.Substring($starts[3], $starts[4] - $starts[3]).Trim()
                if (-not $id -or -not $av) { continue }
                $key = if ($id.EndsWith('…')) { $r.Keys | Where-Object { $_.StartsWith($id.TrimEnd('…')) } | Select-Object -First 1 } else { $id }
                if (-not $key) { continue }
                if (-not $r[$key]) { $r[$key] = @{ Version = $ver; Available = $null } }
                $r[$key].Available = $av
            }
        }
    }
    return $r
}

function Update-CatalogApps {
    <# Toolbox kataloğundaki, kurulu ve yeni sürümü olan uygulamaları günceller. -Apps: @{Id; Name} listesi.
       -Auto: otomatik görevden (tam ekran oyun/sunum varsa ertelenir, güncel ise sessiz). #>
    param([object[]]$Apps, [switch]$Auto)
    if (-not (Test-Winget)) { if (-not $Auto) { Write-Log 'winget bulunamadı.' }; return }
    if ($Auto -and ('Exodus.Sys' -as [type]) -and [Exodus.Sys]::IsBusy()) { Write-Log 'Otomatik güncelleme ertelendi (tam ekran uygulama açık).'; return }
    $v = Get-AppVersions
    $todo = @($Apps | Where-Object { $v[$_.Id] -and $v[$_.Id].Available })
    if (-not $todo.Count) { if (-not $Auto) { Write-Log '✓ Tüm uygulamalar güncel.' }; return }
    if ($Auto) { Write-Log "Otomatik güncelleme: $($todo.Count) uygulama" }
    foreach ($a in $todo) {
        $from = $v[$a.Id].Version; $to = $v[$a.Id].Available
        Write-Log "Güncelleniyor: $($a.Name) $from → $to"
        $source = if ($a.Id -match '^[0-9A-Z]{12}$') { 'msstore' } else { 'winget' }
        $wargs = @('upgrade', '--id', $a.Id, '-e', '--source', $source, '--silent',
                   '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
        Invoke-Winget -Name $a.Name -WingetArgs $wargs
        $code = $LASTEXITCODE
        if ($code -eq -1978335146) { $code = Invoke-WingetAsUser -WingetArgs $wargs }
        switch ($code) {
            0           { Write-Log "✓ $($a.Name) güncellendi ($to)." }
            -1978335189 { Write-Log "✓ $($a.Name) güncel." }
            -1978334967 { $Global:Sync.NeedReboot = $true; Write-Log "✓ $($a.Name) güncellendi (yeniden başlatınca tamamlanır)." }
            3010        { $Global:Sync.NeedReboot = $true; Write-Log "✓ $($a.Name) güncellendi (yeniden başlatınca tamamlanır)." }
            default     { Write-Log ("✗ $($a.Name) güncellenemedi: " + (Get-WingetError $code)) }
        }
    }
}

function Test-AppAutoUpdate {
    Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\ExodusOS\AppUpdate'
}

function Set-AppAutoUpdate([bool]$On) {
    <# Toolbox'tan kurulan uygulamaları otomatik güncelleyen görev: her kullanıcı için oturum açıldıktan 15 dk sonra ve
       her gün 13:00'te (kaçırılırsa ilk fırsatta). Yönetici yetkisi gerekir. #>
    if (-not $On) { Unregister-ScheduledTask -TaskName 'AppUpdate' -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue; return }
    $tbx = Split-Path -Parent $Global:ExodusLibPath
    $day = (Get-Date).Date.AddHours(13).ToString('yyyy-MM-ddTHH:mm:ss')
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>ExodusOS: Toolbox uygulamalarını otomatik güncelle</Description></RegistrationInfo>
  <Triggers>
    <LogonTrigger><Enabled>true</Enabled><Delay>PT15M</Delay></LogonTrigger>
    <CalendarTrigger><StartBoundary>$day</StartBoundary><Enabled>true</Enabled><ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay></CalendarTrigger>
  </Triggers>
  <Principals><Principal id="Author"><GroupId>S-1-5-32-545</GroupId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>true</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>true</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable>
    <IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>
    <ExecutionTimeLimit>PT2H</ExecutionTimeLimit><Priority>7</Priority><Enabled>true</Enabled><Hidden>true</Hidden>
  </Settings>
  <Actions Context="Author"><Exec><Command>conhost.exe</Command>
    <Arguments>--headless powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "$tbx\update-apps.ps1"</Arguments></Exec></Actions>
</Task>
"@
    Register-ScheduledTask -TaskName 'AppUpdate' -TaskPath '\ExodusOS\' -Xml $xml -Force -ErrorAction Stop | Out-Null
}

function Set-ComponentCleanup([bool]$On) {
    <# Güncellemeden sonra bileşen deposu temizliği (sxs-cleanup.ps1, SYSTEM): açılıştan 20 dk sonra ve her gün 12:30'da;
       yalnızca bilgisayar boştayken ve prizdeyken başlar. Yeni güncelleme yoksa betik hemen çıkar. Yönetici yetkisi gerekir. #>
    if (-not $On) { Unregister-ScheduledTask -TaskName 'ComponentCleanup' -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue; return }
    $tbx = Split-Path -Parent $Global:ExodusLibPath
    $day = (Get-Date).Date.AddHours(12.5).ToString('yyyy-MM-ddTHH:mm:ss')
    $xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>ExodusOS: güncellemeden sonra eski bileşen sürümlerini temizle (disk alanı)</Description></RegistrationInfo>
  <Triggers>
    <BootTrigger><Enabled>true</Enabled><Delay>PT20M</Delay></BootTrigger>
    <CalendarTrigger><StartBoundary>$day</StartBoundary><Enabled>true</Enabled><ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay></CalendarTrigger>
  </Triggers>
  <Principals><Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>true</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>true</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfIdle>true</RunOnlyIfIdle>
    <IdleSettings><Duration>PT5M</Duration><WaitTimeout>PT6H</WaitTimeout><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>
    <ExecutionTimeLimit>PT2H</ExecutionTimeLimit><Priority>7</Priority><Enabled>true</Enabled><Hidden>true</Hidden>
  </Settings>
  <Actions Context="Author"><Exec><Command>powershell.exe</Command>
    <Arguments>-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "$tbx\sxs-cleanup.ps1"</Arguments></Exec></Actions>
</Task>
"@
    Register-ScheduledTask -TaskName 'ComponentCleanup' -TaskPath '\ExodusOS\' -Xml $xml -Force -ErrorAction Stop | Out-Null
}

# ---------------------------------------------------------------- ExodusOS güncellemeleri (GitHub, imzalı)
# \ExodusOS\UpdateCheck (SYSTEM): açılıştan 10 dk sonra ve her gün denetler; \ExodusOS\UpdateApply (SYSTEM): isteğe bağlı kurar;
# \ExodusOS\UpdateNotify (Users): bildirimi gösterir. exodusos:update adresi Toolbox'ı Güncelleme sayfasında açar.
function Get-UpdateTaskXml([string]$Desc, [string]$Triggers, [string]$Principal, [string]$Command, [string]$Arguments, [string]$Extra = '') {
    @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>$Desc</Description></RegistrationInfo>
  <Triggers>$Triggers</Triggers>
  <Principals>$Principal</Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable>$Extra
    <IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>
    <ExecutionTimeLimit>PT1H</ExecutionTimeLimit><Priority>7</Priority><Enabled>true</Enabled><Hidden>true</Hidden>
  </Settings>
  <Actions Context="Author"><Exec><Command>$Command</Command><Arguments>$Arguments</Arguments></Exec></Actions>
</Task>
"@
}

function Test-UpdateChannel {
    Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\ExodusOS\UpdateCheck'
}

function Set-UpdateChannel([bool]$On) {
    <# Yönetici yetkisi gerekir. Kapatınca görevler ve exodusos: adresi kaldırılır (kurulu sürüm kalır). #>
    $names = 'UpdateCheck', 'UpdateApply', 'UpdateNotify'
    if (-not $On) {
        foreach ($n in $names) { Unregister-ScheduledTask -TaskName $n -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue }
        Remove-Item 'HKLM:\SOFTWARE\Classes\exodusos' -Recurse -Force -ErrorAction SilentlyContinue
        return
    }
    $tbx = Split-Path -Parent $Global:ExodusLibPath
    $sys = '<Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal>'
    $ps  = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File'
    $day = (Get-Date).Date.AddHours(11).ToString('yyyy-MM-ddTHH:mm:ss')
    $chk = "<BootTrigger><Enabled>true</Enabled><Delay>PT10M</Delay></BootTrigger>" +
           "<CalendarTrigger><StartBoundary>$day</StartBoundary><Enabled>true</Enabled><RandomDelay>PT2H</RandomDelay><ScheduleByDay><DaysInterval>1</DaysInterval></ScheduleByDay></CalendarTrigger>"
    Register-ScheduledTask -TaskName 'UpdateCheck' -TaskPath '\ExodusOS\' -Force -ErrorAction Stop -Xml (Get-UpdateTaskXml 'ExodusOS: güncelleme denetimi (GitHub, imzalı)' $chk $sys 'powershell.exe' "$ps `"$tbx\updater.ps1`" -Check" '<RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable>') | Out-Null
    Register-ScheduledTask -TaskName 'UpdateApply' -TaskPath '\ExodusOS\' -Force -ErrorAction Stop -Xml (Get-UpdateTaskXml 'ExodusOS: hazır güncellemeyi kur' '' $sys 'powershell.exe' "$ps `"$tbx\updater.ps1`" -Apply") | Out-Null
    $usr = '<Principal id="Author"><GroupId>S-1-5-32-545</GroupId><RunLevel>LeastPrivilege</RunLevel></Principal>'
    Register-ScheduledTask -TaskName 'UpdateNotify' -TaskPath '\ExodusOS\' -Force -ErrorAction Stop -Xml (Get-UpdateTaskXml 'ExodusOS: güncelleme bildirimi' '<LogonTrigger><Enabled>true</Enabled><Delay>PT2M</Delay></LogonTrigger>' $usr 'conhost.exe' "--headless powershell.exe $ps `"$tbx\update-notify.ps1`"") | Out-Null
    # exodusos:update -> Toolbox'ı Güncelleme sayfasında aç (bildirime tıklayınca)
    $k = 'HKLM:\SOFTWARE\Classes\exodusos'
    New-Item "$k\shell\open\command" -Force | Out-Null
    Set-ItemProperty $k -Name '(default)' -Value 'URL:ExodusOS'; Set-ItemProperty $k -Name 'URL Protocol' -Value ''
    Set-ItemProperty "$k\shell\open\command" -Name '(default)' -Value "`"$tbx\ExodusToolbox.exe`" /page:update"
}

function Get-UpdateInfo {
    $s = Get-ItemProperty 'HKLM:\SOFTWARE\ExodusOS\Update' -ErrorAction SilentlyContinue
    $vf = Join-Path (Split-Path -Parent $Global:ExodusLibPath) 'version.txt'
    [pscustomobject]@{
        Installed = if (Test-Path $vf) { (Get-Content $vf -First 1).Trim() } else { '1.0' }
        Available = [string]$s.Available; Notes = [string]$s.Notes; LastCheck = [string]$s.LastCheck
        LastError = [string]$s.LastError; Applying = [string]$s.Applying; LastInstall = [string]$s.LastInstall
        Auto = if ($null -eq $s.AutoInstall) { $true } else { [bool]$s.AutoInstall }
    }
}

function Set-UpdateAuto([bool]$On) {
    $k = 'HKLM:\SOFTWARE\ExodusOS\Update'; if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
    Set-ItemProperty $k -Name AutoInstall -Value ([int]$On) -Type DWord
}

function Uninstall-App {
    param([string]$Id, [string]$Name = $Id)
    if (-not (Test-Winget)) { Write-Log 'winget bulunamadı.'; return }
    Write-Log "Kaldırılıyor: $Name"
    & winget.exe uninstall --id $Id -e --silent --accept-source-agreements --disable-interactivity 2>&1 | Out-Null
    $ok = $LASTEXITCODE -eq 0
    $lnk = Join-Path (Get-StartMenuDir) "$Name.lnk"
    if ($ok -and (Test-Path -LiteralPath $lnk)) { Remove-Item -LiteralPath $lnk -Force -ErrorAction SilentlyContinue }
    Write-Log $(if ($ok) { "✓ $Name kaldırıldı." } else { "✗ $Name kaldırılamadı (kod $LASTEXITCODE)." })
}

function Remove-AppxEverywhere {
    <# Mağaza uygulamasını tüm kullanıcılardan ve yeni kullanıcı şablonundan kaldırır. #>
    param([string]$Pattern)
    Get-AppxPackage -AllUsers -Name $Pattern -ErrorAction SilentlyContinue | ForEach-Object {
        Write-Log "  Kaldırılıyor: $($_.Name)"
        Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction SilentlyContinue
    }
    Get-AppxProvisionedPackage -Online | Where-Object DisplayName -like $Pattern | ForEach-Object {
        Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null
    }
}

function Test-Appx {
    # Get-AppxPackage yavaştır: paket adları 3 sn önbelleklenir (bir sayfa tek sorguyla çizilir)
    param([string]$Pattern)
    if (-not $Global:AppxNames -or ((Get-Date) - $Global:AppxTime).TotalSeconds -gt 3) {
        $Global:AppxNames = @(Get-AppxPackage -ErrorAction SilentlyContinue | ForEach-Object Name); $Global:AppxTime = Get-Date }
    return [bool]($Global:AppxNames -like $Pattern)
}

# ---------------------------------------------------------------- Görünüm

function Set-DesktopWallpaper {
    param([string]$Path)
    Set-Reg 'HKCU\Control Panel\Desktop' 'WallpaperStyle' '10' 'String'
    Set-Reg 'HKCU\Control Panel\Desktop' 'TileWallpaper' '0' 'String'
    Set-Reg 'HKCU\Control Panel\Desktop' 'JPEGImportQuality' 100     # Windows yeniden sıkıştırmasın
    if ([Exodus.Wall]::Set($Path)) { Write-Log "✓ Masaüstü arka planı: $(Split-Path $Path -Leaf)" }
    else { Write-Log '✗ Masaüstü arka planı ayarlanamadı.' }
}

function Set-LockScreenImage {
    <# Windows'un kendi API'si (kullanıcı sonra Ayarlar'dan değiştirebilir). #>
    param([string]$Path)
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
        $asAction = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | Select-Object -First 1
        [void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        [void][Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
        $op = [Windows.Storage.StorageFile]::GetFileFromPathAsync($Path)
        $t = $asTask.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @($op))
        $t.Wait(-1) | Out-Null
        $a = $asAction.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($t.Result)))
        $a.Wait(-1) | Out-Null
        Set-Reg 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'RotatingLockScreenEnabled' 0
        Write-Log "✓ Kilit ekranı: $(Split-Path $Path -Leaf)"
    } catch {
        Write-Log "✗ Kilit ekranı ayarlanamadı: $($_.Exception.Message)"
    }
}

function Restart-Explorer {
    Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}

# ---------------------------------------------------------------- Sistem bilgisi
# ---------------------------------------------------------------- ExodusOS Memory (otomatik bellek iyileştirme)
# ExodusMemory.exe sistemle açılır, kapanınca kapanır; penceresiz ve bildirimsiz (Toolbox klasöründe: kilitli, silinemez):
#  - \ExodusOS\MemorySystem (SYSTEM, açılışta): 3 dakikada bir önemsiz önbelleği (düşük öncelikli bekleme listesi) boşaltır
#  - \ExodusOS\MemoryUser (Users grubu, oturum açınca): 3 dakikada bir, bellek %50'yi geçince oturumdaki arka plan
#    programlarını küçültür; öndeki pencereye ve tam ekran oyuna dokunmaz
function Get-MemoryTaskXml([string]$Kind) {
    $exe = Join-Path (Split-Path -Parent $Global:ExodusLibPath) 'ExodusMemory.exe'
    if ($Kind -eq 'system') {
        $trig = '<BootTrigger><Enabled>true</Enabled><Delay>PT1M</Delay></BootTrigger>'
        $prin = '<Principal id="Author"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal>'
    } else {
        $trig = '<LogonTrigger><Enabled>true</Enabled><Delay>PT1M</Delay></LogonTrigger>'
        $prin = '<Principal id="Author"><GroupId>S-1-5-32-545</GroupId><RunLevel>LeastPrivilege</RunLevel></Principal>'
    }
    @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo><Description>ExodusOS Memory: otomatik bellek iyileştirme</Description></RegistrationInfo>
  <Triggers>$trig</Triggers>
  <Principals>$prin</Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable>
    <IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>7</Priority><Enabled>true</Enabled><Hidden>true</Hidden>
    <RestartOnFailure><Interval>PT1M</Interval><Count>3</Count></RestartOnFailure>
  </Settings>
  <Actions Context="Author"><Exec><Command>$exe</Command><Arguments>/$Kind</Arguments></Exec></Actions>
</Task>
"@
}

function Test-MemoryOptimizer {
    Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\ExodusOS\MemoryUser'
}

function Set-MemoryOptimizer([bool]$On) {
    # Yönetici yetkisi gerekir (Toolbox ve ilk giriş betiği yetkili çalışır). Açınca hemen başlar (yeniden başlatma gerekmez).
    Unregister-ScheduledTask -TaskName 'Memory' -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue
    foreach ($k in 'system', 'user') {
        $name = if ($k -eq 'system') { 'MemorySystem' } else { 'MemoryUser' }
        Stop-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -ErrorAction SilentlyContinue
        if ($On) {
            Register-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -Xml (Get-MemoryTaskXml $k) -Force -ErrorAction Stop | Out-Null
            # kayıttan hemen sonra başlatma bazen tutmuyor: çalıştığı görülene kadar birkaç kez dene
            for ($t = 0; $t -lt 5; $t++) {
                Start-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2
                if ((Get-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\').State -eq 'Running') { break }
            }
        } else { Unregister-ScheduledTask -TaskName $name -TaskPath '\ExodusOS\' -Confirm:$false -ErrorAction SilentlyContinue }
    }
    if (-not $On) { Get-Process -Name ExodusMemory -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
}

function Get-ExodusMode {
    $f = 'C:\Windows\Setup\Scripts\mode.txt'
    if (Test-Path $f) { $m = (Get-Content $f -First 1).Trim() } else { $m = 'lite' }
    if ($m -eq 'superlite') { 'Superlite' } else { 'Lite' }
}

function Test-TamperProtection {
    # 5 = açık, 4 = kapalı
    return (Get-Reg 'HKLM\SOFTWARE\Microsoft\Windows Defender\Features' 'TamperProtection' 0) -eq 5
}
