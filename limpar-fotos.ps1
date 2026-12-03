# Limpar os dados escondidos (EXIF: GPS, modelo do telemovel, hora) das fotos antes de as enviar.
# Corre so no teu computador. Cria copias limpas numa pasta "limpas"; os originais ficam como estao.
# Uso: powershell -ExecutionPolicy Bypass -File limpar-fotos.ps1 -Pasta "C:\caminho\das\fotos"
param([Parameter(Mandatory = $true)][string]$Pasta)
Add-Type -AssemblyName System.Drawing
$saida = Join-Path $Pasta 'limpas'; New-Item -ItemType Directory -Force $saida | Out-Null
$fotos = Get-ChildItem $Pasta -File | Where-Object { $_.Extension -match '^\.(jpe?g|png)$' }
$n = 0; $comGps = 0
foreach ($f in $fotos) {
  $img = [System.Drawing.Image]::FromFile($f.FullName)
  if ($img.PropertyIdList -contains 2) { $comGps++; Write-Host ("⚠ {0}: tinha a localizacao (GPS)" -f $f.Name) -ForegroundColor Yellow }
  # copiar so os pixeis para uma imagem nova: os metadados ficam para tras
  $bmp = New-Object System.Drawing.Bitmap $img.Width, $img.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.DrawImage($img, 0, 0, $img.Width, $img.Height); $g.Dispose()
  $fmt = if ($f.Extension -match 'png') { [System.Drawing.Imaging.ImageFormat]::Png } else { [System.Drawing.Imaging.ImageFormat]::Jpeg }
  $bmp.Save((Join-Path $saida $f.Name), $fmt); $bmp.Dispose(); $img.Dispose(); $n++
}
Write-Host ("✓ {0} fotos limpas em {1} ({2} tinham GPS)." -f $n, $saida, $comGps) -ForegroundColor Green
