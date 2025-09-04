<#Description
This script aims to be use to move esx hosts between clusters of the same vcenter without having to disconnect, remove and reconnect them from the vcenter.

For this script to work you need the dst cluster with at least enough resources to evacuate all the vms on the first vm host and the required access to shared stor
You need aswell to configure DRS automation in source cluster as manual.
#>

#VARS to be filled by user
$srcCluster = "your source cluster"
$dstCluster = "your destination cluster"
$vc = "your.vcenter"
$vmhcondition = "your search condition"
#end of vars--------------------

Connect-VIServer $vc -Credential $cred
$vmhs = Get-Cluster $srcCluster | Get-VMHost | Where-Object Name -Match $vmhcondition
$spec = New-Object VMware.Vim.VirtualMachineRelocateSpec
$spec.Pool = New-Object VMware.Vim.ManagedObjectReference
$spec.Pool = (Get-Cluster $dstCluster).ExtensionData.ResourcePool
$priority = "highPriority"
foreach ($vmh in $vmhs) {
    $vms = $vmh | Get-VM
    $i = 1
    foreach ($vm in $vms) {
        $progress = [math]::Round($i * 100 / $vms.count)
        Write-Progress "Moving $($vm.name) to $($dstCluster)" -Status "Evacuating $($vmh.name): $progress %" -PercentComplete $progress
        $task = $vm.ExtensionData.RelocateVM_Task($spec, $priority)
        do {
            Start-Sleep 1
            $taskstate = Get-Task -ID ("Task-$($task.Type)-$($task.Value)") -ErrorAction SilentlyContinue
        } while ( $taskstate.state -notmatch 'Success|Error|Canceled' )
        $i = $i + 1
    }
    Write-Host "$($vmh.name) entering in maintenance mode" -ForegroundColor Yellow
    $vmh | Set-VMHost -State Maintenance
    Write-Host "Moving $($vmh.name) to $dstCluster" -ForegroundColor Yellow
    $vmh | Move-VMHost -Destination $dstCluster
    Write-Host "$($vmh.name) leaving maintenance mode" -ForegroundColor Green
    $vmh | Set-VMHost -State Connected
}