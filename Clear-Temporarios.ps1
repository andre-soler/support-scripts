<#
.SYNOPSIS
    Limpa arquivos temporários e cache de navegadores e informa o espaço liberado.
.DESCRIPTION
    Apaga apenas arquivos com mais de N dias (padrão: 2) e ignora arquivos em uso.
    Use -WhatIf para simular sem apagar nada.
.EXAMPLE
    .\Clear-Temporarios.ps1 -WhatIf
    .\Clear-Temporarios.ps1
    .\Clear-Temporarios.ps1 -DiasMinimos 7 -IncluirLixeira
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [int]$DiasMinimos = 2,
    [switch]$IncluirLixeira,
    [string]$PastaSaida = (Join-Path $PSScriptRoot '..\relatorios')
)

if (-not (Test-Path $PastaSaida)) {
    New-Item -ItemType Directory -Path $PastaSaida -WhatIf:$false | Out-Null
}

$computador = $env:COMPUTERNAME
$data       = Get-Date -Format 'yyyy-MM-dd_HHmm'
$limite     = (Get-Date).AddDays(-$DiasMinimos)
$livreAntes = (Get-PSDrive C).Free

# Verifica se o PowerShell está rodando como administrador
$ehAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# Locais a limpar. Admin = $true -> só limpa se o PowerShell estiver como administrador
$locais = @(
    @{ Nome = 'Temp do usuário'; Caminho = $env:TEMP;                                                  Admin = $false }
    @{ Nome = 'Temp do Windows'; Caminho = "$env:windir\Temp";                                         Admin = $true  }
    @{ Nome = 'Cache do Edge';   Caminho = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"; Admin = $false }
    @{ Nome = 'Cache do Chrome'; Caminho = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache";  Admin = $false }
)

Write-Host "`nLimpeza de temporários - $computador (arquivos com mais de $DiasMinimos dias)`n" -ForegroundColor Cyan

$resultados = foreach ($local in $locais) {

    if (-not (Test-Path $local.Caminho)) { continue }

    if ($local.Admin -and -not $ehAdmin) {
        Write-Warning "$($local.Nome): requer PowerShell como administrador. Pulando."
        continue
    }

    $arquivos = @(Get-ChildItem -Path $local.Caminho -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt $limite })

    $tamanhoTotal = ($arquivos | Measure-Object -Property Length -Sum).Sum
    $apagados = 0; $emUso = 0; $liberado = 0

    # Uma confirmação por local (com -WhatIf, só mostra o que seria feito)
    if ($PSCmdlet.ShouldProcess("$($local.Nome) - $($arquivos.Count) arquivos", 'Apagar')) {
        foreach ($arq in $arquivos) {
            try {
                $tamanho = $arq.Length
                Remove-Item -LiteralPath $arq.FullName -Force -ErrorAction Stop
                $apagados++
                $liberado += $tamanho
            }
            catch {
                $emUso++   # arquivo em uso ou sem permissão: pula
            }
        }
    }

    [PSCustomObject]@{
        Computador    = $computador
        Local         = $local.Nome
        Encontrados   = $arquivos.Count
        EncontradosMB = [math]::Round($tamanhoTotal / 1MB, 1)
        Apagados      = $apagados
        EmUso         = $emUso
        LiberadoMB    = [math]::Round($liberado / 1MB, 1)
    }
}

# Lixeira (só se pedir com -IncluirLixeira)
if ($IncluirLixeira -and $PSCmdlet.ShouldProcess('Lixeira', 'Esvaziar')) {
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    Write-Host 'Lixeira esvaziada.'
}

# --- Resultado ---
$resultados | Format-Table Local, Encontrados, EncontradosMB, Apagados, EmUso, LiberadoMB -AutoSize

$livreDepois = (Get-PSDrive C).Free
$ganhoGB     = [math]::Round(($livreDepois - $livreAntes) / 1GB, 2)

if ($WhatIfPreference) {
    Write-Host 'Simulação (-WhatIf): nada foi apagado.' -ForegroundColor Yellow
}
else {
    Write-Host "Espaço livre no C: aumentou $ganhoGB GB." -ForegroundColor Green
    $arquivo = Join-Path $PastaSaida "limpeza_${computador}_$data.csv"
    $resultados | Export-Csv $arquivo -NoTypeInformation -Encoding UTF8 -Delimiter ';'
    Write-Host "Relatório salvo em: $arquivo`n"
}