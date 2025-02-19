# Alternative way to send data to azure with a scheduled task to reduce load and data transfer:
# Script is unfinished since I needed autoregistration which is unsupported for zabbix_sender.

# No need for it with zabbix_sender
Set-Service -Name "Zabbix Agent 2" -StartupType Manual
Stop-Service -Name "Zabbix Agent 2"

# Scheduled task
$taskName = "send Zabbix Agent 2 data to Azure"
$taskstatus = Get-ScheduledTask | Where-Object { $_.TaskName -eq $taskName }

$zabbixSenderPath = "C:\Program Files\Zabbix Agent 2\zabbix_sender.exe"
$zabbixConfigPath = "C:\Program Files\Zabbix Agent 2\zabbix_agent2.conf"
$zabbixSenderArgs = "-c `"$zabbixConfigPath`" -r -t 10" # need to specify a keys file with the data we want to send

if (!$taskstatus) {
    $STaction  = New-ScheduledTaskAction -Execute $zabbixSenderPath -Argument $zabbixSenderArgs
    $STtrigger = New-ScheduledTaskTrigger -Daily -At 11am  # at coffee time
    $STSet     = New-ScheduledTaskSettingsSet
    $STuser    = New-ScheduledTaskPrincipal -UserID "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest

    Register-ScheduledTask -TaskName $taskName -TaskPath "\" -Action $STaction -Settings $STSet -Trigger $STtrigger -Principal $STuser
}
