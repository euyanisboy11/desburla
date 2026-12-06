# Encontrar subscricoes esquecidas num extrato do banco (ficheiro CSV exportado do homebanking).
# Tudo corre no teu PC: o extrato nao sai daqui.
# Uso: powershell -ExecutionPolicy Bypass -File ver-subscricoes.ps1 -Extrato "extrato.csv"
param([Parameter(Mandatory = $true)][string]$Extrato)
$linhas = Get-Content -LiteralPath $Extrato -Encoding UTF8
$sep = if (($linhas[0] -split ';').Count -gt ($linhas[0] -split ',').Count) { ';' } else { ',' }
$dados = $linhas | ConvertFrom-Csv -Delimiter $sep
$cab = $dados[0].PSObject.Properties.Name
function Col($padrao) { $cab | Where-Object { $_ -match $padrao } | Select-Object -First 1 }
$cData = Col 'data|date'; $cDesc = Col 'descri|movimento|description|detalhe'; $cVal = Col 'montante|valor|amount|d.bito|debit'
if (-not ($cData -and $cDesc -and $cVal)) { Write-Host "Nao reconheci as colunas: $($cab -join ', ')" -ForegroundColor Yellow; exit 1 }
function Num($s) { $s = "$s".Trim() -replace '[^\d,.\-]', ''; if ($s -match ',\d{1,2}$') { $s = $s -replace '\.', '' -replace ',', '.' }; [double]::Parse(($s -replace ',', ''), [Globalization.CultureInfo]::InvariantCulture) }
function Limpa($d) { ("$d".ToUpper() -replace '\d{2,}', '' -replace '[^A-Z ]', ' ' -replace '\s+', ' ').Trim() }
$mov = foreach ($r in $dados) {
  try { $v = [math]::Abs((Num $r.$cVal)) } catch { continue }
  if ($v -le 0) { continue }
  $d = $null; foreach ($f in 'dd-MM-yyyy', 'dd/MM/yyyy', 'yyyy-MM-dd', 'dd.MM.yyyy') { try { $d = [datetime]::ParseExact("$($r.$cData)".Trim(), $f, $null); break } catch {} }
  if (-not $d) { continue }
  [pscustomobject]@{ Data = $d; Nome = (Limpa $r.$cDesc); Valor = [math]::Round($v, 2) }
}
$subs = $mov | Group-Object Nome, Valor | Where-Object {
  $meses = ($_.Group | ForEach-Object { $_.Data.ToString('yyyy-MM') } | Sort-Object -Unique).Count
  $_.Count -ge 2 -and $meses -ge 2 -and $meses -eq $_.Count
} | ForEach-Object {
  $g = $_.Group | Sort-Object Data
  [pscustomobject]@{ Servico = $g[0].Nome; Mensal = $g[0].Valor; Vezes = $g.Count; Ultima = $g[-1].Data.ToString('dd/MM'); Ano = [math]::Round($g[0].Valor * 12, 2) }
} | Sort-Object Ano -Descending
if (-not $subs) { Write-Host "[OK] Nao encontrei cobrancas repetidas todos os meses." -ForegroundColor Green; exit }
Write-Host "Cobrancas que se repetem todos os meses:" -ForegroundColor Cyan
$subs | Format-Table Servico, @{n='EUR/mes';e={$_.Mensal}}, Vezes, @{n='Ultima';e={$_.Ultima}}, @{n='EUR/ano';e={$_.Ano}} -AutoSize | Out-String | Write-Host
$tot = ($subs | Measure-Object Ano -Sum).Sum
Write-Host ("[!] Total: {0:N2} EUR por ano em {1} subscricoes. Cancela as que ja nao usas." -f $tot, @($subs).Count) -ForegroundColor Yellow
