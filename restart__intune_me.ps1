try {
    Restart-Service -Name 'IntuneManagementExtension' -ErrorAction Stop
    Write-Output "Service IntuneManagementExtension restarted."
} catch {
    Write-Error "Failed restarting IntuneManagementExtension"
}
