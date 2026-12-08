# Support Scripts – Automação de Suporte Técnico N1 com PowerShell

Scripts em PowerShell para automatizar tarefas repetitivas do dia a dia de um analista de suporte técnico (N1): inventário de máquina, diagnóstico de rede e limpeza de arquivos temporários.

> PowerShell scripts to automate common L1 IT support tasks: machine inventory, layered network troubleshooting and temp file cleanup.

## Scripts

| Script | O que faz | Quando usar | Status |
| --- | --- | --- | --- |
| `Get-Inventario.ps1` | Coleta sistema, hardware, discos e softwares instalados e exporta em CSV | Chamados de lentidão, controle de ativos, auditoria de softwares | ✅ |
| `Test-Rede.ps1` | Diagnóstico em camadas: placa, IP, gateway, internet, DNS e HTTPS, com conclusão automática | Chamados de "sem internet" ou "site não abre" | ✅ |
| `Clear-Temporarios.ps1` | Limpa temporários e cache de navegadores e mostra o espaço liberado | Disco cheio, lentidão | ✅ |
| `New-UsuarioAD.ps1` | Cria usuário padrão no Active Directory (OU, grupos, senha temporária) | Onboarding de funcionário | 🚧 Em desenvolvimento |
| `Reset-ContaAD.ps1` | Desbloqueia conta e reseta senha no AD | Chamados de senha e conta bloqueada | 🚧 Em desenvolvimento |

## Requisitos

- Windows 10/11
- Windows PowerShell 5.1 ou superior
- Scripts de AD: módulo `ActiveDirectory` (RSAT) e acesso a um controlador de domínio

## Como usar

```powershell
# Permitir a execução de scripts locais (uma vez, só para o seu usuário)
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

cd scripts

.\Get-Inventario.ps1
.\Test-Rede.ps1
.\Test-Rede.ps1 -SiteTeste "www.google.com"

.\Clear-Temporarios.ps1 -WhatIf     # simula, sem apagar nada
.\Clear-Temporarios.ps1             # limpa de verdade
```

Os relatórios são salvos em CSV na pasta `relatorios/`, com o nome do computador e a data.

## Boas práticas aplicadas

- **Segurança dos dados:** a pasta `relatorios/` está no `.gitignore`, porque contém número de série e softwares da máquina.
- **Simulação antes de apagar:** o script de limpeza suporta `-WhatIf` e `-Confirm`, só apaga arquivos com mais de N dias e pula arquivos em uso.
- **Diagnóstico sem alterações:** o script de rede só testa e sugere o próximo passo (`ipconfig /flushdns`, `/renew`, escalar), sem mudar configurações.
- **Leitura de softwares pelo registro:** evita a classe `Win32_Product`, que é lenta e pode disparar reparos de programas MSI.
- **Padrão Verbo-Substantivo** do PowerShell e ajuda embutida (`Get-Help .\Get-Inventario.ps1`).

## Prints

_Em breve._

## Autor

**André Soler**: [LinkedIn](https://linkedin.com/in/andresolereng) · [GitHub](https://github.com/andre-soler)
