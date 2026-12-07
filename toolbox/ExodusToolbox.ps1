# ExodusOS Toolbox
# ExodusOS'u kurduktan sonra bileşenleri geri yüklemek/kaldırmak, uygulama kurmak,
# ayarları değiştirmek ve bakım yapmak için tek pencere.
#Requires -Version 5.1

$ScriptPath = $MyInvocation.MyCommand.Path
$StartWatch = [Diagnostics.Stopwatch]::StartNew(); $StartMarks = New-Object Collections.Generic.List[string]

# ------------------------------------------------------------------ Yönetici + genel kapsam
# Olay işleyicileri ve kapanışlar (GetNewClosure) fonksiyonları ancak genel kapsamda görür.
# Bu yüzden script her zaman yönetici olarak ve nokta-kaynaklı (". script") çalıştırılır.
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -or $MyInvocation.InvocationName -ne '.') {
    # Başlatıcı (ExodusToolbox.exe) yönetici izni ister ve betiği konsolsuz, nokta-kaynaklı açar
    Start-Process -FilePath (Join-Path (Split-Path -Parent $ScriptPath) 'ExodusToolbox.exe')
    exit
}

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $ScriptPath
$Version = if (Test-Path "$Root\version.txt") { (Get-Content "$Root\version.txt" -First 1).Trim() } else { '1.0' }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
. "$Root\lib.ps1"
. "$Root\catalog.ps1"
$StartMarks.Add("betikler=$($StartWatch.ElapsedMilliseconds)")

# ------------------------------------------------------------------ Pencere
# Görev çubuğu kimliği: sabitlenmiş kısayolla (aynı kimlik) eşleşsin, PowerShell olarak görünmesin. Pencereden önce.
[void][Exodus.Shell]::SetCurrentProcessExplicitAppUserModelID('ExodusOS.Toolbox')
$xamlText = Get-Content "$Root\ui.xaml" -Raw -Encoding UTF8
if ($Global:ExodusEN) {
    # Pencere ve şablon metinleri (Text, Content, ToolTip, Tag, Setter Value) çevrilir
    $xamlText = [regex]::Replace($xamlText, '((?:Text|Content|ToolTip|Tag|Value|Title)=")([^"{&]+)(")', { param($m) $m.Groups[1].Value + [Security.SecurityElement]::Escape((L ([Net.WebUtility]::HtmlDecode($m.Groups[2].Value)))) + $m.Groups[3].Value })
}
$StartMarks.Add("çeviri=$($StartWatch.ElapsedMilliseconds)")
[xml]$xaml = $xamlText
$Window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$StartMarks.Add("xaml=$($StartWatch.ElapsedMilliseconds)")
$UI = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.Attributes | Where-Object LocalName -eq 'Name' | Select-Object -First 1
    $UI[$n.Value] = $Window.FindName($n.Value)
}

# Windows özellik listesi (DISM) birkaç saniye sürer: açılışta arka planda okunur
$Global:FeatureState = [hashtable]::Synchronized(@{})
$fps = [powershell]::Create().AddScript({
    param($h) Get-WindowsOptionalFeature -Online -ErrorAction Stop | ForEach-Object { $h[$_.FeatureName] = "$($_.State)" }
}).AddArgument($Global:FeatureState)
$Global:FeatureJob = @{ PS = $fps; Handle = $fps.BeginInvoke() }

$Global:Sync = [hashtable]::Synchronized(@{
    Window = $Window; Log = $UI.Log; Status = $UI.Status; Busy = $false; NeedReboot = $false
})

# Arayüzde yakalanmamış bir hata pencereyi kapatmasın: günlüğe yaz, devam et
$Window.Dispatcher.Add_UnhandledException({
    param($s, $e)
    try { Write-Log "✗ Hata: $($e.Exception.Message)" } catch {}
    $e.Handled = $true
})
$Window.Add_SourceInitialized({
    $h = (New-Object System.Windows.Interop.WindowInteropHelper($Window)).Handle
    $one = 1; [void][Exodus.Dwm]::DwmSetWindowAttribute($h, 20, [ref]$one, 4)
})

$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }
$C = @{
    Raised = & $brush '#1E1A2C'; Line = & $brush '#3C3850'; Muted = & $brush '#8E8A9E'
    Steel = & $brush '#C4C3C6'; Silver = & $brush '#F0F0F0'; Magenta = & $brush '#C828FF'
    Violet = & $brush '#8A02F9'; Warn = & $brush '#FFB547'
}

function Load-Bitmap([string]$Path, [int]$Width = 0) {
    if (-not (Test-Path $Path)) { return $null }
    $b = New-Object Windows.Media.Imaging.BitmapImage
    $b.BeginInit(); $b.UriSource = [Uri]$Path; $b.CacheOption = 'OnLoad'
    if ($Width) { $b.DecodePixelWidth = $Width }
    $b.EndInit(); $b.Freeze(); return $b
}

$UI.Logo.Source = Load-Bitmap "$Root\assets\mark.png" 140
# Pencere ve görev çubuğu simgesi: Toolbox logosu (PowerShell simgesi değil)
$Window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]"$Root\assets\exodus.ico")
$Mode = Get-ExodusMode
# Sonraki açılışlar onay penceresiz olsun (görev yoksa bu kullanıcı için kurulur)
# Görev zaten varsa (kayıt defterinden hızlı kontrol) yeniden kurulmaz: Zamanlanmış Görev modülü yavaş yüklenir
if (-not (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\ExodusOS\Toolbox_$env:USERNAME")) {
    try { Register-ToolboxTask } catch {}
}
$OsBuild = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber).CurrentBuildNumber
$UI.SideMode.Text = "ExodusOS 11 $Mode"
$UI.SideBuild.Text = L "Derleme $OsBuild · Toolbox $Version"

