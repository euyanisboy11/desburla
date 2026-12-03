# Ver para onde vai um link (de um SMS, e-mail ou QR) SEM o abrir no browser.
# Segue os redirecionamentos um a um so com pedidos HEAD (nao descarrega a pagina nem corre nada dela)
# e diz o dominio final e os sinais de alerta.
# Uso: powershell -ExecutionPolicy Bypass -File ver-link.ps1 -Link "https://bit.ly/xxxx"
param([Parameter(Mandatory = $true)][string]$Link)
$atual = $Link.Trim(); if ($atual -notmatch '^https?://') { $atual = 'http://' + $atual }
$saltos = @($atual)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
for ($i = 0; $i -lt 10; $i++) {
  try {
    $req = [Net.HttpWebRequest]::Create($atual); $req.Method = 'HEAD'; $req.AllowAutoRedirect = $false; $req.Timeout = 10000
    $req.UserAgent = 'Mozilla/5.0'
    try { $resp = $req.GetResponse() } catch [Net.WebException] { $resp = $_.Exception.Response }
    if (-not $resp) { break }
    $cod = [int]$resp.StatusCode; $loc = $resp.Headers['Location']; $resp.Close()
    if ($cod -ge 300 -and $cod -lt 400 -and $loc) {
      if ($loc -notmatch '^https?://') { $loc = ([Uri]::new([Uri]$atual, $loc)).AbsoluteUri }
      $atual = $loc; $saltos += $atual
    } else { break }
  } catch { Write-Host "Nao consegui ligar a $atual" -ForegroundColor Yellow; break }
}
Write-Host "Caminho do link:" -ForegroundColor Cyan
for ($k = 0; $k -lt $saltos.Count; $k++) { Write-Host ("  {0}. {1}" -f ($k + 1), $saltos[$k]) }
$u = [Uri]$atual; $dom = $u.Host
Write-Host ("Destino final: {0}" -f $dom) -ForegroundColor White
$alertas = @()
if ($u.Scheme -ne 'https') { $alertas += 'nao usa https' }
if ($dom -match '^xn--|\.xn--') { $alertas += 'dominio com letras disfarcadas (punycode)' }
if ($dom -match '^\d{1,3}(\.\d{1,3}){3}$') { $alertas += 'endereco IP em vez de nome' }
if ($saltos.Count -gt 3) { $alertas += ('{0} redirecionamentos' -f ($saltos.Count - 1)) }
if ($dom -match '(cgd|millennium|novobanco|santander|bpi|ctt|mbway|multibanco|financas|seg-social|edp|galp)' -and $dom -notmatch '(^|\.)(cgd\.pt|millenniumbcp\.pt|novobanco\.pt|santander\.pt|bancobpi\.pt|ctt\.pt|mbway\.pt|portaldasfinancas\.gov\.pt|seg-social\.pt|edp\.pt|galp\.com)$') { $alertas += 'usa o nome de uma marca mas o dominio nao e o oficial' }
if ($alertas.Count) { Write-Host ("[!] Cuidado: " + ($alertas -join '; ')) -ForegroundColor Yellow }
else { Write-Host "[OK] Sem sinais obvios. Mesmo assim: nunca metas dados do banco a partir de um link." -ForegroundColor Green }
