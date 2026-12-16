[CmdletBinding()]
param()

# Read-only enumeration: do not ping, bind sockets, or publish interface names.
$ErrorActionPreference='Stop'
$counts=@{}
foreach($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if($nic.OperationalStatus -ne [Net.NetworkInformation.OperationalStatus]::Up) {continue}
    foreach($a in $nic.GetIPProperties().UnicastAddresses) {
        if($a.Address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork -or
           $a.DuplicateAddressDetectionState -ne [Net.NetworkInformation.DuplicateAddressDetectionState]::Preferred) {continue}
        $b=$a.Address.GetAddressBytes()
        if ($b[3] -in @(0,255)) {continue}
        $private=$b[0] -eq 10 -or
            ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or
            ($b[0] -eq 192 -and $b[1] -eq 168) -or
            ($b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127)
        if (!$private) {continue}
        $text=$a.Address.ToString()
        if ($counts.ContainsKey($text)) {$counts[$text]++} else {$counts[$text]=1}
    }
}
foreach($entry in $counts.GetEnumerator() | Sort-Object Name) {
    if($entry.Value -eq 1){[string]$entry.Key}
}
