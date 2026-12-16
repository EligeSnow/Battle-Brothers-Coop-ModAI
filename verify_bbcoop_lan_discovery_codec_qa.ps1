$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
$room='A'*32;$build='B'*64;$pin='C'*64;$world='D'*64;$one='E'*64;$two='F'*64
$bytes=New-CoopLanBeacon $room $build $pin
$found=Read-CoopLanBeacon $bytes
if($found.Room -cne $room -or $found.Build -cne $build -or $found.Pin -cne $pin){throw 'Beacon round trip failed'}
foreach($bad in @($found.Wire+';key='+$one,($found.Wire.Replace('54556','54557')),('B'*400))){
    if(Read-CoopLanBeacon ([Text.Encoding]::ASCII.GetBytes($bad))){throw 'Unsafe or malformed beacon accepted'}
}
$binding=[pscustomobject]@{Local=[Net.IPAddress]::Parse('192.168.10.22');Mask=[Net.IPAddress]::Parse('255.255.255.0');Broadcast=[Net.IPAddress]::Parse('192.168.10.255')}
if(!(Test-CoopSameLan $binding ([Net.IPAddress]::Parse('192.168.10.23')))){throw 'LAN peer refused'}
foreach($bad in '192.168.10.22','192.168.10.0','192.168.10.255','192.168.11.23','203.0.113.17'){
    if(Test-CoopSameLan $binding ([Net.IPAddress]::Parse($bad))){throw 'Unrelated peer accepted'}
}
$grant="BBLAN-GRANT1;room=$room;build=$build;world=$world;bootstrap=$one;session=$two"
$pair=Read-CoopLanHandoff $grant $room $build
if(!$pair -or $pair.World -cne $world -or $pair.Bootstrap -cne $one -or $pair.Session -cne $two){throw 'Invalid key handoff codec'}
if((Read-CoopLanHandoff $grant ('C'*32) $build) -or (Read-CoopLanHandoff ($grant.Replace($two,$one)) $room $build)){
    throw 'Wrong room or equal keys accepted'
}
'BB_LAN_DISCOVERY_CODEC=PASS metadata-only beacons and exact private peer scope'
