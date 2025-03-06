$key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
$folderPath = 'C:\install\reg_temp'

if (Test-Path $folderPath) {
    Remove-Item $folderPath -Force -Recurse
}
New-Item $folderPath -ItemType Directory | Out-Null

# Extraer msi uninstall commands
$uninstallCommands = Get-ChildItem -Path $key | ForEach-Object {
    $props = Get-ItemProperty $_.PSPath
    if ($props.UninstallString -match 'MsiExec\.exe' -and $props.DisplayName -match 'SQL') {
        $props.UninstallString -replace '^.*MsiExec\.exe\s*', ''
    }
}

# Crear listado de uninstall commands
$uninstallCommands | Set-Content "$folderPath\regValues.txt"

# Lanza msiexec para cada rexistro
$retryCommands = @()
foreach ($argument in (Get-Content "$folderPath\regValues.txt")) {
    $process = Start-Process "MsiExec.exe" -ArgumentList "/X $argument /qn /norestart" -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        $retryCommands += $argument
    }
}

# Volve a facer un loop coas fallidas (se un paquete depende de outro, non se desinstala)
if ($retryCommands.Count -gt 0) {
    $retryCommands | Set-Content "$folderPath\regValuesRetry.txt"
    foreach ($argument in $retryCommands) {
        Start-Process "MsiExec.exe" -ArgumentList "/X $argument /qn /norestart" -Wait
    }
}

# Desinstala instancia mssql
$setupARP = Get-Item -Path "C:\Program Files\Microsoft SQL Server\*\Setup Bootstrap\*\SetupARP.exe" -ErrorAction SilentlyContinue
if ($setupARP) {
    & $setupARP.FullName /x /q /instancename=*
}

Remove-Item $folderPath -Force -Recurse -ErrorAction SilentlyContinue
