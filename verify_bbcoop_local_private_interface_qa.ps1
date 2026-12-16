[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$LocalIPv4)
$ErrorActionPreference='Stop'
$address=[Net.IPAddress]::None
if ($LocalIPv4 -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$' -or
    ![Net.IPAddress]::TryParse($LocalIPv4,[ref]$address) -or $address.ToString() -cne $LocalIPv4) {
    throw 'The local interface needs one explicit IPv4 address.'
}
$a=$address.GetAddressBytes()
$private=$a[0] -eq 10 -or ($a[0] -eq 172 -and $a[1] -ge 16 -and $a[1] -le 31) -or
    ($a[0] -eq 192 -and $a[1] -eq 168) -or ($a[0] -eq 100 -and $a[1] -ge 64 -and $a[1] -le 127)
$radmin=$a[0] -eq 26
if ((!$private -and !$radmin) -or $a[3] -in @(0,255)) {throw 'The local interface must be a private host address.'}
$matches=@(foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($nic.OperationalStatus -ne [Net.NetworkInformation.OperationalStatus]::Up) {continue}
    if ($radmin -and $nic.Description -cne 'Famatech Radmin VPN Ethernet Adapter') {continue}
    foreach ($assigned in $nic.GetIPProperties().UnicastAddresses) {
        if ($assigned.Address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork -and
            $assigned.Address.ToString() -ceq $LocalIPv4 -and
            $assigned.DuplicateAddressDetectionState -eq [Net.NetworkInformation.DuplicateAddressDetectionState]::Preferred) {
            $nic.Id
        }
    }
})
if ($matches.Count -ne 1) {
    throw 'The specified local IPv4 is not assigned to a single ready network interface on this PC.'
}
'BB_PRIVATE_LOCAL_INTERFACE_READY'
