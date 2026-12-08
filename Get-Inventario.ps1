<#
.SYNOPSIS
    Coleta o inventário da máquina (sistema, hardware, discos e softwares) e exporta em CSV.
.EXAMPLE
    .\Get-Inventario.ps1
    .\Get-Inventario.ps1 -PastaSaida "C:\relatorios"
#>
[CmdletBinding()]
param(
    [string]$PastaSaida = (Join-Path $PSScriptRoot '..\relatorios')
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $PastaSaida)) {
    New-Item -ItemType Directory -Path $PastaSaida | Out-Null
}

$computador = $env:COMPUTERNAME
$data       = Get-Date -Format 'yyyy-MM-dd_HHmm'

Write-Host "Coletando inventário de $computador..." -ForegroundColor Cyan

# --- 1. Sistema e hardware ---
$os   = Get-CimInstance Win32_OperatingSystem
$cs   = Get-CimInstance Win32_ComputerSystem
$cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
$bios = Get-CimInstance Win32_BIOS

$resumo = [PSCustomObject]@{
    Computador         = $computador
    Usuario            = $env:USERNAME
    Fabricante         = $cs.Manufacturer
    Modelo             = $cs.Model
    NumeroSerie        = $bios.SerialNumber
    SistemaOperacional = $os.Caption
    Versao             = $os.Version
    Processador        = $cpu.Name.Trim()
    Nucleos            = $cpu.NumberOfCores
    MemoriaGB          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    UltimoBoot         = $os.LastBootUpTime
    TempoLigado        = ((Get-Date) - $os.LastBootUpTime).ToString('d\d\ h\h\ m\m')
}

# --- 2. Discos (DriveType 3 = disco local) ---
$discos = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    [PSCustomObject]@{
        Computador = $computador
        Unidade    = $_.DeviceID
        TamanhoGB  = [math]::Round($_.Size / 1GB, 1)
        LivreGB    = [math]::Round($_.FreeSpace / 1GB, 1)
        PercLivre  = [math]::Round(($_.FreeSpace / $_.Size) * 100, 1)
    }
}

# --- 3. Softwares instalados (lidos do registro) ---
$chaves = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

$softwares = Get-ItemProperty -Path $chaves -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -and -not $_.SystemComponent } |
    Select-Object @{n='Computador';     e={$computador}},
                  @{n='Nome';           e={$_.DisplayName}},
                  @{n='Versao';         e={$_.DisplayVersion}},
                  @{n='Fabricante';     e={$_.Publisher}},
                  @{n='DataInstalacao'; e={$_.InstallDate}} |
    Sort-Object Nome -Unique

# --- 4. Exportar ---
$base   = Join-Path $PastaSaida "inventario_${computador}_$data"
$params = @{ NoTypeInformation = $true; Encoding = 'UTF8'; Delimiter = ';' }

$resumo    | Export-Csv "$base-resumo.csv"    @params
$discos    | Export-Csv "$base-discos.csv"    @params
$softwares | Export-Csv "$base-softwares.csv" @params

Write-Host "Pronto! $($softwares.Count) softwares encontrados." -ForegroundColor Green
Write-Host "Relatórios salvos em: $(Resolve-Path $PastaSaida)"

# Alerta de disco quase cheio
$discos | Where-Object PercLivre -lt 15 | ForEach-Object {
    Write-Warning "Disco $($_.Unidade) com apenas $($_.PercLivre)% livre."
}