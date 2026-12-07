# ExodusOS güncelleyicisi (SYSTEM olarak çalışır). Yalnızca ExodusOS katmanını (Toolbox klasörü) günceller;
# Windows'un kendi güncellemeleri Windows Update'ten gelir.
#   -Check : GitHub'daki son sürümü denetler; yeniyse indirir, imzasını ve özetini doğrular, hazır bekletir.
#            "Otomatik kur" açıksa ve Toolbox açık değilse hemen kurar.   (görev: \ExodusOS\UpdateCheck)
#   -Apply : hazır bekleyen güncellemeyi kurar; hata olursa eski sürümü geri yükler.  (görev: \ExodusOS\UpdateApply)
# Güvenlik: manifest.json, gizli anahtarı yalnızca geliştiricide duran RSA-3072 ile imzalıdır; açık anahtar
# (update-key.xml) kilitli Toolbox klasöründedir. İmza ya da SHA-256 tutmazsa hiçbir şey kurulmaz.
param([switch]$Check, [switch]$Apply)
$ErrorActionPreference = 'Stop'
$Repo  = 'ardaablak4141-beep/ExodusOS-11'
$Tbx   = Split-Path -Parent $MyInvocation.MyCommand.Path
$Data  = Join-Path $env:ProgramData 'ExodusOS'
$Dir   = Join-Path $Data 'Updates'
$State = 'HKLM:\SOFTWARE\ExodusOS\Update'
$LogF  = Join-Path $Data 'update.log'
function Log($t) { try { Add-Content -Path $LogF -Value ("[{0:yyyy-MM-dd HH:mm:ss}] {1}" -f (Get-Date), $t) -Encoding UTF8 } catch {} }
function Set-State($n, $v) { if (-not (Test-Path $State)) { New-Item $State -Force | Out-Null }; Set-ItemProperty $State -Name $n -Value $v }
function Get-State($n) { try { (Get-ItemProperty $State -Name $n -ErrorAction Stop).$n } catch { $null } }
function Get-Installed { $f = Join-Path $Tbx 'version.txt'; if (Test-Path $f) { (Get-Content $f -First 1).Trim() } else { '1.0' } }
function Ver($s) { try { [version]($(if ($s -notmatch '\.') { "$s.0" } else { $s })) } catch { [version]'0.0' } }
function Notify { Start-ScheduledTask -TaskPath '\ExodusOS\' -TaskName 'UpdateNotify' -ErrorAction SilentlyContinue }

function Test-Signature([byte[]]$Data, [byte[]]$Sig) {
    # update-key.xml: bir ya da birkaç açık anahtar (ana + yedek); herhangi biriyle imza tutarsa geçerli
    $x = [xml](Get-Content (Join-Path $Tbx 'update-key.xml') -Raw)
    foreach ($k in $x.SelectNodes('//RSAKeyValue')) {
        $p = New-Object Security.Cryptography.RSAParameters
        $p.Modulus  = [Convert]::FromBase64String($k.Modulus)
        $p.Exponent = [Convert]::FromBase64String($k.Exponent)
        $rsa = New-Object Security.Cryptography.RSACng; $rsa.ImportParameters($p)
        try { if ($rsa.VerifyData($Data, $Sig, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) { return $true } }
        finally { $rsa.Dispose() }
    }
    return $false
}
function Get-Sha256([string]$Path) { (Get-FileHash -Algorithm SHA256 -Path $Path).Hash.ToLower() }

# Doğrulanmış manifest (imza tutmazsa hata fırlatır)
function Read-Manifest([string]$JsonPath, [string]$SigPath) {
    $j = [IO.File]::ReadAllBytes($JsonPath); $s = [IO.File]::ReadAllBytes($SigPath)
    if (-not (Test-Signature $j $s)) { throw 'imza geçersiz (paket ExodusOS tarafından imzalanmamış)' }
    return ([Text.Encoding]::UTF8.GetString($j) | ConvertFrom-Json)
}

# Güncelleme klasörü: yalnızca SYSTEM ve Yöneticiler (doğrulama ile kurma arasında kimse paketi değiştiremesin)
function Initialize-Dir {
    if (-not (Test-Path $Dir)) { New-Item -ItemType Directory $Dir -Force | Out-Null }
    & icacls.exe $Dir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' /C /Q | Out-Null
}

function Get-Web {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = 'ExodusOS-Updater'; return $w
}

function Invoke-Check {
    Initialize-Dir
    $inst = Get-Installed; Set-State 'Installed' $inst; Set-State 'LastCheck' (Get-Date -Format 's')
    $w = Get-Web
    # Kaynak: GitHub. Test için yönetici "Source" ayarıyla başka adres verebilir; imza yine zorunludur.
    $src = Get-State 'Source'; if (-not $src) { $src = "https://github.com/$Repo/releases" }
    $base = "$src/latest/download"
    # önce geçici adla indir; imza tutarsa hazır bekleyen manifestin yerine geçer (sahte dosya iyisini bozamaz)
    $mj = Join-Path $Dir 'manifest.new.json'; $ms = Join-Path $Dir 'manifest.new.sig'
    try { $w.DownloadFile("$base/manifest.json", $mj); $w.DownloadFile("$base/manifest.sig", $ms) }
    catch {
        # 404: henüz yayınlanmış güncelleme yok (normal)
        if ($_.Exception.InnerException.Response.StatusCode -eq 404 -or "$_" -match '404') { Set-State 'LastError' ''; Log "denetim: yayın yok"; return }
        throw "GitHub'a ulaşılamadı: $($_.Exception.InnerException.Message)"
    }
    $m = Read-Manifest $mj $ms   # tutmazsa hata: aşağıdaki taşıma yapılmaz
    Move-Item $mj (Join-Path $Dir 'manifest.json') -Force; Move-Item $ms (Join-Path $Dir 'manifest.sig') -Force
    if ((Ver $m.version) -le (Ver $inst)) {
        Set-State 'Available' ''; Set-State 'LastError' ''; Log "denetim: güncel ($inst)"; return
    }
    $zip = Join-Path $Dir $m.package
    if (-not ((Test-Path $zip) -and (Get-Sha256 $zip) -eq $m.sha256)) {
        Log "indiriliyor: $($m.package) ($([math]::Round($m.size / 1KB)) KB)"
        $w.DownloadFile("$src/download/v$($m.version)/$($m.package)", "$zip.part")
        if ((Get-Sha256 "$zip.part") -ne $m.sha256) { Remove-Item "$zip.part" -Force; throw 'indirilen paket bozuk (SHA-256 tutmadı)' }
        Move-Item "$zip.part" $zip -Force
    }
    Set-State 'Available' $m.version; Set-State 'Notes' ([string]$m.notes); Set-State 'LastError' ''
    Log "hazır: $inst -> $($m.version)"
    $auto = (Get-State 'AutoInstall'); if ($null -eq $auto) { $auto = 1 }
    # bu sürüm bir kez kurulamayıp geri alındıysa her gün yeniden denenmez; kullanıcı Toolbox'tan elle kurabilir
    if ((Get-State 'Result') -eq "fail:$($m.version)") { $auto = 0 }
    $tbOpen = Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ExodusToolbox.ps1*' }
    if ($auto -eq 1 -and -not $tbOpen) { Invoke-Apply } else { Notify }
}

function Lock-Folder {
    # kurulumdaki kilit: sahibi TrustedInstaller; SYSTEM tam, diğerleri okuma+çalıştırma
    $ti = '*S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'; $eo = Split-Path -Parent $Tbx
    & icacls.exe $eo /inheritance:r /grant:r "$($ti):(OI)(CI)F" '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)RX' '*S-1-5-32-545:(OI)(CI)RX' '*S-1-15-2-1:(OI)(CI)RX' /C /Q | Out-Null
    & icacls.exe "$eo\*" /reset /T /C /Q | Out-Null
    & icacls.exe $eo /setowner $ti /T /C /Q | Out-Null
}

function Stop-Exodus {
    foreach ($n in 'MemorySystem', 'MemoryUser') { Stop-ScheduledTask -TaskPath '\ExodusOS\' -TaskName $n -ErrorAction SilentlyContinue }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ExodusToolbox.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Get-Process ExodusMemory, ExodusToolbox -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 1
}
function Start-Exodus {
    foreach ($n in 'MemorySystem', 'MemoryUser') { Start-ScheduledTask -TaskPath '\ExodusOS\' -TaskName $n -ErrorAction SilentlyContinue }
}

function Invoke-AsTI([string]$Command) {
    # korumalı Windows klasörleri için TrustedInstaller yetkisi (Toolbox'taki yöntemin aynısı; DLL'i kilitlememek için bellekte derlenir)
    if (-not ('Exodus.TI' -as [type])) { Add-Type -TypeDefinition (Get-Content (Join-Path $Tbx 'native.cs') -Raw -Encoding UTF8) }
    [Diagnostics.Process]::EnterDebugMode()
    if ((Get-Service TrustedInstaller).Status -ne 'Running') { Start-Service TrustedInstaller; Start-Sleep -Milliseconds 800 }
    $ti = Get-Process -Name TrustedInstaller | Select-Object -First 1
    return [Exodus.TI]::Run($ti.Id, $Command, [uint32]600000)
}
function Copy-Changed([string]$From, [string]$To) {
    # yalnızca farklı dosyaları kopyalar; kullanımdaki (yüklü DLL) dosya yeniden adlandırılıp yenisi konur
    if (-not (Test-Path $From)) { return }
    foreach ($f in Get-ChildItem $From -Recurse -File) {
        $d = Join-Path $To $f.FullName.Substring($From.TrimEnd('\').Length + 1)
        if ((Test-Path $d) -and (Get-FileHash $d).Hash -eq (Get-FileHash $f.FullName).Hash) { continue }
        New-Item -ItemType Directory (Split-Path $d) -Force | Out-Null
        try { Copy-Item $f.FullName $d -Force -ErrorAction Stop }
        catch { Rename-Item $d ("{0}.old{1}" -f (Split-Path $d -Leaf), [DateTime]::Now.Ticks) -Force -ErrorAction Stop; Copy-Item $f.FullName $d -Force -ErrorAction Stop }
    }
}
function Update-Windhawk {
    # Windhawk stilleri değiştiyse kurulumdaki gibi yeniden uygula (Windhawk kuruluysa); hizmet her durumda yeniden başlar
    if (-not (Get-Service Windhawk -ErrorAction SilentlyContinue)) { return }
    $wh = "$env:windir\Setup\Scripts\windhawk"; $pd = "$env:ProgramData\Windhawk"
    Stop-Service Windhawk -Force -ErrorAction SilentlyContinue
    try {
        foreach ($a in '64', '32') { Copy-Changed "$wh\golden\Engine\Mods\$a" "$pd\Engine\Mods\$a" }
        Copy-Changed "$wh\golden\ModsSource" "$pd\ModsSource"
        if (Test-Path "$wh\exodus-windhawk.reg") {   # reg.exe başarı iletisini bile hata akışına yazar: cmd içinde sustur
            & cmd.exe /c "reg.exe import `"$wh\exodus-windhawk.reg`" >nul 2>&1"; if ($LASTEXITCODE -ne 0) { throw "Windhawk ayarları içe aktarılamadı ($LASTEXITCODE)" } }
        Log 'Windhawk stilleri yeniden uygulandı'
    } finally { Start-Service Windhawk -ErrorAction SilentlyContinue }
}
function Invoke-SystemFiles([string]$Stage, [string]$Bak, [switch]$Restore) {
    $a = if ($Restore) { "-Restore -Backup `"$Bak`"" } else { "-Stage `"$Stage`" -Backup `"$Bak`"" }
    return Invoke-AsTI "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Tbx\system-apply.ps1`" $a"
}

function Invoke-Apply {
    Initialize-Dir
    $inst = Get-Installed
    $m = Read-Manifest (Join-Path $Dir 'manifest.json') (Join-Path $Dir 'manifest.sig')
    if ((Ver $m.version) -le (Ver $inst)) { Set-State 'Available' ''; Log "kurulum: zaten $inst"; return }
    $zip = Join-Path $Dir $m.package
    if (-not (Test-Path $zip) -or (Get-Sha256 $zip) -ne $m.sha256) { throw 'paket yok ya da bozuk; yeniden denetleyin' }
    Set-State 'Applying' $m.version
    Log "kuruluyor: $inst -> $($m.version)"
    $stage = Join-Path $Dir 'stage'; $bak = Join-Path $Dir 'backup'; $sysBak = Join-Path $Dir 'sysbackup'; $sysTouched = $false; $whTouched = $false
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    Expand-Archive -Path $zip -DestinationPath $stage -Force
    if (-not (Test-Path "$stage\Toolbox\ExodusToolbox.ps1")) { throw 'paket içeriği eksik' }
    # yeni betiklerde sözdizimi hatası varsa hiç dokunmadan vazgeç
    foreach ($f in Get-ChildItem "$stage\Toolbox" -Filter *.ps1 -Recurse) {
        $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$e)
        if ($e.Count) { throw "pakette betik hatası: $($f.Name) satır $($e[0].Extent.StartLineNumber)" }
    }
    # yedek
    & robocopy.exe $Tbx $bak /MIR /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "yedek alınamadı (robocopy $LASTEXITCODE)" }
    $memOn = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\ExodusOS\MemoryUser'
    Stop-Exodus
    try {
        # dosyaları yerleştir (silme yok: kurulumdaki yerel dosyalar kalır; gerekirse migrate.ps1 siler)
        # içeriğe (SHA-256) göre: boyutu ve tarihi aynı ama içeriği farklı dosya da kopyalanır
        Copy-Changed "$stage\Toolbox" $Tbx
        # yerel çağrı DLL'i yeniden derlenir (ayrı süreçte)
        $nd = Join-Path $Tbx 'Exodus.Native.dll'; Remove-Item $nd -Force -ErrorAction SilentlyContinue
        & powershell.exe -NoProfile -Command "Add-Type -TypeDefinition (Get-Content '$Tbx\native.cs' -Raw -Encoding UTF8) -OutputAssembly '$nd' -OutputType Library" | Out-Null
        # Toolbox dışındaki sistem dosyaları (duvar kâğıtları, temalar, Windhawk stilleri, kurulum betikleri...)
        if (Test-Path "$stage\System") {
            $sysTouched = $true
            $c = Invoke-SystemFiles "$stage\System" $sysBak
            if ($c -ne 0) { throw "sistem dosyaları yerleştirilemedi: $(Get-Content "$sysBak\hata.txt" -ErrorAction SilentlyContinue)" }
            $chg = @(Get-Content "$sysBak\degisen.txt" -ErrorAction SilentlyContinue | Where-Object { $_ })
            Log "sistem dosyaları: $($chg.Count) değişti"
            if ($chg -match 'windhawk') { $whTouched = $true; Update-Windhawk }
        }
        # ayar değişiklikleri: kurulu sürümden sonraki tüm geçiş betikleri sırayla (atlanan sürümlerinkiler de)
        $migs = @(Get-ChildItem "$stage\migrate" -Filter *.ps1 -ErrorAction SilentlyContinue |
                  Where-Object { (Ver $_.BaseName) -gt (Ver $inst) } | Sort-Object { Ver $_.BaseName })
        foreach ($mg in $migs) {
            Log "geçiş betiği: $($mg.BaseName)"
            $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($mg.FullName)`"" -WindowStyle Hidden -PassThru
            if (-not $p.WaitForExit(600000)) { $p.Kill(); throw "geçiş betiği $($mg.BaseName) 10 dakikada bitmedi" }
            if ($p.ExitCode -ne 0) { throw "geçiş betiği $($mg.BaseName) $($p.ExitCode) koduyla bitti" }
        }
        if ((Get-Installed) -ne $m.version) { throw 'sürüm dosyası yazılmadı' }
    } catch {
        $err = "$_"; Log "HATA: $err -> eski sürüm geri yükleniyor"
        # her adım ayrı: biri başarısız olsa da diğerleri yapılır (Toolbox, hizmetler mutlaka geri gelir)
        $steps = [ordered]@{
            'sistem dosyaları' = { if ($sysTouched) { $c = Invoke-SystemFiles '' $sysBak -Restore; if ($c -ne 0) { throw "kod $c" } } }
            'Windhawk'         = { if ($whTouched) { Update-Windhawk } }
            'Toolbox'          = { & robocopy.exe $bak $Tbx /MIR /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null; if ($LASTEXITCODE -ge 8) { throw "robocopy $LASTEXITCODE" } }
            'kilit'            = { Lock-Folder }
            'Memory'           = { if ($memOn) { Start-Exodus } }
        }
        foreach ($k in $steps.Keys) { try { & $steps[$k] } catch { Log "  geri alma adımı '$k' hatalı: $($_.Exception.Message) $($_.InvocationInfo.PositionMessage -replace '\s+', ' ')" } }
        Set-State 'Applying' ''; Set-State 'LastError' "$($m.version) kurulamadı: $err (eski sürüm geri yüklendi)"; Set-State 'Result' "fail:$($m.version)"
        Notify; return
    }
    Lock-Folder
    if ($memOn) { Start-Exodus }
    Set-State 'Installed' $m.version; Set-State 'Available' ''; Set-State 'Applying' ''; Set-State 'LastError' ''
    Set-State 'Result' "ok:$($m.version)"; Set-State 'LastInstall' (Get-Date -Format 's')
    Remove-Item $stage, $zip -Recurse -Force -ErrorAction SilentlyContinue
    Log "kuruldu: $($m.version)"
    Notify
}

try {
    if ($Apply) { Invoke-Apply } else { Invoke-Check }
} catch {
    Set-State 'Applying' ''
    Set-State 'LastError' "$($_.Exception.Message)"; Log "HATA: $($_.Exception.Message) $($_.InvocationInfo.PositionMessage -replace '\s+', ' ')"
    exit 1
}
if ((Get-Item $LogF -ErrorAction SilentlyContinue).Length -gt 64KB) { Get-Content $LogF -Tail 100 | Set-Content $LogF -Encoding UTF8 }
