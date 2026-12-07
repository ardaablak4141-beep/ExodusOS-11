# ExodusOS: güncellemeden sonra bileşen deposu temizliği (SYSTEM görevi \ExodusOS\ComponentCleanup çalıştırır).
# Windows eski bileşen sürümlerini ancak ~30 gün sonra siler; biz yeni bir güncelleme kurulup yeniden başlatıldıktan sonra,
# bilgisayar boştayken siliyoruz. /ResetBase YOK: kurulu güncellemeler yine kaldırılabilir.
$ErrorActionPreference = 'SilentlyContinue'
(Get-Process -Id $PID).PriorityClass = 'Idle'
$state = 'HKLM:\SOFTWARE\ExodusOS\ComponentCleanup'
$dir = "$env:ProgramData\ExodusOS"; New-Item -ItemType Directory -Path $dir -Force | Out-Null
$log = "$dir\component-cleanup.log"
function Log($t) { Add-Content -Path $log -Value ("[{0:yyyy-MM-dd HH:mm}] {1}" -f (Get-Date), $t) -Encoding UTF8 }

$cbs = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
# güncelleme yarımsa (yeniden başlatma bekliyor) ya da şu an bir kurulum sürüyorsa dokunma, sonra tekrar denenir
if ((Test-Path "$cbs\RebootPending") -or (Test-Path "$cbs\PackagesPending") -or
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) { Log 'atlandı: güncelleme yeniden başlatma bekliyor'; return }
if ($p = Get-Process TiWorker, DismHost -ErrorAction SilentlyContinue) { Log "atlandı: Windows bakım yapıyor ($(($p.Name | Select-Object -Unique) -join ','))"; return }

# "imza": Windows derlemesi + kurulu paket sayısı. Değişmediyse yeni güncelleme yok, temizlenecek bir şey yok.
$nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$sig = '{0}.{1}/{2}' -f $nt.CurrentBuild, $nt.UBR, @(Get-ChildItem "$cbs\Packages").Count
if ((Get-ItemProperty $state -ErrorAction SilentlyContinue).Signature -eq $sig) { return }

$before = (Get-PSDrive C).Used; $t = Get-Date
& "$env:windir\System32\Dism.exe" /Online /Cleanup-Image /StartComponentCleanup /Quiet /NoRestart
$code = $LASTEXITCODE
$freed = [Math]::Max(0, ($before - (Get-PSDrive C).Used) / 1GB)   # başka yazmalar yüzünden eksi çıkabilir
Log ("imza {0} | çıkış {1} | {2:N1} dk | kazanılan {3:N2} GB" -f $sig, $code, ((Get-Date) - $t).TotalMinutes, $freed)
if ($code -eq 0) {
    # temizlik paket sayısını değiştirir: imzayı temizlikten SONRA oku
    $sig = '{0}.{1}/{2}' -f $nt.CurrentBuild, $nt.UBR, @(Get-ChildItem "$cbs\Packages").Count
    New-Item -Path $state -Force | Out-Null
    Set-ItemProperty $state -Name Signature -Value $sig
    Set-ItemProperty $state -Name LastRun -Value (Get-Date -Format 's')
    Set-ItemProperty $state -Name LastFreedMB -Value ([int]($freed * 1024))
}
# günlük çok büyümesin
if ((Get-Item $log).Length -gt 64KB) { Get-Content $log -Tail 50 | Set-Content $log -Encoding UTF8 }