# ------------------------------------------------------------------ Arka plan işleri
$LibPath = "$Root\lib.ps1"
function Start-ExodusTask {
    <# Kodu ayrı iş parçacığında çalıştırır; arayüz donmaz. #>
    param([string]$Title, [string]$Code, $Value = $null, [scriptblock]$OnDone = $null, [bool]$Reboot = $false)
    $Title = L $Title
    if ($Sync.Busy) {
        [System.Windows.MessageBox]::Show((L 'Başka bir işlem sürüyor, bitmesini bekleyin.'), 'ExodusOS Toolbox', 'OK', 'Information') | Out-Null
        return
    }
    $Sync.Busy = $true
    $UI.Busy.Visibility = 'Visible'
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'; $rs.ThreadOptions = 'ReuseThread'; $rs.Open()
    $rs.SessionStateProxy.SetVariable('Sync', $Sync)
    $rs.SessionStateProxy.SetVariable('Value', $Value)
    $rs.SessionStateProxy.SetVariable('LibPath', $LibPath)
    $rs.SessionStateProxy.SetVariable('TaskCode', $Code)
    $rs.SessionStateProxy.SetVariable('TaskTitle', $Title)
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript({
        $ErrorActionPreference = 'Continue'
        . $LibPath
        Write-Log "▶ $TaskTitle"
        try { & ([scriptblock]::Create($TaskCode)) }
        catch { Write-Log "✗ Hata: $($_.Exception.Message)" }
    })
    $handle = $ps.BeginInvoke()
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(300)
    $timer.Add_Tick({
        if ($handle.IsCompleted) {
            $timer.Stop()
            try { $ps.EndInvoke($handle) | Out-Null } catch {}
            $ps.Dispose(); $rs.Dispose()
            $Sync.Busy = $false
            $UI.Busy.Visibility = 'Collapsed'
            if ($Reboot) { $Sync.NeedReboot = $true; $UI.RebootBtn.Visibility = 'Visible'
                           Write-Log 'Değişikliğin tamamlanması için bilgisayarı yeniden başlatın.' }
            if ($OnDone) { try { & $OnDone } catch { Write-Log "✗ Hata: $($_.Exception.Message)" } }
        }
    }.GetNewClosure())
    $timer.Start()
}

function Confirm-Action([string]$Text) {
    return ([System.Windows.MessageBox]::Show((L $Text), 'ExodusOS Toolbox', 'YesNo', 'Warning') -eq 'Yes')
}

# ------------------------------------------------------------------ Arayüz yapı taşları
function New-Text([string]$Text, [double]$Size = 14, $Color = $null, [string]$Weight = 'Normal', [string]$Margin = '0') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = L $Text; $t.FontSize = $Size; $t.FontWeight = $Weight; $t.TextWrapping = 'Wrap'; $t.Margin = $Margin
    if ($Color) { $t.Foreground = $Color }
    return $t
}

function New-Section([string]$Text) {
    New-Text $Text 15 $C.Magenta 'SemiBold' '2,22,0,10'
}

function New-Card($Title, $Desc, $Right, [string]$Extra = '') {
    $b = New-Object Windows.Controls.Border
    $b.Background = $C.Raised; $b.CornerRadius = 10; $b.Padding = '18,14'; $b.Margin = '0,0,0,8'
    $g = New-Object Windows.Controls.Grid
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = '*'
    $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
    $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '0,0,24,0'
    $tp = New-Object Windows.Controls.StackPanel; $tp.Orientation = 'Horizontal'
    $tp.Children.Add((New-Text $Title 15 $C.Silver 'SemiBold')) | Out-Null
    if ($Extra) {
        $tag = New-Object Windows.Controls.Border
        $tag.CornerRadius = 4; $tag.Padding = '6,1'; $tag.Margin = '10,0,0,0'; $tag.BorderBrush = $C.Line; $tag.BorderThickness = 1
        $tag.Child = (New-Text $Extra 11 $C.Muted); $tag.VerticalAlignment = 'Center'
        $tp.Children.Add($tag) | Out-Null
    }
    $sp.Children.Add($tp) | Out-Null
    if ($Desc) { $sp.Children.Add((New-Text $Desc 13 $C.Muted 'Normal' '0,3,0,0')) | Out-Null }
    $g.Children.Add($sp) | Out-Null
    if ($Right) { [Windows.Controls.Grid]::SetColumn($Right, 1); $Right.VerticalAlignment = 'Center'; $g.Children.Add($Right) | Out-Null }
    $b.Child = $g
    return $b
}

function New-Button([string]$Label, [switch]$Primary) {
    $btn = New-Object Windows.Controls.Button
    $btn.Content = L $Label
    $btn.Style = $Window.FindResource($(if ($Primary) { 'Primary' } else { 'Secondary' }))
    return $btn
}

function Safe-Get($Item) {
    try { return & $Item.Get } catch { return $null }
}

