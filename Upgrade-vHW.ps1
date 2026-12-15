# 1. Connect to your vCenter Server
Connect-VIServer -Server "vcenter.example.com"

# 2. Define your target VMs and desired hardware version
# Common versions: vmx-19 (ESXi 7.0 U2), vmx-20 (ESXi 8.0), vmx-21 (ESXi 8.0 U2+)
$vmNames = @("WebServer-01", "AppServer-02", "DB-Replica-01")
$targetVersion = "vmx-21"

# 3. Loop through each VM and schedule the hardware upgrade
foreach ($name in $vmNames) {
    $vm = Get-VM -Name $name -ErrorAction SilentlyContinue
    
    if ($null -eq $vm) {
        Write-Warning "VM '$name' not found. Skipping."
        continue
    }

    # Check if the VM is already at or above the target version
    $currentVersion = $vm.ExtensionData.Config.Version
    if ($currentVersion -eq $targetVersion) {
        Write-Host "$name is already on $targetVersion. Skipping." -ForegroundColor Gray
        continue
    }

    # Configure the VirtualMachineConfigSpec
    $spec = New-Object VMware.Vim.VirtualMachineConfigSpec
    $spec.ScheduledHardwareUpgradeInfo = New-Object VMware.Vim.ScheduledHardwareUpgradeInfo
    
    # 'onSoftPowerOff' triggers the upgrade on a normal guest reboot or shutdown
    $spec.ScheduledHardwareUpgradeInfo.UpgradePolicy = "onSoftPowerOff"
    $spec.ScheduledHardwareUpgradeInfo.VersionKey = $targetVersion

    # Apply the scheduled task to the VM
    try {
        $vm.ExtensionData.ReconfigVM($spec)
        Write-Host "Successfully scheduled $name ($currentVersion -> $targetVersion) for next reboot." -ForegroundColor Green
    }
    catch {
        Write-Error "Failed to schedule upgrade for $name : $_"
    }
}

# 4. Verify the scheduled upgrade status across the target VMs
Get-VM -Name $vmNames | Select-Object Name, 
    @{N="CurrentVersion";E={$_.ExtensionData.Config.Version}},
    @{N="UpgradePolicy";E={$_.ExtensionData.Config.ScheduledHardwareUpgradeInfo.UpgradePolicy}},
    @{N="TargetVersion";E={$_.ExtensionData.Config.ScheduledHardwareUpgradeInfo.VersionKey}},
    @{N="Status";E={$_.ExtensionData.Config.ScheduledHardwareUpgradeInfo.ScheduledHardwareUpgradeStatus}}