# Instala o actualiza Lúmina de escritorio para el usuario actual, sin permisos de administrador.
# Descarga el ZIP que GitHub Actions publicó en el Release y comprueba su SHA-256.
param(
    [string]$Version = 'lumina-v2.1.0',
    [string]$Zip,
    [string]$Destino = (Join-Path $env:LOCALAPPDATA 'Programs\LuminaOptica')
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$temporal = Join-Path $env:TEMP "lumina-$([guid]::NewGuid())"
New-Item -ItemType Directory $temporal | Out-Null
try {
    if (-not $Zip) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $base = "https://github.com/SquatternadaFv/Topicos-Web-y-Movil-2026/releases/download/$Version"
        $Zip = Join-Path $temporal 'Lumina-Optica-Windows.zip'
        Write-Host "Descargando Lúmina ($Version)..."
        try {
            Invoke-WebRequest "$base/Lumina-Optica-Windows.zip" -OutFile $Zip -UseBasicParsing
            Invoke-WebRequest "$base/SHA256SUMS.txt" -OutFile "$temporal\SHA256SUMS.txt" -UseBasicParsing
        } catch {
            throw "No se pudo descargar $Version. Comprueba que el Release ya exista en GitHub (pestaña Actions) y tu conexión."
        }
        $huella = (Get-FileHash $Zip -Algorithm SHA256).Hash
        if (-not (Select-String "$temporal\SHA256SUMS.txt" -Pattern "^$huella\s+Lumina-Optica-Windows\.zip$" -Quiet)) {
            throw 'La descarga no coincide con su SHA-256. No se instaló nada.'
        }
    }
    Expand-Archive $Zip "$temporal\app"
    if (-not (Test-Path "$temporal\app\lumina_optica.exe")) { throw 'El ZIP no contiene lumina_optica.exe.' }
    if (Get-Process lumina_optica -ErrorAction SilentlyContinue) { throw 'Cierra Lúmina y vuelve a ejecutar este instalador.' }
    if (Test-Path $Destino) {
        if (-not (Test-Path "$Destino\lumina_optica.exe")) { throw "La carpeta $Destino ya existe y no es de Lúmina." }
        Remove-Item $Destino -Recurse -Force
    }
    New-Item -ItemType Directory (Split-Path $Destino) -Force | Out-Null
    Move-Item "$temporal\app" $Destino
    $shell = New-Object -ComObject WScript.Shell
    foreach ($carpeta in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
        $acceso = $shell.CreateShortcut((Join-Path $carpeta 'Lúmina Óptica.lnk'))
        $acceso.TargetPath = "$Destino\lumina_optica.exe"
        $acceso.WorkingDirectory = $Destino
        $acceso.Save()
    }
    Write-Host 'Lúmina quedó instalada. Ábrela desde el acceso directo del escritorio.'
    Write-Host 'Si el servidor está en esta PC, abre antes INICIAR_DEMO.cmd.'
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
} finally {
    Remove-Item $temporal -Recurse -Force -ErrorAction SilentlyContinue
}
