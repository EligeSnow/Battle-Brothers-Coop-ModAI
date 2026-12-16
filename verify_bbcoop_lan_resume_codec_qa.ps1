$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'get_bbcoop_lan_discovery_qa.ps1')
$room='1'*32;$build='2'*64;$tag='3'*32;$world='4'*64;$key='5'*64
$a=[pscustomobject]@{Role='A';SessionTag=$tag;SessionBuild=$build;WorldHash=$world;Snapshot='F1;seed=20261206;seq=9;tick=1;roster=1;command=10;host=0,0,1,0'}
$b=$a.PSObject.Copy()
$b.Role='B'
$wire=New-CoopLanResumeGrant $room $build $a $key
$offer=Read-CoopLanResumeGrant $wire $room $build
if (!(Test-CoopLanResumePair $offer $b)){throw 'Matching resume checkpoints were refused.'}
$old=$b.Snapshot;$b.Snapshot=$old.Replace('seq=9','seq=8')
if(Test-CoopLanResumePair $offer $b){throw 'Older snapshot accepted.'}
$b.Snapshot=$old;$b.SessionTag='6'*32
if(Test-CoopLanResumePair $offer $b){throw 'Another campaign accepted.'}
$b.SessionTag=$tag;$b.Role='A'
if (Test-CoopLanResumePair $offer $b) {throw 'Wrong local role accepted.'}
if (Read-CoopLanResumeGrant $wire ('7'*32) $build){throw 'A grant for another advertised lobby was accepted.'}
'BB_LAN_RESUME_HANDSHAKE=PASS tagged role and snapshot match; stale state refused'
