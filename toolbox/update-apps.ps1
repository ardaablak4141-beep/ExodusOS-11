# ExodusOS: Toolbox kataloğundaki kurulu uygulamaları sessizce günceller (\ExodusOS\AppUpdate görevi çalıştırır).
# Tam ekran oyun/sunum varsa ertelenir; sonuçlar Toolbox günlüğüne yazılır.
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
. "$root\lib.ps1"
. "$root\catalog.ps1"
$list = @($Global:Apps.Values | ForEach-Object { $_ } | ForEach-Object { @{ Id = $_.Id; Name = $_.Name } })
Update-CatalogApps -Apps $list -Auto
