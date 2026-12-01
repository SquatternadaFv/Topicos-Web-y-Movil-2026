param([string]$Ip, [int]$Port = 8001, [string]$ProjectRoot)
$ErrorActionPreference = 'Stop'
$taskRoot = if ($ProjectRoot) { $ProjectRoot } else { Split-Path -Parent $PSScriptRoot }
$taskLogs = Join-Path $taskRoot '.logs'
New-Item -ItemType Directory -Path $taskLogs -Force | Out-Null
$taskReceipt = Join-Path $taskLogs 'firewall-wifi.json'
try {
    if (-not ([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Windows requiere permisos de administrador para crear la regla Wi-Fi.'
    }
    if (-not $Ip) {
        $taskNetwork = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1
        $Ip = $taskNetwork.IPv4Address.IPAddress
    }
    $taskAddress = Get-NetIPAddress -AddressFamily IPv4 -IPAddress $Ip
    $taskProfile = Get-NetConnectionProfile -InterfaceIndex $taskAddress.InterfaceIndex
    $taskProfileName = $taskProfile.NetworkCategory.ToString()
    if ($taskProfileName -eq 'DomainAuthenticated') { $taskProfileName = 'Domain' }
    $taskListener = Get-NetTCPConnection -LocalAddress $Ip -LocalPort $Port -State Listen
    $taskProgram = (Get-Process -Id $taskListener.OwningProcess).Path
    if (-not $taskProgram -or ([IO.Path]::GetFileName($taskProgram) -ne 'python.exe')) {
        throw 'El puerto indicado no corresponde al acceso Python de Lúmina. Inicia INICIAR_WIFI primero.'
    }
    $taskRuleName = "Lumina-WiFi-$Port"
    $taskRule = Get-NetFirewallRule -Name $taskRuleName -ErrorAction SilentlyContinue
    if ($taskRule) {
        Set-NetFirewallRule -Name $taskRuleName -Enabled True -Direction Inbound -Action Allow -Profile $taskProfileName -Protocol TCP -LocalPort $Port -LocalAddress $Ip -RemoteAddress LocalSubnet -InterfaceAlias $taskAddress.InterfaceAlias -Program $taskProgram | Out-Null
    } else {
        New-NetFirewallRule -Name $taskRuleName -DisplayName "Lúmina Wi-Fi API local $Port" -Description 'Solo la API de demostración, esta interfaz Wi-Fi, esta IP y clientes de la subred local.' -Enabled True -Direction Inbound -Action Allow -Protocol TCP -LocalPort $Port -LocalAddress $Ip -RemoteAddress LocalSubnet -InterfaceAlias $taskAddress.InterfaceAlias -Profile $taskProfileName -Program $taskProgram | Out-Null
    }
    [ordered]@{ ok = $true; name = $taskRuleName; ip = $Ip; port = $Port; interface = $taskAddress.InterfaceAlias; profile = $taskProfileName; remote = 'LocalSubnet'; program = $taskProgram } | ConvertTo-Json | Set-Content -LiteralPath $taskReceipt -Encoding UTF8
    Write-Output "Lúmina Wi-Fi autorizada en http://${Ip}:$Port, solo para la subred local."
} catch {
    [ordered]@{ ok = $false; error = $_.Exception.Message } | ConvertTo-Json | Set-Content -LiteralPath $taskReceipt -Encoding UTF8
    throw
}
