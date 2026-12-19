[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$FixtureRoot,
    [Parameter(Mandatory=$true)][string]$PreviousA,
    [Parameter(Mandatory=$true)][string]$PreviousB,
    [switch]$VerifyMapMotion,[switch]$VerifyLatestRaid,[switch]$VerifyRaidPayout,[switch]$VerifyTrophyShadow,[switch]$VerifyLiveTrophyReceipt,[switch]$VerifyMarketShadow,[switch]$VerifyLiveMarketLedger,[switch]$VerifySharedContractTrophyReceipt,[switch]$VerifyMarketContractTrophyReceipt,[switch]$VerifyInstalledV9Candidate,[switch]$QuietEconomy,[switch]$VerifySoloDisk,[switch]$VerifyStockWorldClick,[switch]$VerifyTownClick,[switch]$VerifyContractClick,[switch]$VerifyMarketTwoWay,[switch]$VerifyNpcGuestEntry
)
$ErrorActionPreference='Stop'
if($VerifyNpcGuestEntry -and (!$VerifyInstalledV9Candidate -or !$QuietEconomy -or $VerifyMarketTwoWay -or $VerifyStockWorldClick -or $VerifySoloDisk)){
    throw 'Cold NPC guest entry needs a separate quiet regression pair'
}
if($VerifyMarketTwoWay -and (!$VerifyInstalledV9Candidate -or !$QuietEconomy -or
    $VerifySoloDisk -or $VerifyMapMotion -or $VerifyStockWorldClick -or $VerifyTownClick -or
    $VerifyContractClick -or $VerifyLatestRaid -or $VerifyMarketShadow -or $VerifyTrophyShadow)){
    throw 'The real market check requires a separate muted installed campaign'
}
if($VerifyTownClick -and $VerifyContractClick){throw 'Stock contract and town-only verification need separate runs'}
if($VerifyTownClick -or $VerifyContractClick){$VerifyStockWorldClick=$true}
if($VerifyStockWorldClick -and (!$VerifyInstalledV9Candidate -or !$QuietEconomy -or
    $VerifySoloDisk -or $VerifyMapMotion -or $VerifyLatestRaid -or $VerifyRaidPayout -or
    $VerifyTrophyShadow -or $VerifyMarketShadow)){
    throw 'Cold native click verification needs a separate muted installed campaign'
}
if($VerifySoloDisk -and (!$VerifyInstalledV9Candidate -or !$QuietEconomy -or
    $VerifyLatestRaid -or $VerifyMapMotion -or $VerifyTrophyShadow -or $VerifyRaidPayout -or
    $VerifyLiveTrophyReceipt -or $VerifyMarketShadow -or $VerifyLiveMarketLedger -or
    $VerifySharedContractTrophyReceipt -or $VerifyMarketContractTrophyReceipt)){
    throw 'Solo disk verification requires its own exact candidate cold resume in a muted profile'
}
if($VerifyMarketContractTrophyReceipt){$VerifySharedContractTrophyReceipt=$true}
if($VerifySharedContractTrophyReceipt){$VerifyLiveTrophyReceipt=$true}
if($VerifyLiveTrophyReceipt){$VerifyTrophyShadow=$true}
if($VerifyLiveMarketLedger){$VerifyMarketShadow=$true}
if($VerifyMarketShadow -and ($VerifyRaidPayout -or $VerifyTrophyShadow -or $VerifyLatestRaid -or $VerifyMapMotion)){
    throw 'Verify market shadow independently.'
}
if($VerifyRaidPayout -or $VerifyTrophyShadow){$VerifyLatestRaid=$true}
if($VerifyTrophyShadow -and $VerifyRaidPayout){throw 'Verify shadow trophies independently from contract payout.'}
if($VerifyLatestRaid -and $VerifyMapMotion){throw 'Use separate checks for raid retirement and movement.'}
$root=(Resolve-Path -LiteralPath $FixtureRoot).ProviderPath
if((Split-Path -Leaf $root) -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$' -or
    ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Use only a disposable installed Battle Brothers preview copy.'
}
if(Get-Process BattleBrothers -ErrorAction SilentlyContinue){throw 'Existing game: skip isolated resume test.'}
$source=Join-Path $root 'local\coop-campaign-1.5.0.15'
$build="$source-build"
$installedSpeed=Join-Path $source 'scoped-v9-shared-speed.marker'
$verifyInstalledSpeed=Test-Path -LiteralPath $installedSpeed -PathType Leaf
if($verifyInstalledSpeed){
    $finger=Get-Item -LiteralPath $installedSpeed
    if(!$VerifyInstalledV9Candidate -or !$QuietEconomy -or
       ($finger.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       [IO.File]::ReadAllText($finger.FullName).Trim() -cne 'BB-COOP-SHARED-SPEED-QA-1'){
        throw 'Only a verified muted installed speed candidate may use the cold pilot'
    }
}
if($VerifyInstalledV9Candidate -ne (Test-Path -LiteralPath (Join-Path $source 'scoped-v9-live.marker') -PathType Leaf)){
    throw 'The verified resume test must match the installed v9 marker.'
}
if($VerifyInstalledV9Candidate -and ($VerifyTrophyShadow -or $VerifyMarketShadow -or $VerifyRaidPayout)){
    throw 'Installed v9 resume does not use a shadow-save fixture.'
}
if([IO.File]::ReadAllText((Join-Path $source 'scoped-preview-v4.marker')).Trim() -cne 'BB-COOP-SCOPED-PREVIEW-1'){
    throw 'Missing tested preview package marker.'
}
$records=@{}
foreach($role in 'A','B'){
    $candidate=if($role -ceq 'A'){$PreviousA}else{$PreviousB}
    $path=(Resolve-Path -LiteralPath $candidate).ProviderPath
    if((Split-Path -Parent $path) -cne (Join-Path $build 'role-qa') -or
        ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Checkpoint is not in an isolated role run.'
    }
    $m=Get-Content -LiteralPath (Join-Path $path 'manifest.json') -Raw|ConvertFrom-Json
    if($m.role -cne $role -or $m.run -cne $path -or $m.private -or $m.testExe -cne (Join-Path $root 'win32\BattleBrothers.exe')){
        throw 'The previously tested role identity does not match.'
    }
    $observed=Get-Content -LiteralPath (Join-Path $path 'profile\Documents\Battle Brothers\log.html') -Raw
    if($VerifyMarketContractTrophyReceipt -and
       [regex]::Matches($observed,"COOP_LIVE_MARKET_MENU_QA_TRADE role=party_$role bothDirections=1 exactStock=1 wallet=1(?=<)").Count -ne 1){
        throw 'Missing completed market witness in the original combined session.'
    }
    $proof=[regex]::Matches($observed,"COOP_PREVIEW_CHECKPOINT_VICTORY role=party_$role (WV1;[^<]+)(?=<)")
    if($VerifyLatestRaid){
        if($proof.Count -lt 2){throw 'No second paired victory checkpoint.'}
        $wv=$proof[-1].Groups[1].Value
        if($wv -cnotmatch ';id=[1-9][0-9]*;opponent=([1-9][0-9]*);' -or
           $observed -notmatch ("COOP_LOCATION_PILOT_VICTORY_COMMITTED role=party_"+$role+" opponent="+$Matches[1]+"(?=<)")){
            throw 'The latest checkpoint is not a verified location battle.'
        }
    }elseif($VerifySoloDisk){
        if($proof.Count -ne 2 -or $proof[0].Groups[1].Value -cne $proof[1].Groups[1].Value){
            throw 'Expected the same previous shared victory at the two paired checkpoint generations'
        }
    }elseif($proof.Count -ne 1){throw 'No unique preview victory checkpoint.'}
    $read=Join-Path $source 'get_bbcoop_role_checkpoint_qa.ps1'
    $save=& $read -Role $role -SessionTag $m.sessionTag -SessionBuild $m.sessionBuild -AllowLoopbackFixture -AllowTrophyShadowFixture:$VerifyTrophyShadow -AllowMarketShadowFixture:$VerifyMarketShadow
    $records[$role]=@{Save=$save;Victory=$proof[-1].Groups[1].Value}
    if($VerifySoloDisk){
        $n=[regex]::Matches($observed,'BB_COOP_SOLO_NATIVE_CHECKPOINT_WRITTEN role=party_'+$role+
            ' seq=([1-9]\d*) (SO1;seed=[1-9]\d*;id=[1-9]\d*;npc=[1-9]\d*;owner=party_A;end=retreat;witness=[A-F0-9]{64})(?=<)')
        if($n.Count -ne 1 -or $save.Snapshot -cnotmatch (';seq='+$n[0].Groups[1].Value+';')){
            throw 'The newest native save was not the paired solo result'
        }
        $records[$role].Solo=$n[0].Groups[2].Value
    }
    if($VerifyMarketShadow){
        $mproof=[regex]::Matches($observed,"COOP_MARKET_QA_SHADOW_WRITTEN role=party_$role (MCS1;seed=\d+;trade=982;town=-?\d+,-?\d+;role=party_$role;buyer=party_[AB];item=MR1,[0-9,-]+;gold=\d+)(?=<)")
        if($mproof.Count -ne 1){throw 'Missing unique market save proof.'}
        $records[$role].Market=$mproof[0].Groups[1].Value
    }
}
$a=$records.A.Save;$b=$records.B.Save
if($a.SessionTag -cne $b.SessionTag -or $a.SessionBuild -cne $b.SessionBuild -or
    $a.Snapshot -cne $b.Snapshot -or $a.Sha256 -ceq $b.Sha256 -or $records.A.Victory -cne $records.B.Victory){
    throw 'Both private files must describe the same approved preview session.'
}
if($VerifyMarketShadow){
    $ac=$records.A.Market -replace ';role=party_[AB];',';' -replace ';gold=\d+$',''
    $bc=$records.B.Market -replace ';role=party_[AB];',';' -replace ';gold=\d+$',''
    if($ac -cne $bc){throw 'Market files do not describe the same transaction.'}
}
if($VerifySoloDisk -and $records.A.Solo -cne $records.B.Solo){
    throw 'The actual save files do not attest the same solo result'
}
$resume=Join-Path $source 'start_bbcoop_resume_role_qa.ps1'
$marker=Join-Path $source 'scoped-preview-resume.marker'
$patch=Join-Path $source 'update_campaign_scoped_resume_cold_qa.ps1'
$motion=Join-Path $source 'test_bbcoop_preview_resume_motion_overlay_qa.ps1'
$payoutProbe=Join-Path $source 'test_bbcoop_raid_payout_resume_overlay_qa.ps1'
$payoutStaged=$false
$trophyProbe=Join-Path $source 'test_bbcoop_trophy_shadow_resume_overlay_qa.ps1'
$trophyFiles=@()
if($VerifyTrophyShadow -and (Test-Path -LiteralPath $trophyProbe)){throw 'Refusing to overwrite an existing trophy resume probe.'}
if($VerifyRaidPayout -and (Test-Path -LiteralPath $payoutProbe)){throw ' Refusing to overwrite an existing payout probe.'}
$packagedResume=(Test-Path -LiteralPath $marker -PathType Leaf) -and (Test-Path -LiteralPath $patch -PathType Leaf)
if((Test-Path -LiteralPath $motion) -or (($packagedResume) -and
    [IO.File]::ReadAllText($marker).Trim() -cne 'BB-COOP-SCOPED-RESUME-1') -or
    (!$packagedResume -and ((Test-Path -LiteralPath $marker) -or (Test-Path -LiteralPath $patch)))){
    throw 'The test will not overwrite a packaged resume component.'
}
$backup=[IO.File]::ReadAllBytes($resume)
$oldSecret=$env:BBCOOP_SESSION_KEY
$active=@{}
$form=$null
function Get-VerifiedResumeRun($Output,$Role){
    $rows=@($Output|Where-Object {$_ -is [string] -and $_.StartsWith('BB_RESUME_ROLE_RUN=',[StringComparison]::Ordinal)})
    if($rows.Count -ne 1){throw "No unique resume role for $Role."}
    $run=$rows[0].Substring('BB_RESUME_ROLE_RUN='.Length)
    if((Split-Path -Parent $run) -cne (Join-Path $build 'role-qa')){throw 'Resume run escaped the isolated test folder.'}
    $m=Get-Content -Raw -LiteralPath (Join-Path $run 'manifest.json')|ConvertFrom-Json
    if(!$m.resume -or $m.role -cne $Role -or $m.run -cne $run -or $m.private -or $m.sourceSaveHash -cne $records[$Role].Save.Sha256){
        throw 'Resume role is not based on the matching saved file.'
    }
    return @{Path=$run;Manifest=$m}
}
try{
    if($packagedResume){
        $resumeScript=[IO.File]::ReadAllText($resume).Replace([string][char]13,'')
    }else{
        [IO.File]::Copy((Join-Path $PSScriptRoot 'update_campaign_scoped_resume_cold_qa.ps1'),$patch,$false)
        [IO.File]::WriteAllText($marker,'BB-COOP-SCOPED-RESUME-1',[Text.Encoding]::ASCII)
        $resumeScript=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'start_bbcoop_resume_role_qa.ps1')).Replace([string][char]13,'')
    }

    if($VerifySoloDisk){
        $at='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_cold_qa.ps1'') $coldWorld $ExpectedSnapshot $save.LocalTile'
        if([regex]::Matches($resumeScript,[regex]::Escape($at)).Count -ne 1){throw 'Missing solo cold-verification point'}
        $coldHook='    $soloSource=[IO.File]::ReadAllText($coldWorld)
    $soloAt=''		root.CoopPreviewResumed <- true;''
    $soloVerify=@''
        local actualSolo=this.World.Statistics.getFlags().get("BBCoopSoloOutcome1");
        if(actualSolo!="__COLD_SOLO_RECEIPT__") throw "BB_COOP_SOLO_COLD_WRONG_DISK_RECEIPT";
        this.logInfo("BB_COOP_SOLO_COLD_DISK_FLAG_MATCH role="+role+" "+actualSolo);
		root.CoopPreviewResumed <- true;
''@
    if([regex]::Matches($soloSource,[regex]::Escape($soloAt)).Count -ne 1){throw ''Cold solo flag seam changed''}
    [IO.File]::WriteAllText($coldWorld,$soloSource.Replace($soloAt,$soloVerify))'
        $resumeScript=$resumeScript.Replace($at,$at+[Environment]::NewLine+$coldHook.Replace('__COLD_SOLO_RECEIPT__',$records.A.Solo))
    }
    if($VerifyLatestRaid){
        if($a.LocalTile -cne $b.LocalTile -or $a.LocalTile -cnotmatch '^-?\d{1,6},-?\d{1,6}$'){
            throw 'The stock siege fixture must have saved both roles on the cleared world tile.'
        }
        $needle='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_cold_qa.ps1'') $coldWorld $ExpectedSnapshot $save.LocalTile'
        if([regex]::Matches($resumeScript,[regex]::Escape($needle)).Count -ne 1){throw 'Missing raid resume stage point.'}
        $after=@"
    `$sourceWorld=[IO.File]::ReadAllText(`$coldWorld)
    `$sentinel='		root.CoopPreviewResumed <- true;'
    `$witness=@'
		local here=this.getPlayer().getTile();
		if (here == null || ""+here.Coords.X+","+here.Coords.Y != "__RAID_TILE__")
			throw "LOCATION_RAID_RESUME_WRONG_TILE";
		foreach(site in this.World.EntityManager.getLocations())
		{
			if (site == null || !site.isAlive() || site.getTile() == null) continue;
			local coord=site.getTile().Coords, kind=site.getTypeID();
			if (coord.X == here.Coords.X && coord.Y == here.Coords.Y &&
				["location.bandit_ruins","location.bandit_camp","location.bandit_hideout"].find(kind) != null)
				throw "LOCATION_RAID_RESUME_SITE_RESURRECTED";
		}
		local c=this.World.Contracts.getActiveContract();
		local expected=role == "party_A" || __EXPECT_SHARED__ ? "contract.drive_away_bandits" : "contract.deliver_item";
		if (c == null || c.getType() != expected)
			throw "LOCATION_RAID_RESUME_CONTRACT_CHANGED";
		this.logInfo("COOP_RAID_RESUME_SITE_STILL_GONE role="+role);
		root.CoopPreviewResumed <- true;
