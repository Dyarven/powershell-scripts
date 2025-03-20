# Zabbix Agent 2 - Instalación silenciosa/parametrizada masiva a dispositivos finales con agente en modo activo - Windows/Azure/Intune
# Zabbix Agent 2 - Silent/parameterized mass installation to end devices with agent in active mode - Windows/Azure/Intune

# Azure Key Vault
$tenantId = "your tenant id"
$appId = "service principal name"
$clientSecret = "service principal password"
$keyVault = "your vault"
$secret = "name of the zabbix secret"

# Retrieve PSK from Azure
try {
    $securePassword = ConvertTo-SecureString $clientSecret -AsPlainText -Force
    $credential = New-Object System.Management.Automation.PSCredential ($appId, $securePassword)
    Connect-AzAccount -ServicePrincipal -TenantId $tenantId -Credential $credential -ErrorAction Stop | Out-Null
    $tlsPskValue = (Get-AzKeyVaultSecret -VaultName $keyVault -Name $secret -AsPlainText -ErrorAction Stop)
}
catch {
    Write-Error "Authentication Failed: $_"
    exit 1
}

# Install parameters
$tlsPskIdentity = "psk_identity"
$tlsPskFile = "C:\.KeyVault\zabbix_agent2.psk"
$zabbixURL = "https://cdn.zabbix.com/zabbix/binaries/stable/specify_version/specify_version/zabbix_agent2-specify_version-windows-amd64-openssl.msi"
$downloadPath = "C:\Temp\zabbix_agent2.msi"
$hostname = $env:COMPUTERNAME
$hostMetadata = $env:OS
$zabbixServer = "ip_address"
$listenPort = "10051"

# Remove older versions
$zabbixIsInstalled = Get-Package -Name "Zabbix Agent 2 (64-bit)" -ErrorAction SilentlyContinue
if($zabbixIsInstalled) {
    Uninstall-Package -Name "Zabbix Agent 2 (64-bit)" -Force
    icacls $tlsPskFile /inheritance:e
}

# Adds the PSK if it's not already installed:
if (!(Test-Path -Path $tlsPskFile)) {
    New-Item -Path "C:\.KeyVault\" -ItemType Directory | Out-Null
        $tlsPskValue | Set-Content -Path $tlsPskFile -Encoding Ascii
}

if (!(Test-Path -Path "C:\Temp")) {
    New-Item -Path "C:\Temp" -ItemType Directory | Out-Null
}

# Install
Invoke-WebRequest -Uri $zabbixURL -OutFile $downloadPath 
$installerParams = "/l*v C:\Temp\zabbix_agent2.log /i `"$downloadPath`" SERVER=$zabbixServer SERVERACTIVE=$zabbixServer LISTENPORT=$listenPort TLSCONNECT=psk TLSACCEPT=psk TLSPSKIDENTITY=$tlsPskIdentity TLSPSKFILE=$tlsPskFile HOSTNAME=$hostname HOSTMETADATA=$hostMetadata /qn"
Start-Process -FilePath msiexec.exe -ArgumentList $installerParams -Wait

# Restrict PSK access to the system service
icacls $tlsPskFile /inheritance:r /grant "NT SERVICE\Zabbix Agent 2:(R)"
icacls $tlsPskFile /inheritance:r /grant "NT AUTHORITY\SYSTEM:(F)"

Remove-Item -Path $downloadPath -Force

# Give Zabbix access to the event viewer to audit logons, using GUID didn't work (?) so check language and do it name based instead
if (Get-LocalGroup "Event Log Readers" -ErrorAction SilentlyContinue) {
    $english = net localgroup "Event Log Readers" | Select-String "NT SERVICE\Zabbix Agent 2" -Quiet
} else {
    $english = $false
}
if (Get-LocalGroup "Lectores del registro de eventos" -ErrorAction SilentlyContinue) {
    $spanish = net localgroup "Lectores del registro de eventos" | Select-String "NT SERVICE\Zabbix Agent 2" -Quiet
} else {
    $spanish = $false
}
if (!($english -or $spanish)) {
    if (Get-LocalGroup "Event Log Readers" -ErrorAction SilentlyContinue) {
        net localgroup "Event Log Readers" "NT SERVICE\Zabbix Agent 2" /add
    } elseif (Get-LocalGroup "Lectores del registro de eventos" -ErrorAction SilentlyContinue) {
        net localgroup "Lectores del registro de eventos" "NT SERVICE\Zabbix Agent 2" /add
    }
}

###### Uncomment this section to run as a service 24/7 ########
<#
Set-Service -Name "Zabbix Agent 2" -StartupType Automatic
Start-Service -Name "Zabbix Agent 2"
#>
############### and comment everything below: #################

# Set the service to manual and stop it
Set-Service -Name "Zabbix Agent 2" -StartupType Manual
Stop-Service -Name "Zabbix Agent 2"

# Define and configure scheduled tasks for the zabbix agent 2 service
$startTaskName = "Start Zabbix Agent 2"
$stopTaskName = "Stop Zabbix Agent 2"

$startTaskStatus = Get-ScheduledTask | Where-Object { $_.TaskName -eq $startTaskName }
if (!$startTaskStatus) {
    $STaction  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-Command Start-Service -Name 'Zabbix Agent 2'"
    $STtrigger = New-ScheduledTaskTrigger -Weekly -At 11:00 -DaysOfWeek Monday, Wednesday, Friday # hora do café
    $STSet     = New-ScheduledTaskSettingsSet
    $STuser    = New-ScheduledTaskPrincipal -UserID "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest

    Register-ScheduledTask -TaskName $startTaskName -TaskPath "\" -Action $STaction -Settings $STSet -Trigger $STtrigger -Principal $STuser
}

$stopTaskStatus = Get-ScheduledTask | Where-Object { $_.TaskName -eq $stopTaskName }
if (!$stopTaskStatus) {
    $STaction  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-Command Stop-Service -Name 'Zabbix Agent 2'"
    $STtrigger = New-ScheduledTaskTrigger -Weekly -At 11:30 -DaysOfWeek Monday, Wednesday, Friday # xa tomaron o café, esperemos
    $STSet     = New-ScheduledTaskSettingsSet
    $STuser    = New-ScheduledTaskPrincipal -UserID "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest

    Register-ScheduledTask -TaskName $stopTaskName -TaskPath "\" -Action $STaction -Settings $STSet -Trigger $STtrigger -Principal $STuser
}
