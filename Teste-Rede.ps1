<#
.SYNOPSIS
    Diagnóstico de rede em camadas: placa, IP, gateway, internet, DNS e HTTPS.
    Apenas diagnostica, não altera nenhuma configuração.
.EXAMPLE
    .\Test-Rede.ps1
    .\Test-Rede.ps1 -SiteTeste "www.google.com"
#>
[CmdletBinding()]
param(
    [string]$SiteTeste  = 'www.microsoft.com',
    [string]$IpExterno  = '8.8.8.8',
    [string]$PastaSaida = (Join-Path $PSScriptRoot '..\relatorios')
)

if (-not (Test-Path $PastaSaida)) {
    New-Item -ItemType Directory -Path $PastaSaida | Out-Null
}

$computador = $env:COMPUTERNAME
$data       = Get-Date -Format 'yyyy-MM-dd_HHmm'
$resultados = New-Object System.Collections.Generic.List[object]

# Registra o resultado de um teste e mostra na tela (verde = OK, vermelho = FALHA)
function Add-Resultado {
    param([string]$Teste, [bool]$Ok, [string]$Detalhe)

    $status = if ($Ok) { 'OK' } else { 'FALHA' }
    $resultados.Add([PSCustomObject]@{
        Computador = $computador
        Teste      = $Teste
        Resultado  = $status
        Detalhe    = $Detalhe
    })
    $cor = if ($Ok) { 'Green' } else { 'Red' }
    Write-Host ("[{0,-5}] {1,-20} {2}" -f $status, $Teste, $Detalhe) -ForegroundColor $cor
}

Write-Host "`nDiagnóstico de rede - $computador`n" -ForegroundColor Cyan

# --- 1. Placa de rede ativa (prefere a que tem gateway) ---
$config = Get-NetIPConfiguration |
    Where-Object { $_.NetAdapter.Status -eq 'Up' -and $_.IPv4Address } |
    Sort-Object { -not $_.IPv4DefaultGateway } |
    Select-Object -First 1

if (-not $config) {
    Add-Resultado 'Placa de rede' $false 'Nenhuma placa conectada'
}
else {
    Add-Resultado 'Placa de rede' $true "$($config.InterfaceAlias) ($($config.NetAdapter.LinkSpeed))"

    # --- 2. Endereço IP (169.254.x.x = APIPA, o DHCP não respondeu) ---
    $ip   = $config.IPv4Address.IPAddress | Select-Object -First 1
    $ipOk = $ip -notlike '169.254.*'
    $ipDetalhe = if ($ipOk) { $ip } else { "$ip (APIPA: DHCP não respondeu)" }
    Add-Resultado 'Endereço IP' $ipOk $ipDetalhe

    # --- 3. Gateway ---
    $gateway = $config.IPv4DefaultGateway.NextHop | Select-Object -First 1
    if ($gateway) {
        $gwOk = Test-Connection -ComputerName $gateway -Count 2 -Quiet
        Add-Resultado 'Gateway' $gwOk $gateway
    }
    else {
        Add-Resultado 'Gateway' $false 'Sem gateway configurado'
    }
}

# --- 4. Internet (ping em IP externo, sem depender de DNS) ---
$netOk = Test-Connection -ComputerName $IpExterno -Count 2 -Quiet
Add-Resultado 'Internet (ping)' $netOk $IpExterno

# --- 5. DNS ---
$dns = ''
if ($config) {
    $dns = ($config.DNSServer | Where-Object AddressFamily -eq 2).ServerAddresses -join ', '
}
try {
    $registro = Resolve-DnsName -Name $SiteTeste -Type A -ErrorAction Stop |
        Where-Object { $_.IPAddress } | Select-Object -First 1
    Add-Resultado 'DNS' $true "$SiteTeste -> $($registro.IPAddress) (DNS: $dns)"
}
catch {
    Add-Resultado 'DNS' $false "Não resolveu $SiteTeste (DNS: $dns)"
}

# --- 6. HTTPS (porta 443) ---
$httpsOk = Test-NetConnection -ComputerName $SiteTeste -Port 443 `
    -InformationLevel Quiet -WarningAction SilentlyContinue
Add-Resultado 'HTTPS (porta 443)' $httpsOk $SiteTeste

# --- Conclusão: o primeiro teste que falhou indica a camada do problema ---
$falhas = @($resultados | Where-Object Resultado -eq 'FALHA').Teste

$conclusao = switch ($true) {
    { $falhas.Count -eq 0 } {
        'Rede OK: todos os testes passaram.'; break }
    { $falhas -contains 'Placa de rede' } {
        'Sem conexão: verifique cabo, Wi-Fi ou driver da placa de rede.'; break }
    { $falhas -contains 'Endereço IP' } {
        'DHCP não entregou IP: tente "ipconfig /release" e "ipconfig /renew". Se persistir, escalar (servidor DHCP).'; break }
    { ($falhas -notcontains 'DNS') -and ($falhas -notcontains 'HTTPS (porta 443)') } {
        'Navegação OK. As falhas de ping indicam apenas ICMP bloqueado (comum em redes corporativas).'; break }
    { $falhas -contains 'Gateway' } {
        'Problema na rede local: verificar roteador/switch ou o ponto de rede.'; break }
    { $falhas -contains 'Internet (ping)' } {
        'Rede local OK, mas sem saída para a internet: verificar link/provedor.'; break }
    { $falhas -contains 'DNS' } {
        'Internet OK, mas o DNS falhou: tente "ipconfig /flushdns" e verifique os servidores DNS.'; break }
    default {
        'Internet e DNS OK, mas HTTPS bloqueado: verificar firewall, proxy ou antivírus.' }
}

Write-Host "`nConclusão: $conclusao" -ForegroundColor Yellow

# --- Exportar ---
$arquivo = Join-Path $PastaSaida "rede_${computador}_$data.csv"
$resultados | Export-Csv $arquivo -NoTypeInformation -Encoding UTF8 -Delimiter ';'
Write-Host "Relatório salvo em: $arquivo`n"