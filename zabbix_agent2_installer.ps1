# Zabbix Agent 2 - Instalación silenciosa/parametrizada masiva a dispositivos finales con agente en modo activo - Windows/Azure/Intune
# Zabbix Agent 2 - Silent/parameterized mass installation to end devices with agent in active mode - Windows/Azure/Intune

# Remove older versions
$zabbixIsInstalled = Get-Package -Name "Zabbix Agent 2 (64-bit)" -ErrorAction SilentlyContinue
if($zabbixIsInstalled) {
    Uninstall-Package -Name "Zabbix Agent 2 (64-bit)" -Force
}

# Retrieve PSK from Azure
Connect-AzAccount -Identity
$keyVault = "key_vault_name"
$secret = "zabbix_secret_name"
$tlsPskValue = (Get-AzKeyVaultSecret -VaultName $keyVaul -Name $secret).SecretValueText

$tlsPskIdentity = "psk_identity"
$tlsPskFile = "C:\ProgramData\Zabbix\zabbix_agent2.psk"
$zabbixURL = "https://cdn.zabbix.com/zabbix/binaries/stable/specify_version/specify_version/zabbix_agent2-specify_version-windows-amd64-openssl.msi"
$downloadPath = "C:\Temp\zabbix_agent2.msi"
$hostname = $env:COMPUTERNAME
$hostMetadata = $env:OS
$zabbixServer = "ip_address"
$listenPort = "10051"

# Adds the PSK if it's not already installed:
if (!(Test-Path -Path $tlsPskFile)) {
    New-Item -Path "C:\ProgramData\Zabbix" -ItemType Directory | Out-Null
        $tlsPskValue | Set-Content -Path $tlsPskFile -Encoding Ascii
}

if (!(Test-Path -Path "C:\Temp")) {
    New-Item -Path "C:\Temp" -ItemType Directory | Out-Null
}

# Install
Invoke-WebRequest -Uri $zabbixURL -OutFile $downloadPath 
$installerParams = "/i `"$downloadPath`" SERVER=$zabbixServer SERVERACTIVE=$zabbixServer LISTENPORT=$listenPort TLSCONNECT=psk TLSACCEPT=psk TLSPSKIDENTITY=$tlsPskIdentity TLSPSKFILE=$tlsPskFile HOSTNAME=$hostname HOSTMETADATA=$hostMetadata /qn"
Start-Process -FilePath msiexec.exe -ArgumentList $installerParams -Wait

Set-Service -Name "Zabbix Agent 2" -StartupType Automatic
Start-Service -Name "Zabbix Agent 2"

# Restrict PSK access to the system service
icacls $tlsPskFile /inheritance:r /grant "NT SERVICE\Zabbix Agent 2:(R)"

Remove-Item -Path $downloadPath -Force