# Katalog öğesinden kart üret
function New-ItemCard($Item, [scriptblock]$Refresh) {
    $extra = if ($Item.Reboot) { 'yeniden başlatma' } else { '' }
    switch ($Item.Kind) {
        'toggle' {
            $sw = New-Object Windows.Controls.CheckBox
            $sw.Style = $Window.FindResource('Switch')
            $state = Safe-Get $Item
            $sw.IsChecked = [bool]$state
            $sw.Tag = $Item
            $sw.Add_Click({
                param($s, $e)
                $it = $s.Tag
                $turnOn = [bool]$s.IsChecked
                $s.IsChecked = -not $turnOn          # gerçek durum iş bitince yansır
                if ($it.Warn -and -not $turnOn -and -not (Confirm-Action $it.Warn)) { return }
                $code = if ($turnOn) { $it.On } else { $it.Off }
                $verb = if ($turnOn) { 'açılıyor' } else { 'kapatılıyor' }
                $sender = $s
                Start-ExodusTask "$(L $it.Title) $(L $verb)" $code.ToString() -Reboot ([bool]$it.Reboot) -OnDone {
                    $sender.IsChecked = [bool](Safe-Get $it)
                    if ($it.Explorer) { Restart-Explorer }
                }.GetNewClosure()
            })
            return New-Card $Item.Title $Item.Desc $sw $extra
        }
        'choice' {
            $panel = New-Object Windows.Controls.Border
            $panel.CornerRadius = 8; $panel.Background = $Window.FindResource('Void'); $panel.Padding = '2'
            $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
            $current = Safe-Get $Item
            $group = 'g' + [guid]::NewGuid().ToString('N')
            foreach ($opt in $Item.Options) {
                $rb = New-Object Windows.Controls.RadioButton
                $rb.Style = $Window.FindResource('Segment'); $rb.Content = L $opt; $rb.Uid = $opt; $rb.GroupName = $group
                $rb.IsChecked = ($opt -eq $current); $rb.Tag = $Item
                $rb.Add_Click({
                    param($s, $e)
                    $it = $s.Tag; $val = [string]$s.Uid
                    if ($val -eq (Safe-Get $it)) { return }
                    if ($val -eq 'Kapalı' -and -not (Confirm-Action ((L '{0} tamamen kapatılsın mı? Güvenlik güncellemeleri gelmez.') -f (L $it.Title)))) {
                        & $Refresh; return }
                    Start-ExodusTask "$(L $it.Title): $(L $val)" $it.Set.ToString() -Value $val -Reboot ([bool]$it.Reboot) -OnDone $Refresh
                }.GetNewClosure())
                $sp.Children.Add($rb) | Out-Null
            }
            $panel.Child = $sp
            return New-Card $Item.Title $Item.Desc $panel $extra
        }
        'button' {
            $btn = New-Button $(if ($Item.Label) { $Item.Label } else { 'Çalıştır' })
            $btn.Tag = $Item
            $btn.Add_Click({
                param($s, $e)
                $it = $s.Tag
                if ($it.Warn -and -not (Confirm-Action $it.Warn)) { return }
                Start-ExodusTask (L $it.Title) $it.Run.ToString() -Reboot ([bool]$it.Reboot)
            })
            return New-Card $Item.Title $Item.Desc $btn $extra
        }
        'feature' {
            $sw = New-Object Windows.Controls.CheckBox
            $sw.Style = $Window.FindResource('Switch')
            $state = $Global:FeatureState[$Item.Feature]
            if ($null -eq $state) { $sw.IsEnabled = $false; $extra = 'bu sürümde yok' }
            $sw.IsChecked = ($state -eq 'Enabled')
            $sw.Tag = $Item
            $sw.Add_Click({
                param($s, $e)
                $it = $s.Tag; $turnOn = [bool]$s.IsChecked; $s.IsChecked = -not $turnOn
                $names = @($it.Feature) + @($it.Also | Where-Object { $_ })
                $code = if ($turnOn) {
                    "foreach (`$f in '$($names -join "','")') { Write-Log `"  `$f etkinleştiriliyor...`"; Enable-WindowsOptionalFeature -Online -FeatureName `$f -All -NoRestart | Out-Null }; Write-Log '✓ Tamam.'"
                } else {
                    "foreach (`$f in '$($names -join "','")') { Write-Log `"  `$f kapatılıyor...`"; Disable-WindowsOptionalFeature -Online -FeatureName `$f -NoRestart | Out-Null }; Write-Log '✓ Tamam.'"
                }
                $sender = $s
                Start-ExodusTask (L $it.Title) $code -Reboot $true -OnDone {
                    $st = (Get-WindowsOptionalFeature -Online -FeatureName $it.Feature -ErrorAction SilentlyContinue).State
                    $Global:FeatureState[$it.Feature] = "$st"
                    $sender.IsChecked = ("$st" -in 'Enabled', 'EnablePending')
                }.GetNewClosure()
            })
            return New-Card $Item.Title $Item.Desc $sw $extra
        }
    }
}

function Add-CatalogPage($Items, [scriptblock]$Refresh) {
    $section = ''
    foreach ($it in $Items) {
        if ($it.Section -ne $section) { $section = $it.Section; $UI.PageHost.Children.Add((New-Section $section)) | Out-Null }
        $UI.PageHost.Children.Add((New-ItemCard $it $Refresh)) | Out-Null
    }
}

function Set-Page([string]$Title, [string]$Sub) {
    $UI.PageTitle.Text = L $Title; $UI.PageSub.Text = L $Sub
    $UI.PageHost.Children.Clear(); $UI.Scroller.ScrollToTop()
}

