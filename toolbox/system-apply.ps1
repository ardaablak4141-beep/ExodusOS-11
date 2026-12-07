# ExodusOS güncellemesi: Toolbox dışındaki sistem dosyalarını yerleştirir (updater.ps1, TrustedInstaller yetkisiyle çalıştırır;
# C:\Windows altındaki korumalı klasörlere ancak böyle yazılabilir).
#   -Stage <paket\System> -Backup <klasör>  : her dosyanın eskisini yedekler, yenisini koyar; yeni eklenenleri listeler
#   -Restore -Backup <klasör>               : yedekleri geri koyar, sonradan eklenenleri siler
param([string]$Stage, [string]$Backup, [switch]$Restore)
$ErrorActionPreference = 'Stop'
$root = $env:SystemDrive + '\'
$newList = Join-Path $Backup 'eklenen.txt'
try {
    if ($Restore) {
        if (Test-Path "$Backup\files") {
            foreach ($f in Get-ChildItem "$Backup\files" -Recurse -File) {
                $rel = $f.FullName.Substring("$Backup\files\".Length)
                Copy-Item $f.FullName (Join-Path $root $rel) -Force
            }
        }
        if (Test-Path $newList) { Get-Content $newList | Where-Object { $_ } | ForEach-Object { Remove-Item (Join-Path $root $_) -Force -ErrorAction SilentlyContinue } }
        exit 0
    }
    Remove-Item $Backup -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory "$Backup\files" -Force | Out-Null
    Set-Content $newList '' -Encoding UTF8
    foreach ($f in Get-ChildItem $Stage -Recurse -File) {
        $rel = $f.FullName.Substring($Stage.TrimEnd('\').Length + 1)
        $dst = Join-Path $root $rel
        if (Test-Path $dst) {
            if ((Get-FileHash $dst).Hash -eq (Get-FileHash $f.FullName).Hash) { continue }   # değişmemiş
            $b = Join-Path "$Backup\files" $rel; New-Item -ItemType Directory (Split-Path $b) -Force | Out-Null
            Copy-Item $dst $b -Force
        } else {
            New-Item -ItemType Directory (Split-Path $dst) -Force | Out-Null
            Add-Content $newList $rel -Encoding UTF8
        }
        Copy-Item $f.FullName $dst -Force
        Add-Content (Join-Path $Backup 'degisen.txt') $rel -Encoding UTF8
    }
    exit 0
} catch {
    Set-Content (Join-Path $Backup 'hata.txt') "$_" -Encoding UTF8
    exit 1
}
