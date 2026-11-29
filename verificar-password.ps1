# Verificar se uma password apareceu em fugas de dados (Have I Been Pwned, gratis)
# A password NUNCA sai do teu computador: so vao os 5 primeiros caracteres do hash SHA-1.
# Uso: powershell -ExecutionPolicy Bypass -File verificar-password.ps1
#      powershell -ExecutionPolicy Bypass -File verificar-password.ps1 -Ficheiro exportacao.csv   (coluna "password"; mostra so o nome do site)
param([string]$Ficheiro, [string]$Teste)

function Verificar([string]$pw) {
  $sha = [System.Security.Cryptography.SHA1]::Create()
  $h = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($pw)) | ForEach-Object { $_.ToString('X2') })
  $pre = $h.Substring(0, 5); $suf = $h.Substring(5)
  $r = Invoke-RestMethod -Uri "https://api.pwnedpasswords.com/range/$pre" -Headers @{ 'Add-Padding' = 'true' } -UseBasicParsing
  foreach ($l in ($r -split "`r?`n")) { $p = $l.Split(':'); if ($p[0] -eq $suf -and [int]$p[1] -gt 0) { return [int]$p[1] } }
  return 0
}

if ($Ficheiro) {
  $linhas = Import-Csv $Ficheiro; $m = 0
  foreach ($x in $linhas) {
    if (-not $x.password) { continue }
    $n = Verificar $x.password
    if ($n -gt 0) { $m++; Write-Host ("⚠ {0} ({1}): apareceu {2:N0} vezes em fugas. Muda-a." -f $x.name, $x.username, $n) -ForegroundColor Red }
  }
  Write-Host ("Verificadas {0} passwords, {1} em fugas." -f $linhas.Count, $m)
  Write-Host "Apaga agora o ficheiro exportado (e esvazia a reciclagem)." -ForegroundColor Yellow
} else {
  if ($Teste) { $pw = $Teste } else {
    $s = Read-Host 'Password a verificar (nao aparece no ecra)' -AsSecureString
    $pw = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
  }
  $n = Verificar $pw
  if ($n -gt 0) { Write-Host ("⚠ Esta password apareceu {0:N0} vezes em fugas. Muda-a ja, em todos os sites onde a usas." -f $n) -ForegroundColor Red }
  else { Write-Host "✓ Nao aparece nas fugas conhecidas. Mesmo assim, usa uma diferente em cada site." -ForegroundColor Green }
}
