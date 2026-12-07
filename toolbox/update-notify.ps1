# ExodusOS güncelleme bildirimi (oturumdaki kullanıcı olarak, yetkisiz çalışır: \ExodusOS\UpdateNotify).
# Güncelleyicinin (SYSTEM) yazdığı durumu okur; her sürüm ve sonuç için bir kez Windows bildirimi gösterir.
# Bildirime tıklamak Toolbox'ı Güncelleme sayfasında açar (exodusos:update).
$ErrorActionPreference = 'SilentlyContinue'
$st = Get-ItemProperty 'HKLM:\SOFTWARE\ExodusOS\Update'
if (-not $st) { return }
$me = 'HKCU:\Software\ExodusOS\Update'
if (-not (Test-Path $me)) { New-Item $me -Force | Out-Null }
$seen = Get-ItemProperty $me
$en = -not ((Get-UICulture).Name -like 'tr*')
function T($tr, $e) { if ($en) { $e } else { $tr } }

$title = $null; $body = ''; $key = $null; $val = $null
if ($st.Result -and $st.Result -ne $seen.Result) {
    $ok, $ver = $st.Result -split ':', 2
    if ($ok -eq 'ok') { $title = T "ExodusOS $ver kuruldu" "ExodusOS $ver installed"; $body = T 'Yenilikleri görmek için tıklayın.' 'Click to see what''s new.' }
    else { $title = T 'ExodusOS güncellemesi kurulamadı' 'ExodusOS update failed'; $body = T 'Eski sürüm geri yüklendi; bilgisayarınız etkilenmedi.' 'The previous version was restored; your PC is not affected.' }
    $key = 'Result'; $val = $st.Result
} elseif ($st.Available -and $st.Available -ne $seen.Available -and -not $st.Applying) {
    $title = T "ExodusOS güncellemesi mevcut ($($st.Available))" "ExodusOS update available ($($st.Available))"
    $body = ([string]$st.Notes -split "`n" | Where-Object { $_.Trim() -and $_ -notmatch '^#' } | Select-Object -First 1) -replace '^[-*]\s*', ''
    $key = 'Available'; $val = $st.Available
}
if (-not $title) { return }

$esc = { param($s) [Security.SecurityElement]::Escape([string]$s) }
$btn = T 'Ayrıntılar' 'Details'
$xml = @"
<toast launch="exodusos:update" activationType="protocol">
  <visual><binding template="ToastGeneric"><text>$(& $esc $title)</text><text>$(& $esc $body)</text></binding></visual>
  <actions><action content="$(& $esc $btn)" activationType="protocol" arguments="exodusos:update"/></actions>
</toast>
"@
try {
    [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
    $d = New-Object Windows.Data.Xml.Dom.XmlDocument; $d.LoadXml($xml)
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('ExodusOS.Toolbox').Show([Windows.UI.Notifications.ToastNotification]::new($d))
    Set-ItemProperty $me -Name $key -Value $val
} catch {}