'@
    if([regex]::Matches(`$sourceWorld,[regex]::Escape(`$sentinel)).Count -ne 1){throw 'Invalid generated raid resume witness.'}
    [IO.File]::WriteAllText(`$coldWorld,`$sourceWorld.Replace(`$sentinel,`$witness))
"@
        if($VerifyRaidPayout){
            $contractProbe=Join-Path $source 'src\scripts\coop_stock_location_contract_qa.nut'
            if(!(Test-Path -LiteralPath $contractProbe -PathType Leaf)){
                throw 'Install the isolated stock contract witness in this QA fixture only.'
            }
            [IO.File]::Copy((Join-Path $PSScriptRoot 'test_bbcoop_raid_payout_resume_overlay_qa.ps1'),$payoutProbe,$false)
            $payoutStaged=$true
            $after=$after+[Environment]::NewLine+
                '    & (Join-Path $PSScriptRoot ''test_bbcoop_raid_payout_resume_overlay_qa.ps1'') -Mod $mod'
        }
        if($VerifyTrophyShadow){
            $witnessFiles=@('test_bbcoop_trophy_shadow_resume_overlay_qa.ps1',
                'src\scripts\coop_item_claim_cold_witness.nut','src\scripts\coop_item_claim_wire.nut')
            if($VerifyLiveTrophyReceipt){
                $witnessFiles+=@('src\scripts\coop_item_trophy_receipt.nut','src\scripts\coop_item_claim_stock_factory.nut',
                    'src\scripts\coop_item_trophy_split.nut')
            }
            if($VerifyMarketContractTrophyReceipt){$witnessFiles+='src\scripts\coop_market_item_codec.nut'}
            foreach($name in $witnessFiles){
                $from=Join-Path $PSScriptRoot $name
                $to=Join-Path $source $name
                if(!(Test-Path -LiteralPath $to)){
                    [IO.File]::Copy($from,$to,$false)
                    $trophyFiles+= $to
                }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                    throw 'Current fixture trophy resume source differs.'
                }
            }
            $after=$after+[Environment]::NewLine+
                ('    & (Join-Path $PSScriptRoot ''test_bbcoop_trophy_shadow_resume_overlay_qa.ps1'') -Mod $mod'+
                    $(if($VerifyLiveTrophyReceipt){' -VerifyLiveTrophyReceipt'}else{''})+
                    $(if($VerifyMarketContractTrophyReceipt){' -VerifyCombinedMarket'}else{''}))
        }
        $resumeScript=$resumeScript.Replace($needle,$needle+[Environment]::NewLine+$after.Replace('__RAID_TILE__',$a.LocalTile).Replace('__EXPECT_SHARED__',$(if($VerifySharedContractTrophyReceipt){'true'}else{'false'})))
    }
    if($VerifyMapMotion){
        if($b.LocalTile -cnotmatch '^-?\d{1,6},-?\d{1,6}$'){throw 'Invalid agreed guest coordinate.'}
        [IO.File]::Copy((Join-Path $PSScriptRoot 'test_bbcoop_preview_resume_motion_overlay_qa.ps1'),$motion,$false)
        $seam='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_cold_qa.ps1'') $coldWorld $ExpectedSnapshot $save.LocalTile'
        if([regex]::Matches($resumeScript,[regex]::Escape($seam)).Count -ne 1){throw 'Resume motion probe lost its stage seam.'}
        $resumeScript=$resumeScript.Replace($seam,$seam+[Environment]::NewLine+
            '    & (Join-Path $PSScriptRoot ''test_bbcoop_preview_resume_motion_overlay_qa.ps1'') $coldWorld '''+$b.LocalTile+'''')
    }
    if($VerifyMarketShadow){
        $marketFiles=@('test_bbcoop_market_shadow_resume_overlay_qa.ps1',
            'src\scripts\coop_market_checkpoint_receipt.nut','src\scripts\coop_market_item_codec.nut')
        if($VerifyLiveMarketLedger){
            $marketFiles+=@('src\scripts\coop_market_live_wire.nut','src\scripts\coop_market_resale.nut',
                'src\scripts\coop_market_escrow_storage.nut','src\scripts\coop_market_ledger_storage.nut',
                'src\scripts\coop_market_seller_escrow.nut')
        }
        foreach($name in $marketFiles){
            $from=Join-Path $PSScriptRoot $name
            $to=Join-Path $source $name
            if(!(Test-Path -LiteralPath $to)){
                [IO.File]::Copy($from,$to,$false)
                $trophyFiles+= $to
            }elseif((Get-FileHash -LiteralPath $from).Hash -cne (Get-FileHash -LiteralPath $to).Hash){
                throw 'Current fixture market resume source differs.'
            }
        }
        $seam='    & (Join-Path $PSScriptRoot ''update_campaign_scoped_resume_cold_qa.ps1'') $coldWorld $ExpectedSnapshot $save.LocalTile'
        if([regex]::Matches($resumeScript,[regex]::Escape($seam)).Count -ne 1){throw 'Missing market resume stage point.'}
        $resumeScript=$resumeScript.Replace($seam,$seam+[Environment]::NewLine+
            ('    & (Join-Path $PSScriptRoot ''test_bbcoop_market_shadow_resume_overlay_qa.ps1'') -Mod $mod'+
                $(if($VerifyLiveMarketLedger){' -VerifyLedger'}else{''})))
    }
    if($VerifyInstalledV9Candidate){
        $guard='if($liveMenu -and !$Private){throw ''The shipping co-op launcher only joins private LAN peers.''}'
        $before=@'
$probe=Join-Path $b $(if($liveMenu){'bb-coop-lan-route.exe'}else{'bb-coop-peer-probe-qa.exe'})
$check=if($liveMenu){@(& $probe $LocalIPv4 $PeerIPv4 2>&1)}else{@(& $probe validate $scope $LocalIPv4 $PeerIPv4 $Port 2>&1)}
if($LASTEXITCODE -ne 0 -or ($check -join ' ') -notmatch $(if($liveMenu){'BB_COOP_LAN_ROUTE=PASS'}else{'BB_PEER_PROBE_SCOPE=PASS'})){throw 'Resume endpoints are outside the verified network.'}
'@
        $before=$before.Replace([string][char]13,'')
        if([regex]::Matches($resumeScript,[regex]::Escape($guard)).Count -ne 1 -or
           [regex]::Matches($resumeScript,[regex]::Escape($before)).Count -ne 1){
            throw 'Missing release-only route in the isolated resume copy.'
        }
        $resumeScript=$resumeScript.Replace($guard,'if($Private){throw ''Only split loopback is permitted for this test.''}').
            Replace($before,$before.Replace('if($liveMenu)','if($liveMenu -and $Private)'))
    }
    if($QuietEconomy){
        # Reuse the read-only, scoped resource observer and isolated mute block.
        # The launcher still defaults to the non-activating minimized path.
        if($resumeScript -notmatch '--minimized'){throw 'Resume does not have a quiet launch mode'}
        $marker='\$flags \| Add-Content -LiteralPath \(Join-Path \$mod ''scripts\\config\\coop_qa_autostart[.]nut''\) -Encoding utf8'
        $anchor=[regex]::Matches($resumeScript,$marker)
        if($anchor.Count -ne 1){throw 'Missing isolated resume mute seam'}
        $hook="& '"+(Join-Path $PSScriptRoot 'test_bbcoop_world_resource_observation_overlay_qa.ps1').Replace("'","''")+"' -Mod "+'$mod'+" -Mute -QuietAutoResume"
        $at=$anchor[0].Index+$anchor[0].Length
        if($VerifyStockWorldClick){
            $overlay=(Join-Path $PSScriptRoot 'test_bbcoop_world_click_role_overlay_qa.ps1').Replace("'","''")
            $hook+=[char]10+"& '$overlay' -Mod "+'$mod'
            if($VerifyTownClick){$hook+=' -AfterTown'}
            if($VerifyContractClick){$hook+=' -AfterContract'}
        }
        if($VerifyMarketTwoWay){
            $overlay=(Join-Path $PSScriptRoot 'test_bbcoop_market_two_way_cold_role_overlay_qa.ps1').Replace("'","''")
            $hook+=[char]10+"& '$overlay' -Mod "+'$mod'
        }
        if($VerifyNpcGuestEntry){
            $ambient=(Join-Path $PSScriptRoot 'test_bbcoop_ambient_world_fight_qa.ps1').Replace("'","''")
            $npc=(Join-Path $PSScriptRoot 'stage_bbcoop_npc_intervention_live_qa.ps1').Replace("'","''")
            $hook+=[char]10+"& '$ambient' -Mod "+'$mod'
            $hook+=[char]10+"& '$npc' -Mod "+'$mod'
        }
        $resumeScript=$resumeScript.Insert($at,[char]10+$hook)
    }
    [IO.File]::WriteAllText($resume,$resumeScript)
    Add-Type -AssemblyName System.Windows.Forms
    $form=[Windows.Forms.Form]::new()
    $form.Text='Battle Brothers preview checkpoint resume test'
    $form.ShowInTaskbar=$false
    $form.Opacity=0
    if($QuietEconomy){& (Join-Path $PSScriptRoot 'show_bbcoop_quiet_anchor_qa.ps1') -Form $form}else{$form.Show()}
    [Windows.Forms.Application]::DoEvents()
    $hwnd=[string]$form.Handle
    & (Join-Path $build 'bb-coop-desktop-check.exe') $hwnd
    if($LASTEXITCODE -ne 0){throw 'Isolated preview resume window did not validate.'}
    $udp=[Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Parse('127.0.0.2'),0))
    $port=$udp.Client.LocalEndPoint.Port
    $udp.Dispose()
    $common=@{SessionTag=$a.SessionTag;SessionBuild=$a.SessionBuild;ExpectedSnapshot=$a.Snapshot;Port=$port;AnchorHwnd=$hwnd}
    if($VerifyTrophyShadow){$common.TrophyShadowQA=$true}
    if($VerifyMarketShadow){$common.MarketShadowQA=$true}
    $env:BBCOOP_SESSION_KEY=[Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    $active.A=Get-VerifiedResumeRun @(& $resume -Role A -LocalIPv4 '127.0.0.2' -PeerIPv4 '127.0.0.1' @common) A
    $active.B=Get-VerifiedResumeRun @(& $resume -Role B -LocalIPv4 '127.0.0.1' -PeerIPv4 '127.0.0.2' -LocalPartnerRun $active.A.Path @common) B
    if($VerifyNpcGuestEntry){foreach($role in 'A','B'){"BB_NPC_COLD_ROLE_"+$role+"="+$active[$role].Path}}
    $until=[DateTime]::UtcNow.AddSeconds(110)
    $npcSince=$null
    do{
        $ok=0
        $seenTrophy=@{};$seenMotion=@{}
        foreach($role in 'A','B'){
            $log=Join-Path $active[$role].Path 'profile\Documents\Battle Brothers\log.html'
            if(!(Test-Path -LiteralPath $log)){continue}
            $text=Get-Content -LiteralPath $log -Raw -ErrorAction SilentlyContinue
            if($VerifyStockWorldClick -or $VerifyNpcGuestEntry){$seenMotion[$role]=$text}
            if($text -match 'SCOPED_PREVIEW_RESUME_VERIFICATION_FAILED|PREVIEW_RESUME_MOTION_QA_[A-Z_]+|Script Error'){throw $Matches[0]}
            if($VerifyInstalledV9Candidate){
                if($text -match 'COOP_(?:V9_COLD_TROPHY_[A-Z_]+|LIVE_MARKET_RESTORE_REFUSED)' -and
                    $text -notmatch 'COOP_V9_COLD_TROPHY_SLOT_MATCH'){throw 'Installed v9 refused its paired checkpoint.'}
                if($text -notmatch "COOP_AUTHORED_MARKET_CLASS_READY role=party_$role(?=<)"){continue}
            }
            if($VerifyMapMotion){
                $start=$b.LocalTile.Split(',')
                $end=([int]$start[0]-1).ToString()+","+$start[1]
                if([regex]::Matches([string]$text,"COOP_PREVIEW_RESUME_MOVED role=party_$role guest=$end(?=<)").Count -ne 1){continue}
                if($role -ceq 'B' -and $text -notmatch 'COOP_PREVIEW_RESUME_GUEST_PAUSE_BLOCKED(?=<)'){continue}
            }
            if($VerifyLatestRaid -and $text -notmatch "COOP_RAID_RESUME_SITE_STILL_GONE role=party_$role(?=<)"){continue}
            if($VerifyRaidPayout){
                if($text -match 'STOCK_BANDIT_QA_(?:RESUMED_(?:CONTRACT_NOT_READY|TURN_IN_TIMEOUT)|WRONG|PREMATURE|DUPLICATE|STALE|CONTRACT_LOST|GUEST_CONTRACT_OR_ADVANCE_CHANGED|NOT_AT)[^<]*'){
                    throw $Matches[0]
                }
                $witness=if($role -ceq 'A'){'COOP_STOCK_BANDIT_QA_PAID_ONCE contract=\d+ crowns=\d+(?=<)'}else{
                    'COOP_STOCK_BANDIT_QA_GUEST_UNCHANGED contract=\d+ destination=\d+ sharedLootOnly=1(?=<)'
                }
                if([regex]::Matches($text,$witness).Count -ne 1){continue}
            }
            if($VerifyTrophyShadow){
                if($text -match 'COOP_TROPHY_COLD_QA_RECEIPT_OR_ITEM'){throw $Matches[0]}
                if($text -notmatch "COOP_TROPHY_COLD_CONFIRMED role=party_$role board=(\d+:\d+:\d+) serial=([12])(?=<)"){continue}
                $seenTrophy[$role]=@{Board=$Matches[1];Serial=$Matches[2]}
                if($VerifyMarketContractTrophyReceipt -and
                   $text -notmatch "COOP_AUTHORED_COMBINED_COLD_MARKET role=party_$role onlyPurchasedItem=1(?=<)"){continue}
                if($VerifyLiveTrophyReceipt){
                    if([regex]::Matches([string]$text,"COOP_TROPHY_COLD_LIVE_RECEIPT role=party_$role board=\d+:\d+:\d+ seq=\d+ serial=[12] slot=\d+(?=<)").Count -ne 1){continue}
                }
            }
            if($VerifyMarketShadow){
                if($text -match 'COOP_MARKET_COLD_QA_[A-Z_]+'){throw $Matches[0]}
                if($VerifyLiveMarketLedger -and
                    [regex]::Matches([string]$text,"COOP_MARKET_LEDGER_COLD_OK role=party_$role pending=MR1,4,1000,4(?=<)").Count -ne 1){continue}
                $same="COOP_MARKET_COLD_CONFIRMED role=party_$role "+$records[$role].Market
                if([regex]::Matches([string]$text,[regex]::Escape($same)+'(?=<)').Count -ne 1){continue}
            }
            if($VerifyMarketTwoWay -and $text -cnotmatch
                ('COOP_LIVE_MARKET_MENU_QA_TRADE role=party_'+$role+' bothDirections=1 exactStock=1 wallet=1(?=<)')){continue}
            if($verifyInstalledSpeed -and $text -cnotmatch ('BB_COOP_SHARED_RATE_BUTTON role=party_'+$role+
                ' rate=1 effective=[0-9.]+(?=<)')){continue}
            if($QuietEconomy){
                if($text -notmatch 'BB_COOP_QA_SOUND_MUTED isolated profile'){continue}
                $food=@([regex]::Matches([string]$text,
                    "COOP_RESOURCE_QA_NATIVE_UPDATE role=party_$role day=[0-9]+ hour=[0-9]+ [^<]+hourDue=true hourlyTick=true [^<]+foodRawConsumed=(?:0[.][0-9]*[1-9][0-9]*|[1-9][0-9]*(?:[.][0-9]+)?) wageDue="))
                if(!$VerifyNpcGuestEntry -and $food.Count -lt 2){continue}
            }
            if($VerifySoloDisk){
            $flag="BB_COOP_SOLO_COLD_DISK_FLAG_MATCH role=party_$role "+$records[$role].Solo
            if([regex]::Matches($text,[regex]::Escape($flag)+'(?=<)').Count -ne 1){continue}
        }
        $w="COOP_PREVIEW_RESUME_VERIFIED role=party_$role "+$records[$role].Victory+" healthAndGear=match"
            if([regex]::Matches([string]$text,[regex]::Escape($w)+'(?=<)').Count -eq 1 -and
                ($QuietEconomy -or $text -match "COOP_QA_WORLD_READY_BOTH role=party_$role ")){++$ok}
        }
        if($ok -eq 2 -and $VerifyStockWorldClick){
            $h=[string]$seenMotion.A;$g=[string]$seenMotion.B
            if($g -cmatch 'BB_COOP_CLICK_QA_NO_LEGAL_SCREEN_CELL'){throw 'Cold stock input did not find a free screen cell'}
            $c=[regex]::Matches($g,'BB_COOP_CLICK_QA_STOCK_INPUT role=party_B from=(-?\d+,-?\d+) to=(-?\d+,-?\d+) distance=[234](?=<)')
            if($c.Count -ne 1 -or ($VerifyTownClick -and
                ($g -cnotmatch 'BB_COOP_TOWN_QA_LOCAL_MODAL role=party_B shared=RUNNING(?=<)' -or
                 $g -cnotmatch 'BB_COOP_TOWN_QA_STOCK_LEFT_AND_RUNNING role=party_B(?=<)'))){$ok=0}
            else {
                $goal=$c[0].Groups[2].Value
                $pre=$g.Substring(0,$c[0].Index)
                $when=[regex]::Matches($pre,'<div class="time">(\d{2}:\d{2}:\d{2})</div>')
                if($when.Count -lt 1){throw 'No native click timestamp'}
                $first=$when[$when.Count-1].Groups[1].Value
                $stamp='<div class="time">(\d{2}:\d{2}:\d{2})</div><div class="tag">[^<]*</div><div class="text">'
                $frames=@([regex]::Matches($h,$stamp+
                    'BB_COOP_CLICK_QA_REMOTE_RENDER role=party_A tile=(-?\d+,-?\d+) pos=([-0-9.]+,[-0-9.]+)(?=<)') |
                    Where-Object {$_.Groups[1].Value -cge $first})
                $xy=@($frames|% {$_.Groups[2].Value}|Select-Object -Unique)
                $pos=@($frames|% {$_.Groups[3].Value}|Select-Object -Unique)
                if($g -cnotmatch ('BB_COOP_CLICK_QA_STOCK_ARRIVAL role=party_B tile='+[regex]::Escape($goal)+'(?=<)') -or
                    $goal -cnotin $xy -or $xy.Count -lt 2 -or $pos.Count -le $xy.Count){$ok=0}
                if($VerifyContractClick){
                    $accepted=[regex]::Match($g,$stamp+'BB_COOP_CONTRACT_CLICK_QA_NATIVE_PICKUP role=party_B id=[1-9]\d*(?=<)')
                    if(!$accepted.Success -or $accepted.Groups[1].Value -cgt $first){$ok=0}
                }
                if($VerifyTownClick){
                    $opened=[regex]::Match($g,$stamp+'BB_COOP_TOWN_QA_LOCAL_MODAL role=party_B shared=RUNNING(?=<)')
                    $closed=[regex]::Match($g,$stamp+'BB_COOP_TOWN_QA_STOCK_LEFT_AND_RUNNING role=party_B(?=<)')
                    $updates=@([regex]::Matches($h,$stamp+'COOP_RESOURCE_QA_NATIVE_UPDATE role=party_A[^<]*hourlyTick=true') |
                        Where-Object {$_.Groups[1].Value -cge $opened.Groups[1].Value -and $_.Groups[1].Value -cle $closed.Groups[1].Value})
                    if(!$opened.Success -or !$closed.Success -or $opened.Groups[1].Value -cge $closed.Groups[1].Value -or
                        $closed.Groups[1].Value -cgt $first -or $updates.Count -lt 1){$ok=0}
                }
            }
        }
        if($ok -eq 2 -and $VerifyNpcGuestEntry){
            $ha=[regex]::Match([string]$seenMotion.A,'BB_NPC_GUEST_QA_HOST_ADMITTED stock=(\d+) encounter=(\d+) opposingParties=2(?=<)')
            $gb=[regex]::Match([string]$seenMotion.B,'BB_NPC_GUEST_QA_LAUNCH stock=(\d+) encounter=(\d+) target=(\d+)(?=<)')
            $separate=[string]$seenMotion.B -match 'COOP_LOCATION_SIEGE_SPAWN_PASS role=party_B' -and
                       [string]$seenMotion.B -match 'Spawned Entity type "scripts/entity/tactical/humans/noble_footman"' -and
                       [string]$seenMotion.B -match 'Spawned Entity type "scripts/entity/tactical/enemies/bandit_thug"'
            if(!$ha.Success -or !$gb.Success -or $ha.Groups[1].Value -cne $gb.Groups[1].Value -or
                $ha.Groups[2].Value -cne $gb.Groups[2].Value -or !$separate){$ok=0}
            elseif($null -eq $npcSince){$npcSince=[DateTime]::UtcNow;$ok=0}
            elseif(([DateTime]::UtcNow-$npcSince).TotalSeconds -lt 8){$ok=0}
        }
        if($ok -eq 2){
            if($VerifyTrophyShadow -and (!$seenTrophy.A -or !$seenTrophy.B -or
                $seenTrophy.A.Board -cne $seenTrophy.B.Board -or $seenTrophy.A.Serial -ceq $seenTrophy.B.Serial)){
                throw 'Roles did not receive different items from the same confirmed trophy board.'
            }
            break
        }
        Start-Sleep -Milliseconds 400
    }while([DateTime]::UtcNow -lt $until)
    if($ok -ne 2){
        if($VerifyNpcGuestEntry){throw 'Cold NPC guest battle entry not witnessed; no automatic retry.'}
        throw 'Both resume processes did not verify the same saved battle.'
    }
    if($VerifyNpcGuestEntry){'BB_COOP_NPC_BATTLE_GUEST_COLD_PAIR=PASS'}
    if($VerifySoloDisk){'BB_COOP_SOLO_NATIVE_PAIRED_COLD_RESUME=PASS'}
if($QuietEconomy){'BB_COOP_COLD_RESUME_FOOD_BOTH=PASS'}
if($verifyInstalledSpeed){'BB_COOP_INSTALLED_COLD_SHARED_SPEED_ROLE_RATE_ONE=PASS'}
if($VerifyStockWorldClick){"BB_COOP_COLD_STOCK_MAP_CLICK_PAIR=PASS tiles=$($xy.Count) positions=$($pos.Count)"}
if($VerifyTownClick){'BB_COOP_STOCK_TOWN_LEAVE_GUEST_MAP_CLICK_PAIR=PASS'}
if($VerifyContractClick){'BB_COOP_STOCK_COURIER_ACCEPTANCE_GUEST_MAP_CLICK_PAIR=PASS'}
if($VerifyMarketTwoWay){'BB_COOP_STOCK_INSTALLED_MARKET_TWO_WAYS_PAIR=PASS'}
    "BB_PREVIEW_RESUME_ROLE_A=$($active.A.Path)"
    "BB_PREVIEW_RESUME_ROLE_B=$($active.B.Path)"
    if($VerifyInstalledV9Candidate){'BB_COOP_V9_INSTALLED_COLD_ROLES=PASS'}elseif($VerifyLiveMarketLedger){'BB_PREVIEW_PAIRED_MARKET_LEDGER_COLD=PASS'}elseif($VerifyMarketShadow){'BB_PREVIEW_PAIRED_MARKET_COLD=PASS'}elseif($VerifyMarketContractTrophyReceipt){'BB_COOP_AUTHORED_MARKET_CONTRACT_TROPHY_COLD=PASS'}elseif($VerifySharedContractTrophyReceipt){'BB_COOP_AUTHORED_CONTRACT_TROPHY_COLD=PASS'}elseif($VerifyLiveTrophyReceipt){'BB_COOP_LIVE_TROPHY_PAIRED_COLD=PASS'}elseif($VerifyTrophyShadow){'BB_PREVIEW_PAIRED_TROPHY_COLD=PASS'}elseif($VerifyRaidPayout){'BB_PREVIEW_PAIRED_RAID_RESUME_PAYOUT=PASS'}elseif($VerifyLatestRaid){'BB_PREVIEW_PAIRED_RAID_RESUME=PASS'}elseif($VerifyMapMotion){'BB_PREVIEW_PAIRED_RESUME_MOTION=PASS'}else{'BB_PREVIEW_PAIRED_RESUME=PASS'}
}finally{
    foreach($role in 'B','A'){
        if(!$active.ContainsKey($role)){continue}
        $r=$active[$role];$q=Get-Process -Id $r.Manifest.pid -ErrorAction SilentlyContinue
        $dll=Join-Path $r.Path 'bb-coop-bridge.dll'
        if($q -and $q.Path -ceq $r.Manifest.testExe -and @($q.Modules|Where-Object FileName -CEq $dll).Count -eq 1){
            $null=$q.CloseMainWindow()
            if(!$q.WaitForExit(7000)){Write-Warning 'The exact isolated role exit was not observed.'}
        }
    }
    if($null -eq $oldSecret){Remove-Item Env:\BBCOOP_SESSION_KEY -ErrorAction SilentlyContinue}else{$env:BBCOOP_SESSION_KEY=$oldSecret}
    if($form){$form.Close();$form.Dispose()}
    [IO.File]::WriteAllBytes($resume,$backup)
    $cleanup=@($motion)+$trophyFiles;if($payoutStaged){$cleanup+=@($payoutProbe)};if(!$packagedResume){$cleanup+=@($marker,$patch)}
    foreach($f in $cleanup){if(Test-Path -LiteralPath $f -PathType Leaf){Remove-Item -LiteralPath $f}}
}