# ------------------------------------------------------------------ Sayfalar
function Show-Home {
    Set-Page 'Ana sayfa' 'Sisteminizin özeti ve sık kullanılan işlemler.'
    $hero = New-Object Windows.Controls.Border
    $hero.CornerRadius = 14; $hero.Padding = '28,24'; $hero.Margin = '0,6,0,8'
    $hero.Background = $Window.FindResource('Accent')
    $hg = New-Object Windows.Controls.StackPanel
    $hg.Children.Add((New-Text "ExodusOS 11 $Mode" 26 $C.Silver 'Bold')) | Out-Null
    $hg.Children.Add((New-Text "Sürüm $((Get-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion' '')) · Derleme $OsBuild.$((Get-Reg 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'UBR' 0))" 14 (& $brush '#E9DDFF') 'Normal' '0,4,0,0')) | Out-Null
    $hg.Children.Add((New-Text 'Hafif, hızlı, senin.' 14 (& $brush '#E9DDFF') 'Normal' '0,14,0,0')) | Out-Null
    $hero.Child = $hg
    $UI.PageHost.Children.Add($hero) | Out-Null

    # Bilgi kutucukları
    # Donanım adları değişmez: ilk açılışta bir kez okunur. WMI yerine kayıt defteri/Windows çağrıları (açılışta ~1,5 sn kazanç)
    if (-not $Global:HwInfo) {
        $cpuName = (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction SilentlyContinue).ProcessorNameString
        $gpuName = Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue |
            Where-Object PSChildName -match '^\d{4}$' | ForEach-Object { (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).DriverDesc } |
            Where-Object { $_ } | Select-Object -First 1
        $Global:HwInfo = @{ Cpu = "$cpuName".Trim(); Gpu = "$gpuName" }
    }
    $cpu = $Global:HwInfo.Cpu
    $mem = [Exodus.Sys]::Memory()
    $ramGB = [math]::Round($mem[0] / 1GB, 1)
    $freeRam = [math]::Round($mem[1] / 1GB, 1)
    $disk = New-Object IO.DriveInfo $env:SystemDrive
    $disk = @{ FreeSpace = $disk.AvailableFreeSpace; Size = $disk.TotalSize }
    $up = [TimeSpan]::FromMilliseconds([Exodus.Sys]::GetTickCount64())
    $gpu = $Global:HwInfo.Gpu
    $def = if ((Get-ServiceStart 'WinDefend') -eq 4) { 'Kapalı' } else { 'Açık' }
    $wu = & ($Components | Where-Object Title -eq 'Windows Update').Get
    $tiles = @(
        @('İşlemci', $cpu), @('Ekran kartı', $gpu),
        @('Bellek', "$freeRam GB boş / $ramGB GB"),
        @(('Disk ' + $env:SystemDrive), ('{0} GB boş / {1} GB' -f [math]::Round($disk.FreeSpace / 1GB), [math]::Round($disk.Size / 1GB))),
        @('Çalışma süresi', ('{0} gün {1} sa {2} dk' -f $up.Days, $up.Hours, $up.Minutes)),
        @('Koruma / Güncelleme', "$(L $def) / $(L $wu)"))
    $wrap = New-Object Windows.Controls.Primitives.UniformGrid; $wrap.Columns = 3; $wrap.Margin = '-4,0,-4,0'
    foreach ($t in $tiles) {
        $b = New-Object Windows.Controls.Border
        $b.Background = $C.Raised; $b.CornerRadius = 10; $b.Padding = '16,12'; $b.Margin = '4'
        $sp = New-Object Windows.Controls.StackPanel
        $sp.Children.Add((New-Text $t[0] 12 $C.Muted)) | Out-Null
        $v = New-Text $t[1] 14 $C.Silver 'SemiBold' '0,4,0,0'; $v.TextTrimming = 'CharacterEllipsis'; $v.TextWrapping = 'NoWrap'; $v.ToolTip = $t[1]
        $sp.Children.Add($v) | Out-Null
        $b.Child = $sp; $wrap.Children.Add($b) | Out-Null
    }
    $UI.PageHost.Children.Add($wrap) | Out-Null

    $UI.PageHost.Children.Add((New-Section 'Hızlı işlemler')) | Out-Null
    $quick = New-Object Windows.Controls.WrapPanel
    $actions = @(
        @{ L = 'Geçici dosyaları temizle'; I = ($Maintenance | Where-Object Title -eq 'Geçici dosyaları temizle') }
        @{ L = 'Tüm uygulamaları güncelle'; I = ($Maintenance | Where-Object Title -eq 'Tüm uygulamaları güncelle') }
        @{ L = 'Geri yükleme noktası oluştur'; I = ($Maintenance | Where-Object Title -eq 'Geri yükleme noktası oluştur') })
    foreach ($a in $actions) {
        $btn = New-Button $a.L; $btn.Margin = '0,0,8,8'; $btn.Tag = $a.I
        $btn.Add_Click({ param($s, $e) Start-ExodusTask $s.Tag.Title $s.Tag.Run.ToString() })
        $quick.Children.Add($btn) | Out-Null
    }
    $g = New-Button 'Oyuncu paketi seç' -Primary; $g.Margin = '0,0,8,8'
    $g.Add_Click({ $Global:PendingBundle = 'Oyuncu'; $UI.NavApps.IsChecked = $true })
    $quick.Children.Add($g) | Out-Null
    $UI.PageHost.Children.Add($quick) | Out-Null

    $UI.PageHost.Children.Add((New-Section 'İpucu')) | Out-Null
    $UI.PageHost.Children.Add((New-Card 'Büyük değişikliklerden önce geri yükleme noktası oluşturun' `
        'Bileşenler veya Ayarlar sayfasında bir şeyi değiştirmeden önce Bakım > Geri yükleme noktası oluştur ile güvenli bir dönüş noktası alın.' $null)) | Out-Null
}

function Show-Apps {
    Set-Page 'Uygulamalar' 'Seçtiklerinizi winget ile sessizce, resmî kaynaklarından kurar. Reklam ve ek yazılım yok.'
    $Global:AppChecks = @()

    $bar = New-Object Windows.Controls.Grid; $bar.Margin = '0,4,0,4'
    foreach ($w in '*', 'Auto', 'Auto', 'Auto') { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $w; $bar.ColumnDefinitions.Add($cd) }
    $search = New-Object Windows.Controls.TextBox; $search.Style = $Window.FindResource('Search'); $search.Margin = '0,0,8,0'
    $clear = New-Button 'Seçimi temizle'; $clear.Margin = '0,0,8,0'; [Windows.Controls.Grid]::SetColumn($clear, 1)
    $upd = New-Button 'Sürümler okunuyor...'; $upd.IsEnabled = $false; $upd.Margin = '0,0,8,0'; [Windows.Controls.Grid]::SetColumn($upd, 2)
    $install = New-Button 'Seçilenleri yükle (0)' -Primary; $install.IsEnabled = $false; [Windows.Controls.Grid]::SetColumn($install, 3)
    $bar.Children.Add($search) | Out-Null; $bar.Children.Add($clear) | Out-Null; $bar.Children.Add($upd) | Out-Null; $bar.Children.Add($install) | Out-Null
    $UI.PageHost.Children.Add($bar) | Out-Null

    $bundles = New-Object Windows.Controls.WrapPanel; $bundles.Margin = '0,10,0,0'
    $bundles.Children.Add((New-Text 'Hazır paketler:' 13 $C.Muted 'Normal' '0,6,10,0')) | Out-Null
    $updateCount = {
        $n = @($Global:AppChecks | Where-Object { $_.IsChecked }).Count
        $install.Content = L "Seçilenleri yükle ($n)"; $install.IsEnabled = ($n -gt 0)
    }.GetNewClosure()
    foreach ($bn in $AppBundles.Keys) {
        $b = New-Button $bn; $b.Margin = '0,0,8,0'; $b.Padding = '12,5'; $b.Tag = $bn
        $b.Add_Click({ param($s, $e)
            foreach ($cb in $Global:AppChecks) { if ($AppBundles[$s.Tag] -contains $cb.Tag.Id) { $cb.IsChecked = $true } }
            & $updateCount }.GetNewClosure())
        $bundles.Children.Add($b) | Out-Null
    }
    $UI.PageHost.Children.Add($bundles) | Out-Null

    # Kurulu sürüm / yeni sürüm: winget arka planda okunur (sayfa beklemez), 2 dakika önbellekte kalır
    $applyVersions = {
        $n = 0
        foreach ($cb in $Global:AppChecks) {
            $tb = New-Object Windows.Controls.TextBlock
            $tb.Inlines.Add((New-Object Windows.Documents.Run $cb.Tag.Name))
            $vi = if ($Global:AppVersions) { $Global:AppVersions[$cb.Tag.Id] } else { $null }
            if ($vi) {
                $r = New-Object Windows.Documents.Run ('  ' + $vi.Version); $r.Foreground = $C.Muted; $r.FontSize = 12; $tb.Inlines.Add($r)
                if ($vi.Available) {
                    $n++
                    $r2 = New-Object Windows.Documents.Run (' → ' + $vi.Available); $r2.Foreground = $C.Magenta; $r2.FontSize = 12; $tb.Inlines.Add($r2)
                    $cb.ToolTip = (L "Yüklü: {0} · Yeni sürüm: {1}") -f $vi.Version, $vi.Available
                } else { $cb.ToolTip = (L "Yüklü: {0} (güncel)") -f $vi.Version }
            } else { $cb.ToolTip = $cb.Tag.Id }
            $cb.Content = $tb
        }
        $upd.Content = if ($n) { L "Güncellemeleri yükle ($n)" } else { L 'Hepsi güncel' }
        $upd.IsEnabled = ($n -gt 0)
    }.GetNewClosure()
    $refreshVersions = {
        param([bool]$Force)
        if (-not $Force -and $Global:AppVersions -and ((Get-Date) - $Global:AppVersionsTime).TotalSeconds -lt 120) { & $applyVersions; return }
        $upd.Content = L 'Sürümler okunuyor...'; $upd.IsEnabled = $false
        $av = $applyVersions      # iç içe closure yalnızca yerel değişkenleri yakalar
        $vps = [powershell]::Create().AddScript({ param($lib) . $lib; Get-AppVersions }).AddArgument($LibPath)
        $vh = $vps.BeginInvoke()
        $vt = New-Object Windows.Threading.DispatcherTimer; $vt.Interval = [TimeSpan]::FromMilliseconds(400)
        $vt.Add_Tick({
            if (-not $vh.IsCompleted) { return }
            $vt.Stop()
            try { $Global:AppVersions = @($vps.EndInvoke($vh))[0]; $Global:AppVersionsTime = Get-Date } catch { $Global:AppVersions = @{} }
            $vps.Dispose()
            if ($Global:AppChecks -and $av) { & $av }
        }.GetNewClosure())
        $vt.Start()
    }.GetNewClosure()

    $groups = @()
    foreach ($cat in $Apps.Keys) {
        $hdr = New-Section $cat
        $wp = New-Object Windows.Controls.WrapPanel
        foreach ($app in $Apps[$cat]) {
            $cb = New-Object Windows.Controls.CheckBox
            $cb.Style = $Window.FindResource('Chip'); $cb.Content = $app.Name; $cb.Tag = $app
            $cb.ToolTip = $app.Id
            $cb.Add_Click($updateCount)
            $wp.Children.Add($cb) | Out-Null
            $Global:AppChecks += $cb
        }
        $UI.PageHost.Children.Add($hdr) | Out-Null; $UI.PageHost.Children.Add($wp) | Out-Null
        $groups += , @($hdr, $wp)
    }

    $search.Add_TextChanged({
        $q = $search.Text.Trim().ToLower()
        foreach ($pair in $groups) {
            $any = $false
            foreach ($cb in $pair[1].Children) {
                $hit = (-not $q) -or $cb.Tag.Name.ToLower().Contains($q) -or $cb.Tag.Id.ToLower().Contains($q)
                $cb.Visibility = if ($hit) { 'Visible' } else { 'Collapsed' }
                if ($hit) { $any = $true }
            }
            $vis = if ($any) { 'Visible' } else { 'Collapsed' }
            $pair[0].Visibility = $vis; $pair[1].Visibility = $vis
        }
    }.GetNewClosure())
    $clear.Add_Click({ foreach ($cb in $Global:AppChecks) { $cb.IsChecked = $false }; & $updateCount }.GetNewClosure())
    $install.Add_Click({
        $sel = @($Global:AppChecks | Where-Object { $_.IsChecked } | ForEach-Object { @{ Id = $_.Tag.Id; Name = $_.Tag.Name } })
        if (-not $sel.Count) { return }
        $code = {
            $i = 0
            foreach ($a in $Value) { $i++; Write-Log "[$i/$($Value.Count)]"; Install-App $a.Id $a.Name }
            Write-Log "✓ Kurulum listesi bitti ($($Value.Count) uygulama)."
        }
        # GetNewClosure yalnızca bu işleyicinin yerel değişkenlerini yakalar: sayaç burada yerele alınır
        $uc = $updateCount
        $rv = $refreshVersions
        Start-ExodusTask (L "$($sel.Count) uygulama yükleniyor") $code.ToString() -Value $sel -OnDone {
            foreach ($cb in $Global:AppChecks) { $cb.IsChecked = $false }
            if ($uc) { & $uc }
            if ($rv) { & $rv $true } }.GetNewClosure()
    }.GetNewClosure())
    $upd.Add_Click({
        $list = @($Global:AppChecks | Where-Object { $Global:AppVersions -and $Global:AppVersions[$_.Tag.Id] -and $Global:AppVersions[$_.Tag.Id].Available } |
                  ForEach-Object { @{ Id = $_.Tag.Id; Name = $_.Tag.Name } })
        if (-not $list.Count) { return }
        $rv = $refreshVersions
        Start-ExodusTask (L "$($list.Count) uygulama güncelleniyor") 'Update-CatalogApps -Apps $Value' -Value $list -OnDone { if ($rv) { & $rv $true } }.GetNewClosure()
    }.GetNewClosure())
    & $refreshVersions $false


    if ($Global:PendingBundle) {
        foreach ($cb in $Global:AppChecks) { if ($AppBundles[$Global:PendingBundle] -contains $cb.Tag.Id) { $cb.IsChecked = $true } }
        $Global:PendingBundle = $null; & $updateCount
    }
}

function Show-Components {
    Set-Page 'Bileşenler' 'ExodusOS''ta kaldırılan veya kapatılan Windows parçalarını geri getirin ya da kaldırın.'
    if ($Global:FeatureJob) {   # açılışta arka planda başlatılan okuma bitmediyse bekle
        $Window.Cursor = [System.Windows.Input.Cursors]::Wait
        try { [void]$Global:FeatureJob.PS.EndInvoke($Global:FeatureJob.Handle) } catch { Write-Log "Windows özellikleri okunamadı: $($_.Exception.Message)" }
        $Global:FeatureJob.PS.Dispose(); $Global:FeatureJob = $null
        $Window.Cursor = $null
    }
    Add-CatalogPage $Components { Show-Components }
}

function Show-Tweaks {
    Set-Page 'Ayarlar' 'Gizlilik, Gezgin, performans ve oyun ayarları. Her anahtar anında uygulanır ve geri alınabilir.'
    Add-CatalogPage $Tweaks { Show-Tweaks }
}

function Show-Maintenance {
    Set-Page 'Bakım' 'Temizlik, onarım ve güncelleme araçları.'
    Add-CatalogPage $Maintenance { Show-Maintenance }
}

function Show-Look {
    Set-Page 'Görünüm' 'Duvar kağıdını ve kilit ekranını seçin. Ayarlar > Kişiselleştirme''den de değiştirebilirsiniz.'
    $dir = "$env:SystemRoot\Web\Wallpaper\ExodusOS"
    $names = @{ exodus = 'ExodusOS'; xplanet = 'ExodusOS X'; logo = 'ExodusOS Logo'; ufuk = 'Ufuk'; gezegen = 'Gezegen'; dalga = 'Dalga'; 'neon-sehir' = 'Neon Şehir'; galaksi = 'Galaksi'; gol = 'Göl' }
    $UI.PageHost.Children.Add((New-Section 'ExodusOS duvar kağıtları')) | Out-Null
    $grid = New-Object Windows.Controls.WrapPanel
    $files = @(Get-ChildItem $dir -Filter *.jpg -ErrorAction SilentlyContinue)
    if (-not $files) { $UI.PageHost.Children.Add((New-Text "Duvar kağıdı klasörü bulunamadı: $dir" 13 $C.Muted)) | Out-Null }
    foreach ($f in $files) {
        $card = New-Object Windows.Controls.Border
        $card.Background = $C.Raised; $card.CornerRadius = 10; $card.Margin = '0,0,12,12'; $card.Width = 286; $card.Padding = '8'
        $sp = New-Object Windows.Controls.StackPanel
        $imgB = New-Object Windows.Controls.Border; $imgB.CornerRadius = 6; $imgB.Height = 152; $imgB.ClipToBounds = $true
        $ib = New-Object Windows.Media.ImageBrush; $thumb = Join-Path $Root "assets\thumbs\$($f.Name)"   # hazır küçük önizleme: 4K resmi çözmekten çok hızlı
        $ib.ImageSource = $(if (Test-Path $thumb) { Load-Bitmap $thumb } else { Load-Bitmap $f.FullName 560 }); $ib.Stretch = 'UniformToFill'
        $imgB.Background = $ib
        $sp.Children.Add($imgB) | Out-Null
        $title = if ($names[$f.BaseName]) { $names[$f.BaseName] } else { $f.BaseName }
        $sp.Children.Add((New-Text $title 14 $C.Silver 'SemiBold' '4,10,0,8')) | Out-Null
        $row = New-Object Windows.Controls.Primitives.UniformGrid; $row.Columns = 2
        $b1 = New-Button 'Masaüstü'; $b1.Margin = '0,0,4,0'; $b1.Padding = '8,6'; $b1.Tag = $f.FullName
        $b2 = New-Button 'Kilit ekranı'; $b2.Margin = '4,0,0,0'; $b2.Padding = '8,6'; $b2.Tag = $f.FullName
        $b1.Add_Click({ param($s, $e) Start-ExodusTask 'Masaüstü arka planı' 'Set-DesktopWallpaper $Value' -Value $s.Tag })
        $b2.Add_Click({ param($s, $e) Start-ExodusTask 'Kilit ekranı' 'Set-LockScreenImage $Value' -Value $s.Tag })
        $row.Children.Add($b1) | Out-Null; $row.Children.Add($b2) | Out-Null
        $sp.Children.Add($row) | Out-Null
        $card.Child = $sp
        $grid.Children.Add($card) | Out-Null
    }
    $UI.PageHost.Children.Add($grid) | Out-Null

    $own = New-Button 'Kendi resmimi seç...'; $own.HorizontalAlignment = 'Left'
    $own.Add_Click({
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'Resimler|*.jpg;*.jpeg;*.png;*.bmp'
        if ($dlg.ShowDialog()) {
            $r = [System.Windows.MessageBox]::Show((L 'Masaüstü için Evet, kilit ekranı için Hayır.'), 'ExodusOS Toolbox', 'YesNoCancel', 'Question')
            if ($r -eq 'Yes') { Start-ExodusTask 'Masaüstü arka planı' 'Set-DesktopWallpaper $Value' -Value $dlg.FileName }
            elseif ($r -eq 'No') { Start-ExodusTask 'Kilit ekranı' 'Set-LockScreenImage $Value' -Value $dlg.FileName }
        }
    })
    $UI.PageHost.Children.Add($own) | Out-Null

    $UI.PageHost.Children.Add((New-Section 'Tema')) | Out-Null
    $themeItems = @(
        @{ Section = 'Tema'; Kind = 'toggle'; Title = 'Koyu mod'; Desc = 'Windows ve uygulamalar koyu renkte.'
           Get = { (Get-Reg $Pers 'AppsUseLightTheme' 1) -eq 0 }
           On  = { Set-Reg $Pers 'AppsUseLightTheme' 0; Set-Reg $Pers 'SystemUsesLightTheme' 0 }
           Off = { Set-Reg $Pers 'AppsUseLightTheme' 1; Set-Reg $Pers 'SystemUsesLightTheme' 1 } }
        @{ Section = 'Tema'; Kind = 'toggle'; Title = 'Saydamlık efektleri'; Desc = 'Başlat ve görev çubuğunda buzlu cam görünümü.'
           Get = { (Get-Reg $Pers 'EnableTransparency' 1) -eq 1 }
           On  = { Set-Reg $Pers 'EnableTransparency' 1 }
           Off = { Set-Reg $Pers 'EnableTransparency' 0 } }
        @{ Section = 'Tema'; Kind = 'toggle'; Title = 'Görev çubuğunda vurgu rengi'; Desc = 'Başlat ve görev çubuğu ExodusOS moru tonunda.'
           Get = { (Get-Reg $Pers 'ColorPrevalence' 0) -eq 1 }
           On  = { Set-Reg $Pers 'ColorPrevalence' 1 }
           Off = { Set-Reg $Pers 'ColorPrevalence' 0 } }
        @{ Section = 'Tema'; Kind = 'button'; Label = 'Aç'; Title = 'Windows temaları'
           Desc = 'ExodusOS temaları (her duvar kağıdı ve slayt gösterisi) Ayarlar > Kişiselleştirme > Temalar''da.'
           Run = { Start-Process 'ms-settings:themes' } })
    foreach ($it in $themeItems) { $UI.PageHost.Children.Add((New-ItemCard $it { Show-Look })) | Out-Null }
}

function Show-Update {
    Set-Page 'Güncelleme' 'ExodusOS araçları (Toolbox, Memory ve ayarları) GitHub''dan imzalı paketlerle güncellenir. Windows''un kendi güncellemeleri Windows Update''ten gelir.'
    $u = Get-UpdateInfo
    if (-not (Test-UpdateChannel)) {
        $on = New-Button 'Aç' -Primary
        $on.Add_Click({ Start-ExodusTask 'Güncelleme kanalı açılıyor' 'Set-UpdateChannel $true; Write-Log "✓ Tamam."' -OnDone { Show-Update } })
        $UI.PageHost.Children.Add((New-Card 'Güncellemeler kapalı' 'ExodusOS güncellemeleri denetlenmiyor.' $on)) | Out-Null
        return
    }
    $last = if ($u.LastCheck) { ([datetime]$u.LastCheck).ToString('dd.MM.yyyy HH:mm') } else { L 'henüz yok' }
    if ($u.Applying) {
        $UI.PageHost.Children.Add((New-Card ((L 'ExodusOS {0} kuruluyor...') -f $u.Applying) 'Toolbox birazdan yeniden açılacak.' $null)) | Out-Null
    } elseif ($u.Available) {
        $go = New-Button 'Şimdi güncelle' -Primary
        $go.Add_Click({
            if (-not (Confirm-Action 'Toolbox kapanacak, güncelleme kurulacak ve Toolbox yeniden açılacak (yarım dakika kadar). Devam edilsin mi?')) { return }
            Start-ScheduledTask -TaskPath '\ExodusOS\' -TaskName 'UpdateApply'
            $flag = Join-Path $env:LOCALAPPDATA 'ExodusOS\toolbox-page.txt'
            $cmd = "Start-Sleep 3; while ((Get-ScheduledTask -TaskPath '\ExodusOS\' -TaskName UpdateApply).State -eq 'Running') { Start-Sleep 1 }; " +
                   "New-Item -ItemType Directory (Split-Path '$flag') -Force | Out-Null; Set-Content '$flag' 'update'; Start-Process '$Root\ExodusToolbox.exe'"
            Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', $cmd
            $Sync.Busy = $false; $Window.Close()
        })
        $UI.PageHost.Children.Add((New-Card ((L 'ExodusOS {0} hazır') -f $u.Available) ((L 'Kurulu sürüm: {0} · Son denetim: {1}') -f $u.Installed, $last) $go)) | Out-Null
    } else {
        $chk = New-Button 'Şimdi denetle'
        $chk.Add_Click({
            Start-ExodusTask 'Güncellemeler denetleniyor' @'
Start-ScheduledTask -TaskPath '\ExodusOS\' -TaskName 'UpdateCheck'; Start-Sleep 2
for ($i = 0; $i -lt 120 -and (Get-ScheduledTask -TaskPath '\ExodusOS\' -TaskName 'UpdateCheck').State -eq 'Running'; $i++) { Start-Sleep 1 }
$u = Get-UpdateInfo
if ($u.LastError) { Write-Log ('✗ ' + $u.LastError) } elseif ($u.Available) { Write-Log ((L '✓ ExodusOS {0} hazır.') -f $u.Available) } else { Write-Log '✓ ExodusOS güncel.' }
'@ -OnDone { Show-Update }
        })
        $UI.PageHost.Children.Add((New-Card 'ExodusOS güncel' ((L 'Kurulu sürüm: {0} · Son denetim: {1}') -f $u.Installed, $last) $chk)) | Out-Null
    }
    if ($u.LastError) { $UI.PageHost.Children.Add((New-Card 'Son sorun' $u.LastError $null)) | Out-Null }
    if ($u.Notes) {
        $UI.PageHost.Children.Add((New-Section 'Yenilikler')) | Out-Null
        $nb = New-Object Windows.Controls.Border; $nb.Background = $C.Raised; $nb.CornerRadius = 10; $nb.Padding = '18,14'; $nb.Margin = '0,0,0,8'
        $nt = New-Object Windows.Controls.TextBlock; $nt.Text = ($u.Notes -replace '(?m)^#+\s*', ''); $nt.TextWrapping = 'Wrap'; $nt.Foreground = $C.Silver; $nt.FontSize = 13
        $nb.Child = $nt; $UI.PageHost.Children.Add($nb) | Out-Null
    }
    $UI.PageHost.Children.Add((New-Section 'Ayarlar')) | Out-Null
    $sw = New-Object Windows.Controls.CheckBox; $sw.Style = $Window.FindResource('Switch'); $sw.IsChecked = $u.Auto
    $sw.Add_Click({ param($s) try { Set-UpdateAuto ([bool]$s.IsChecked); Write-Log ('Otomatik güncelleme: ' + $(if ($s.IsChecked) { L 'Açık' } else { L 'Kapalı' })) } catch { Write-Log "✗ Hata: $($_.Exception.Message)" } })
    $UI.PageHost.Children.Add((New-Card 'Güncellemeleri otomatik kur' 'Yeni sürüm gelince arka planda kurulur ve bildirim gösterilir. Toolbox açıkken kurulmaz; bir sorun çıkarsa eski sürüm kendiliğinden geri yüklenir.' $sw)) | Out-Null
    $lg = New-Button 'Aç'; $lg.Add_Click({ $f = Join-Path $env:ProgramData 'ExodusOS\update.log'; if (Test-Path $f) { Start-Process notepad.exe $f } })
    $UI.PageHost.Children.Add((New-Card 'Güncelleme günlüğü' 'Denetim ve kurulum kayıtları.' $lg)) | Out-Null
}

function Show-About {
    Set-Page 'Hakkında' ''
    $UI.PageHost.Children.Add((New-Card "ExodusOS Toolbox $Version" "ExodusOS 11 $Mode için yardımcı araç. Tüm işlemler Windows'un kendi araçlarıyla (kayıt defteri, servisler, DISM, winget) yapılır ve geri alınabilir." $null)) | Out-Null
    $logBtn = New-Button 'Aç'; $logBtn.Add_Click({ if (Test-Path $ExodusLogFile) { Start-Process notepad.exe $ExodusLogFile } })
    $UI.PageHost.Children.Add((New-Card 'Günlük dosyası' $ExodusLogFile $logBtn)) | Out-Null
    $kurLog = New-Button 'Aç'; $kurLog.Add_Click({ $f = 'C:\Windows\Setup\Scripts\lite.log'; if (Test-Path $f) { Start-Process notepad.exe $f } })
    $UI.PageHost.Children.Add((New-Card 'Kurulum günlüğü' 'ExodusOS kurulumu sırasında yapılan temizliğin kaydı.' $kurLog)) | Out-Null
    $UI.PageHost.Children.Add((New-Card 'Lisans' 'ExodusOS kişisel kullanım için resmi Windows 11 kurulumundan üretilir. Windows lisansınız geçerliliğini korur; değiştirilmiş kurulum dosyalarını başkalarıyla paylaşmayın.' $null)) | Out-Null
}

# ------------------------------------------------------------------ Gezinme
$pages = @{
    NavHome = { Show-Home }; NavApps = { Show-Apps }; NavComp = { Show-Components }
    NavTweaks = { Show-Tweaks }; NavLook = { Show-Look }; NavMaint = { Show-Maintenance }; NavUpdate = { Show-Update }; NavAbout = { Show-About }
}
foreach ($k in $pages.Keys) {
    $UI[$k].Tag = $UI[$k].Tag   # simge Tag'de kalır
    $page = $pages[$k]
    $UI[$k].Add_Checked({ try { & $page } catch { Write-Log "Sayfa hatası: $($_.Exception.Message)" } }.GetNewClosure())
}

$UI.LogToggle.Add_Click({
    if ($UI.Log.Visibility -eq 'Visible') { $UI.Log.Visibility = 'Collapsed'; $UI.LogToggle.Content = L 'Günlüğü göster' }
    else { $UI.Log.Visibility = 'Visible'; $UI.LogToggle.Content = L 'Günlüğü gizle' }
})
$UI.RebootBtn.Add_Click({
    if (Confirm-Action 'Bilgisayar şimdi yeniden başlatılsın mı? Açık işlerinizi kaydedin.') { Restart-Computer -Force }
})
$Window.Add_Closing({
    param($s, $e)
    if ($Sync.Busy -and -not (Confirm-Action 'Bir işlem hâlâ sürüyor. Yine de kapatılsın mı?')) { $e.Cancel = $true }
})

# exodusos:update (bildirim) ya da güncelleme sonrası yeniden açılış: istenen sayfayı aç
$PageFlag = Join-Path $env:LOCALAPPDATA 'ExodusOS\toolbox-page.txt'
function Open-RequestedPage {
    if (-not (Test-Path $PageFlag)) { return }
    $pg = (Get-Content $PageFlag -First 1 -ErrorAction SilentlyContinue); Remove-Item $PageFlag -Force -ErrorAction SilentlyContinue
    if ($pg -eq 'update') { if ($UI.NavUpdate.IsChecked) { Show-Update } else { $UI.NavUpdate.IsChecked = $true } }
}
$Global:PageReady = $false
$Window.Add_Activated({ if ($Global:PageReady) { Open-RequestedPage } })

Write-Log "ExodusOS Toolbox $Version açıldı ($Mode, derleme $OsBuild)."
# Pencere önce görünür, ana sayfa hemen ardından dolar (algılanan açılış ~1 sn daha hızlı)
[void]$Window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [action]{
    if (Test-Path $PageFlag) { Open-RequestedPage } else { Show-Home }
    $Global:PageReady = $true; $StartMarks.Add("anasayfa=$($StartWatch.ElapsedMilliseconds)")
    try {
        $proc = ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalMilliseconds
        Add-Content -Path (Join-Path (Split-Path $ExodusLogFile) 'toolbox-startup.log') -Encoding UTF8 -Value (
            "[{0}] süreç {1:N0} ms | {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $proc, ($StartMarks -join ' '))
    } catch {}
})
# Açılış süresi (hız ölçümü için ayrı dosyaya; günlüğü kirletmez)
$Window.Add_ContentRendered({ $StartMarks.Add("görünür=$($StartWatch.ElapsedMilliseconds)") })
[void]$Window.ShowDialog()
