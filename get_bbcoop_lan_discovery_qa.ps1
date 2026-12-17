# Shared private-LAN discovery and rendezvous input codec.
$script:BBCoopLanDiscoveryPort=54553
$script:BBCoopLanControlPort=54556
$script:BBCoopLanBootstrapPort=54554
$script:BBCoopLanGamePort=54555

function Select-CoopLanUdpPair([Net.IPAddress]$Address,[switch]$Resume) {
    # Port choice remains limited to the co-op port pairs and is shared
    # inside the pinned, build-matched TLS handshake, never via broadcast.
    foreach($offset in @(0,100,200,300)){
        $sockets=@()
        try {
            $ports=if($Resume){@($script:BBCoopLanGamePort+$offset)}else{@(($script:BBCoopLanBootstrapPort+$offset),($script:BBCoopLanGamePort+$offset))}
            foreach($port in $ports){
                $udp=[Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
                $sockets+= $udp
                $udp.Client.ExclusiveAddressUse=$true
                $udp.Client.Bind([Net.IPEndPoint]::new($Address,$port))
            }
            return $offset
        } catch [Net.Sockets.SocketException] {
            if($_.Exception.NativeErrorCode -notin @(10013,10048)){throw}
        } finally {foreach($udp in $sockets){$udp.Dispose()}}
    }
    return $null
}
function Read-CoopLanBeacon([byte[]]$bytes) {
    if (!$bytes -or $bytes.Length -gt 220) {return}
    if (@($bytes | Where-Object {$_ -lt 32 -or $_ -gt 126}).Count) {return}
    $s=[Text.Encoding]::ASCII.GetString($bytes)
    if ($s -cmatch '^BBLAN1;room=([A-F0-9]{32});build=([A-F0-9]{64});pin=([A-F0-9]{64});port=54556(;resume=1)?\z') {
        [pscustomobject]@{Room=$Matches[1];Build=$Matches[2];Pin=$Matches[3];Wire=$s;Resume=$Matches.ContainsKey(4)}
    }
}
function New-CoopLanBeacon([string]$Room,[string]$Build,[string]$Pin,[switch]$Resume) {
    $packet="BBLAN1;room=$Room;build=$Build;pin=$Pin;port=$script:BBCoopLanControlPort"
    if($Resume){$packet+=';resume=1'}
    $bytes=[Text.Encoding]::ASCII.GetBytes($packet)
    if (!(Read-CoopLanBeacon $bytes)) {throw 'Cannot form a valid LAN listing.'}
    ,$bytes
}

function Test-CoopPrivateHost([Net.IPAddress]$Address) {
    if (!$Address -or $Address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) {return $false}
    $b=$Address.GetAddressBytes()
    if ($b[3] -in @(0,255)) {return $false}
    return ($b[0] -eq 10 -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or
        ($b[0] -eq 192 -and $b[1] -eq 168) -or ($b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127))
}
function Test-CoopRadminCandidate([Net.IPAddress]$Address) {
    if (!$Address -or $Address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) {return $false}
    $b=$Address.GetAddressBytes()
    return $b[0] -eq 26 -and $b[3] -notin @(0,255)
}
function Get-CoopLanBinding {
    foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($nic.OperationalStatus -ne [Net.NetworkInformation.OperationalStatus]::Up) {continue}
        $isVpn=$nic.Description -ceq 'Famatech Radmin VPN Ethernet Adapter'
        foreach ($a in $nic.GetIPProperties().UnicastAddresses) {
            if ($a.DuplicateAddressDetectionState -ne [Net.NetworkInformation.DuplicateAddressDetectionState]::Preferred -or
                (!(Test-CoopPrivateHost $a.Address) -and !($isVpn -and (Test-CoopRadminCandidate $a.Address)))) {continue}
            $mask=$a.IPv4Mask
            if (!$mask -or $a.PrefixLength -lt 8 -or $a.PrefixLength -gt 30) {continue}
            $addr=$a.Address.GetAddressBytes();$m=$mask.GetAddressBytes()
            $broadcast=[byte[]](0,0,0,0)
            for ($i=0;$i -lt 4;$i++) {$broadcast[$i]=$addr[$i] -bor (255 -bxor $m[$i])}
            [pscustomobject]@{
                Local=$a.Address;Mask=$mask;Broadcast=[Net.IPAddress]::new($broadcast);Prefix=$a.PrefixLength
                Radmin=$isVpn -and (Test-CoopRadminCandidate $a.Address)
            }
        }
    }
}
function Test-CoopSameLan($binding,[Net.IPAddress]$peer) {
    if (!$binding -or !$peer -or $binding.Local.Equals($peer) -or $binding.Broadcast.Equals($peer)) {return $false}
    if ($binding.Radmin) {
        if (!(Test-CoopRadminCandidate $binding.Local) -or !(Test-CoopRadminCandidate $peer)) {return $false}
        # UDP Connect selects a route locally even before any packet is sent.
        $route=[Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
        try {
            $route.Connect([Net.IPEndPoint]::new($peer,$script:BBCoopLanControlPort))
            if (!$route.Client.LocalEndPoint.Address.Equals($binding.Local)) {return $false}
        } catch {return $false} finally {$route.Dispose()}
    } elseif (!(Test-CoopPrivateHost $peer)) {return $false}
    $addr=$binding.Local.GetAddressBytes();$mask=$binding.Mask.GetAddressBytes();$other=$peer.GetAddressBytes()
    $network=$true
    for($i=0;$i -lt 4;$i++){
        if (($addr[$i] -band $mask[$i]) -ne ($other[$i] -band $mask[$i])) {return $false}
        if (($other[$i] -band (255 -bxor $mask[$i])) -ne 0) {$network=$false}
    }
    return !$network
}
function Find-CoopLanBinding([Net.IPAddress]$peer) {
    $matches=@(Get-CoopLanBinding | Where-Object {Test-CoopSameLan $_ $peer} | Sort-Object Prefix -Descending)
    if ($matches.Count -eq 0) {return}
    if ($matches.Count -gt 1 -and $matches[0].Prefix -eq $matches[1].Prefix) {return}
    $matches[0]
}

function Read-CoopLanHandoff([string]$text,[string]$room,[string]$build) {
    if (!$text -or $text.Length -gt 400) {return}
    if ($text -cmatch '^BBLAN-GRANT1;room=([A-F0-9]{32});build=([A-F0-9]{64});world=([A-F0-9]{64});bootstrap=([A-F0-9]{64});session=([A-F0-9]{64})(?:;udp=(100|200|300))?\z' -and
        $Matches[1] -ceq $room -and $Matches[2] -ceq $build -and $Matches[4] -cne $Matches[5]) {
        [pscustomobject]@{World=$Matches[3];Bootstrap=$Matches[4];Session=$Matches[5];UdpOffset=[int]$Matches[6]}
    }
}

function New-CoopLanResumeGrant([string]$Room,[string]$Build,$Checkpoint,[string]$Key,[ValidateSet(0,100,200,300)][int]$UdpOffset=0) {
    if (!$Checkpoint -or $Checkpoint.Role -cne 'A' -or
        $Checkpoint.SessionTag -cnotmatch '^[A-F0-9]{32}$' -or $Checkpoint.WorldHash -cnotmatch '^[A-F0-9]{64}$' -or
        $Checkpoint.Snapshot -cnotmatch '^F1;seed=\d+;seq=[1-9]\d*;tick=\d+;roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3}\z' -or
        $Checkpoint.SessionBuild -cne $Build -or $Key -cnotmatch '^[A-F0-9]{64}$' -or
        $Room -cnotmatch '^[A-F0-9]{32}$') {throw 'Cannot form a valid resume offer.'}
    $f=[Convert]::ToHexString([Text.Encoding]::ASCII.GetBytes($Checkpoint.Snapshot))
    "BBLAN-RESUME1;room=$Room;build=$Build;old=$($Checkpoint.SessionTag);world=$($Checkpoint.WorldHash);frontier=$f;key=$Key"+$(if($UdpOffset){";udp=$UdpOffset"})
}
function Read-CoopLanResumeGrant([string]$Text,[string]$Room,[string]$Build) {
    if (!$Text -or $Text.Length -gt 700 -or
        $Text -cnotmatch '^BBLAN-RESUME1;room=([A-F0-9]{32});build=([A-F0-9]{64});old=([A-F0-9]{32});world=([A-F0-9]{64});frontier=([A-F0-9]{36,360});key=([A-F0-9]{64})(?:;udp=(100|200|300))?\z' -or
        $Matches[1] -cne $Room -or $Matches[2] -cne $Build -or $Matches[5].Length % 2 -ne 0){return}
    $from=$Matches.Clone()
    $s=[Text.Encoding]::ASCII.GetString([Convert]::FromHexString($from[5]))
    if ($s -cnotmatch '^F1;seed=\d+;seq=[1-9]\d*;tick=\d+;roster=[1-9]\d*;command=\d+;host=\d+(?:,\d+){3}\z'){return}
    [pscustomobject]@{Tag=$from[3];World=$from[4];Snapshot=$s;Key=$from[6];Build=$Build;UdpOffset=[int]$from[7]}
}
function Test-CoopLanResumePair($Offer,$LocalCheckpoint) {
    return ($null -ne $Offer -and $null -ne $LocalCheckpoint -and
        $LocalCheckpoint.Role -ceq 'B' -and $LocalCheckpoint.SessionTag -ceq $Offer.Tag -and
        $LocalCheckpoint.SessionBuild -ceq $Offer.Build -and $LocalCheckpoint.WorldHash -ceq $Offer.World -and
        $LocalCheckpoint.Snapshot -ceq $Offer.Snapshot)
}
