<#
  VPN automática no Wi-Fi público (Desburla, 29 nov 2026)
  Feito com o Claude Code. Corre no teu computador e não envia nada para lado nenhum.

  O que faz, sempre que te ligas a um Wi-Fi:
    1. vê se a rede é ABERTA (sem palavra-passe);
    2. vê se há por perto OUTRA rede com o MESMO NOME mas com outra segurança (sinal de "Wi-Fi gémeo" falso);
    3. se for o caso (e a rede não estiver na tua lista de confiança), liga a tua VPN e mostra um aviso.

  Antes de usar:
    - Muda $RedesDeConfianca para os nomes das tuas redes (casa, trabalho).
    - Muda $NomeDaVPN para o nome da ligação VPN do Windows (Definições > Rede e Internet > VPN).
      Se usas a app da tua VPN em vez de uma ligação do Windows, põe o caminho da app em $AppDaVPN.
  Testar sem mudar nada:   powershell -ExecutionPolicy Bypass -File vpn-automatica.ps1 -Teste
  Simular rede aberta:     ... -Teste -SimularAberta
  Simular Wi-Fi gémeo:     ... -Teste -SimularGemeo
#>
param(
  [switch]$Teste,          # não liga a VPN, só diz o que faria
  [switch]$SimularAberta,  # finge que a rede atual é aberta
  [switch]$SimularGemeo    # finge que há uma rede com o mesmo nome e outra segurança
)

$RedesDeConfianca = @('Casa', 'Trabalho')   # <- muda para as tuas redes
$NomeDaVPN        = 'MinhaVPN'              # <- nome da ligação VPN do Windows
$AppDaVPN         = ''                      # <- ou o caminho da app da VPN (ex.: 'C:\Program Files\...\app.exe')

function Ler-WifiAtual {
  $txt = (netsh wlan show interfaces) -join "`n"
  $ssid = if ($txt -match '(?m)^\s*SSID\s*:\s*(.+)$') { $Matches[1].Trim() } else { $null }
  $aut  = if ($txt -match '(?m)^\s*(Authentication|Autentica[^:]*)\s*:\s*(.+)$') { $Matches[2].Trim() } else { $null }
  [pscustomobject]@{ SSID = $ssid; Autenticacao = $aut }
}

function Ler-RedesPerto {
  # devolve uma lista de {SSID, Autenticacao} das redes que o PC está a ver
  $linhas = netsh wlan show networks mode=bssid
  $redes = @(); $atual = $null
  foreach ($l in $linhas) {
    if ($l -match '^\s*SSID\s+\d+\s*:\s*(.*)$') { $atual = [pscustomobject]@{ SSID = $Matches[1].Trim(); Autenticacao = '' }; $redes += $atual }
    elseif ($atual -and $l -match '^\s*(Authentication|Autentica[^:]*)\s*:\s*(.+)$') { $atual.Autenticacao = $Matches[2].Trim() }
  }
  $redes
}

function Aviso($titulo, $texto) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $n = New-Object System.Windows.Forms.NotifyIcon
  $n.Icon = [System.Drawing.SystemIcons]::Shield
  $n.BalloonTipTitle = $titulo; $n.BalloonTipText = $texto; $n.Visible = $true
  $n.ShowBalloonTip(8000); Start-Sleep -Seconds 8; $n.Dispose()
}

$wifi = Ler-WifiAtual
if (-not $wifi.SSID) { Write-Output 'Sem Wi-Fi ligado. Nada a fazer.'; exit 0 }
if ($SimularAberta) { $wifi.Autenticacao = 'Open' }
$aberta = $wifi.Autenticacao -match '^(Open|Aberta|Abrir)'

$perto = @(Ler-RedesPerto)
if ($SimularGemeo) { $perto += [pscustomobject]@{ SSID = $wifi.SSID; Autenticacao = $(if ($aberta) { 'WPA2-Personal' } else { 'Open' }) } }
$mesmoNome = @($perto | Where-Object { $_.SSID -eq $wifi.SSID })
$gemeo = (@($mesmoNome | Select-Object -ExpandProperty Autenticacao -Unique).Count -gt 1)

$deConfianca = $RedesDeConfianca -contains $wifi.SSID
Write-Output ("Rede: {0} · segurança: {1} · aberta: {2} · gémeo por perto: {3} · de confiança: {4}" -f $wifi.SSID, $wifi.Autenticacao, $aberta, $gemeo, $deConfianca)

if ($deConfianca -and -not $gemeo) { Write-Output 'Rede de confiança. Nada a fazer.'; exit 0 }
if (-not $aberta -and -not $gemeo) { Write-Output 'Rede protegida e sem gémeo por perto. Nada a fazer.'; exit 0 }

$motivo = if ($gemeo) { "Há duas redes '$($wifi.SSID)' com segurança diferente: pode ser um Wi-Fi falso." } else { "A rede '$($wifi.SSID)' é aberta (sem palavra-passe)." }
if ($Teste) { Write-Output "[TESTE] $motivo Ligaria a VPN '$NomeDaVPN' e mostraria um aviso."; exit 0 }

if ($AppDaVPN) { Start-Process $AppDaVPN } else { rasdial $NomeDaVPN | Out-Null }
Aviso 'Wi-Fi inseguro: VPN ligada' $motivo
Write-Output "VPN ligada. $motivo"
