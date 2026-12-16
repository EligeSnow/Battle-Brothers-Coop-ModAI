[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
$receiver=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Any,0))
$sender=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
try {
    $sender.EnableBroadcast=$true
    $sender.Ttl=1
    $receiver.Client.ReceiveTimeout=4000
    $id='A'*32;$build='B'*64;$pin='C'*64
    $bytes=New-CoopLanBeacon $id $build $pin
    $port=$receiver.Client.LocalEndPoint.Port
    $lane=[Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.255.255.255'),$port)
    $null=$sender.Send($bytes,$bytes.Length,$lane)
    $from=[Net.IPEndPoint]::new([Net.IPAddress]::Any,0)
    $seen=$receiver.Receive([ref]$from)
    $found=Read-CoopLanBeacon $seen
    if(!$found -or $found.Room -cne $id -or $found.Build -cne $build -or $found.Pin -cne $pin -or
       ![Net.IPAddress]::IsLoopback($from.Address)){
        throw 'Loopback broadcast did not reach the scanner unchanged.'
    }
    'BB_LAN_DISCOVERY_BROADCAST=PASS metadata reached receiver; loopback only'
} finally {
    $sender.Dispose();$receiver.Dispose()
}
