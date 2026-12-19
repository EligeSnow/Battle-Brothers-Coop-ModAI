[CmdletBinding()]
param([Parameter(Mandatory)][string]$HostRun,[Parameter(Mandatory)][string]$GuestRun,[switch]$DedicatedGuestShield,[switch]$WithBandages,[switch]$WithWeapons,[switch]$WithKit,[switch]$LargeTeam)
$ErrorActionPreference='Stop'
$expected=[ordered]@{
    'actives.riposte'='effects.riposte'
    'actives.indomitable'='effects.indomitable'
    'actives.shieldwall'='effects.shieldwall'
    'actives.spearwall'='effects.spearwall'
}
if($WithBandages){$expected['actives.bandage_ally']='effects.bleeding_removed'}
if($WithWeapons){$expected['actives.slash']='effects.weapon_impact';$expected['actives.thrust']='effects.weapon_impact'}
if($WithKit){$expected['actives.throw_net']='effects.net';$expected['gear.swap_main']='effects.kit_swap'}
$extra=@('actives.chop','actives.stab','actives.bash','actives.knock_back')
if($LargeTeam){foreach($i in $extra){$expected[$i]='effects.weapon_impact'}}
$required=$expected.Count*2
function Receipts([string]$path,[string]$side){
    $d=Get-Item -LiteralPath (Resolve-Path -LiteralPath $path).ProviderPath
    if(!$d.PSIsContainer -or $d.FullName -cnotmatch ('^C:\\Games\\Battle Brothers Co-op GUI regression [a-f0-9]{32}\\local\\coop-campaign-1\.5\.0\.15-build\\role-qa\\[0-9]{8}-[0-9]{6}-'+$side+'-[a-f0-9]{8}$')){throw 'Wrong disposable role'}
    for($p=$d;$p;$p=$p.Parent){if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected batch role'}}
    $file=Join-Path $d.FullName 'profile\Documents\Battle Brothers\log.html'
    $f=[IO.File]::Open($file,'Open','Read','ReadWrite')
    try{$sr=[IO.StreamReader]::new($f);$html=$sr.ReadToEnd()}finally{$f.Dispose()}
    $tag="BB_COOP_ROLE_BUTTON_RECEIPT observer=party_$side owner=(party_[AB]) slot=([1-8]) skill=((?:actives|gear)\.[a-z_]+) effect=(effects\.[a-z_]+) ap=(\d+) fat=(\d+)(?=<)"
    $result=@{}
    $bag=@{}
    $push=@{}
    if($LargeTeam){
        $dr="BB_COOP_ROLE_DISPLACE_RECEIPT observer=party_$side owner=(party_[AB]) slot=8 skill=actives.knock_back moved=(true|false) from=(\d+,\d+) to=(dead|[0-9,-]+)(?=<)"
        foreach($u in [regex]::Matches($html,$dr)){
            $ro=$u.Groups[1].Value
            if($push.ContainsKey($ro)){throw "Repeated knock back effect $ro"}
            $push[$ro]=@($u.Groups[2].Value,$u.Groups[3].Value,$u.Groups[4].Value)
        }
    }
    $kit=@{}
    if($WithKit){
        foreach($u in [regex]::Matches($html,"BB_COOP_ROLE_KIT_RECEIPT observer=party_$side owner=(party_[AB]) slot=1 bag=(\d+) main=(weapon\.[a-z_]+) spare=(weapon\.[a-z_]+) ap=(\d+) fat=(\d+)(?=<)")){
            $key=$u.Groups[1].Value+'/gear.swap_main'
            if($kit.ContainsKey($key) -or $u.Groups[3].Value -cne 'weapon.dagger' -or $u.Groups[4].Value -cne 'weapon.arming_sword'){throw "Invalid switch receipt $key"}
            $kit[$key]=@($u.Groups[2].Value,$u.Groups[3].Value,$u.Groups[4].Value,$u.Groups[5].Value,$u.Groups[6].Value)
        }
        foreach($u in [regex]::Matches($html,"BB_COOP_ROLE_NET_RECEIPT observer=party_$side owner=(party_[AB]) slot=1 proof=(1,0,1,1,[0-9,]+) ap=(\d+) fat=(\d+)(?=<)")){
            $key=$u.Groups[1].Value+'/actives.throw_net'
            if($kit.ContainsKey($key)){throw "Repeated net receipt $key"}
            $kit[$key]=@($u.Groups[2].Value,$u.Groups[3].Value,$u.Groups[4].Value)
        }
    }
    $weapons=@{}
    if($WithWeapons){
        $wr="BB_COOP_ROLE_WEAPON_RECEIPT observer=party_$side owner=(party_[AB]) slot=([1-8]) skill=(actives\.[a-z_]+) hit=(true|false) before=([0-9,-]+) after=([0-9,-]+) ap=(\d+),(\d+)(?=<)"
        foreach($u in [regex]::Matches($html,$wr)){
            $key=$u.Groups[1].Value+'/'+$u.Groups[3].Value
            if($weapons.ContainsKey($key) -or [int]$u.Groups[7].Value -le [int]$u.Groups[8].Value){
                throw "Repeated or unpaid weapon action on $side for $key"
            }
            $weapons[$key]=@($u.Groups[2].Value,$u.Groups[4].Value,$u.Groups[5].Value,$u.Groups[6].Value,$u.Groups[7].Value,$u.Groups[8].Value)
        }
    }
    if($WithBandages){
        $receipt="BB_COOP_ROLE_BAG_RECEIPT observer=party_$side owner=(party_[AB]) slot=([1-4]) bag=(\d+) patient=([^<\s]+) ap=(\d+) fat=(\d+)(?=<)"
        foreach($u in [regex]::Matches($html,$receipt)){
            $ro=$u.Groups[1].Value
            if($bag.ContainsKey($ro)){throw "Repeated bag debit on $side for $ro"}
            $bag[$ro]=@($u.Groups[2].Value,$u.Groups[3].Value,$u.Groups[4].Value,$u.Groups[5].Value,$u.Groups[6].Value)
        }
    }
    foreach($m in [regex]::Matches($html,$tag)){
        $r=$m.Groups[1].Value;$slot=[int]$m.Groups[2].Value;$k=$m.Groups[3].Value;$e=$m.Groups[4].Value
        $expectedSlot=switch($k){'actives.riposte'{1};'actives.throw_net'{1};'gear.swap_main'{1};'actives.slash'{1};'actives.thrust'{3};'actives.chop'{5};'actives.stab'{6};'actives.bash'{7};'actives.knock_back'{8};'actives.indomitable'{if($r -ceq 'party_A'){2}else{4}};'actives.bandage_ally'{if($r -ceq 'party_A'){2}else{4}};'actives.shieldwall'{if($DedicatedGuestShield -and $r -ceq 'party_B'){2}elseif($LargeTeam){4}else{3}};default{3}}
        if(!$expected.Contains($k) -or ($expected[$k] -cne $e -and !($WithWeapons -and $k -cin (@('actives.slash','actives.thrust')+$extra) -and $e -ceq 'effects.weapon_miss')) -or $slot -ne $expectedSlot){throw "Wrong native effect or origin: $r $k"}
        $key="$r/$k"
        if($result.ContainsKey($key)){throw "Duplicate receipt: $key"}
        $result[$key]="$slot,$e,$($m.Groups[5].Value),$($m.Groups[6].Value)"
        if($WithWeapons -and $k -cin (@('actives.slash','actives.thrust')+$extra)){
            if(!$weapons.ContainsKey($key) -or [int]$weapons[$key][0] -ne $slot -or
                $weapons[$key][5] -cne $m.Groups[5].Value){throw "Missing native weapon witness on $side for $key"}
            $result[$key]+=",hit="+$weapons[$key][1]+",before="+$weapons[$key][2]+",after="+$weapons[$key][3]+",apBefore="+$weapons[$key][4]
        }
        if($WithKit -and $k -cin @('actives.throw_net','gear.swap_main')){
            if(!$kit.ContainsKey($key) -or $kit[$key][-2] -cne $m.Groups[5].Value -or
                $kit[$key][-1] -cne $m.Groups[6].Value){throw "Missing exact kit witness $key"}
            $result[$key]+=',kit='+($kit[$key] -join ',')
        }
        if($LargeTeam -and $k -ceq 'actives.knock_back'){
            if(!$push.ContainsKey($r)){throw "Missing native knock back position $r"}
            $result[$key]+=',moved='+$push[$r][0]+',from='+$push[$r][1]+',to='+$push[$r][2]
        }
        if($k -ceq 'actives.bandage_ally'){
            if(!$bag.ContainsKey($r) -or [int]$bag[$r][0] -ne $slot -or
                $bag[$r][3] -cne $m.Groups[5].Value -or $bag[$r][4] -cne $m.Groups[6].Value){
                throw "Missing or inconsistent exact bag debit on $side for $r"
            }
            $result[$key]+=",bag="+$bag[$r][1]+",patient="+$bag[$r][2]
        }
    }
    $result
}
$a=Receipts $HostRun 'A'
$b=Receipts $GuestRun 'B'
if($a.Count -ne $required -or $b.Count -ne $required){
    "BB_COOP_BOTH_ROLE_BUTTONS_PARTIAL hostRecords=$($a.Count) guestRecords=$($b.Count)"
    foreach($key in @($a.Keys+$b.Keys)|Sort-Object -Unique){ "$key host="+$a[$key]+" guest="+$b[$key]}
    exit 2
}
foreach($key in ($a.Keys|Sort-Object)){if($a[$key] -cne $b[$key]){throw "Different witness for $key"};"$key $($a[$key])"}
"BB_COOP_BOTH_ROLE_BUTTONS_RECEIPTS=PASS actions=$required host=$($expected.Count) guest=$($expected.Count)"