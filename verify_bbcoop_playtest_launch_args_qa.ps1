$ErrorActionPreference='Stop'
$f=Join-Path $PSScriptRoot 'get_bbcoop_playtest_launch_args_qa.ps1'
$base=@{LocalIPv4='192.168.10.22';PeerIPv4='192.168.10.23';BootstrapPort=51401;GamePort=51402;Fingerprint='ab'*32}
$world='C:\QA Fixture\run with spaces'
$a=@(& $f @base -Role A -WorldSource $world -ValidateOnly)
$b=@(& $f @base -Role B -WorldSource ('12'*32) -ManualDemo)
if ($a[3] -cne '-File' -or $a[5] -cne '-Role' -or $a[6] -cne 'A' -or
    $a[$a.IndexOf('-SourceRun')+1] -cne $world -or '-WorldSha256' -in $a -or
    '-CoopMenuDemo' -cnotin $a -or '-CoopMenuDemo' -cnotin $b -or '-ValidateOnly' -cnotin $a -or '-CheckLocalInterface' -cnotin $a -or '-ManualDemo' -cin $a) {
    throw 'Host dry-run arguments are incorrect.'
}
if ($b[6] -cne 'B' -or '-SourceRun' -in $b -or '-ValidateOnly' -in $b -or
    '-ManualDemo' -cnotin $b -or $b[$b.IndexOf('-WorldSha256')+1] -cne ('12'*32)) {
    throw 'Guest live-run arguments are incorrect.'
}
$rejected=$false
try { $null=& $f @base -Role B -WorldSource 'not-a-hash' } catch {
    if ($_.Exception.Message -like '*Guest needs*') {$rejected=$true} else {throw}
}
if (!$rejected) {throw 'An invalid guest world hash was allowed.'}
if (($a+$b) -match 'BBCOOP_.*KEY') {throw 'Sensitive keys must not be arguments.'}
'BB_PLAYTEST_LAUNCH_ARGS=PASS'
