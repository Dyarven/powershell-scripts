# Zabbix Agent 2 - Instalación silenciosa/parametrizada masiva a dispositivos finales con agente en modo activo - Windows/Azure/Intune
# Zabbix Agent 2 - Silent/parameterized mass installation to end devices with agent in active mode - Windows/Azure/Intune

# Remove older versions
$zabbixIsInstalled = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*" | Where-Object { $_.DisplayName -eq "Zabbix Agent 2" }).UninstallString
if($zabbixIsInstalled) {
    Start-Process -FilePath $zabbixIsInstalled -ArgumentList "/quiet" -Wait
}

# Retrieve PSK from Azure
Connect-AzAccount -Identity
$keyVault = "key_vault_name"
$secret = "zabbix_secret_name"
$pskValue = (Get-AzKeyVaultSecret -VaultName $keyVaul -Name $secret).SecretValueText

$zabbixURL = "https://cdn.zabbix.com/zabbix/binaries/stable/specify_version/specify_version/zabbix_agent2-specify_version-windows-amd64-openssl.msi"
$downloadPath = "C:\Temp\zabbix_agent2.msi"
$hostname = $env:COMPUTERNAME
$hostMetadata = $env:OS
$zabbixServer = "ip_address"
$listenPort = "10051"
$tlsPskIdentity = "psk_identity"

if (!(Test-Path -Path "C:\Temp")) {
    New-Item -Path "C:\Temp" -ItemType Directory | Out-Null
}

Invoke-WebRequest -Uri $zabbixURL -OutFile $downloadPath 
$installerParams = "/i `"$downloadPath`" SERVER=$zabbixServer SERVERACTIVE=$zabbixServer LISTENPORT=$listenPort TLSCONNECT=psk TLSACCEPT=psk TLSPSKIDENTITY=$tlsPskIdentity TLSPSKVALUE=$pskValue HOSTNAME=$hostname HOSTMETADATA=$hostMetadata /qn"
Start-Process -FilePath msiexec.exe -ArgumentList $installerParams -Wait

Set-Service -Name "Zabbix Agent 2" -StartupType Automatic
Start-Service -Name "Zabbix Agent 2"

Remove-Item -Path $downloadPath -Force
