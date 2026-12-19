[CmdletBinding()]
param([Parameter(Mandatory)][string]$Mod,[switch]$GuestAuthor,[switch]$EndKeys,[switch]$KeepInstalled,[switch]$DryRun)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or $r.Parent.Name -cnotmatch '^\d{8}-\d{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Hotkey test requires a disposable Battle Brothers role.'
}
$f=Get-Item -LiteralPath (Join-Path $r.FullName 'scripts\states\tactical_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected tactical test script'}
}
function One($s,$a,$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw "Missing exact hotkey probe seam: $a"}
    $s.Replace($a,$b)
}
$t=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
# The installed-only tests must leave the package callback unchanged.
if(!$KeepInstalled){
$t=One $t @'
	function onDialogHidden()
	{
		this.m.MenuStack.pop();
	}
'@ @'
	function onDialogHidden()
	{
        if(this==null || this.m.MenuStack==null) return;
		this.m.MenuStack.pop();
	}
'@
}
$a='				state.Enemies <- enemies;'
$b=@'
				state.Enemies <- enemies;
                state.WaitKeyBench <- {Owner="party_A",Actor=null,Before=null,Sent=false,Done=false,At=null};
'@
$t=One $t $a $b
$a='							foreach(skill in ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
$b=@'
                            local test=state.WaitKeyBench;
                            if(!test.Done && !test.Sent && test.Actor!=null &&
                               current.getID()==test.Actor && state.Role==test.Owner && !this.isInputLocked())
                            {
                                if(current.getActionPoints()!=test.Before || current.isWaitActionSpent())
                                    throw "BB_COOP_WAIT_KEY_TEST_ACTOR_CHANGED";
                                local key={function getState(){return 0;},function getKey(){return 39;},
                                    function getModifier(){return 0;}};
                                this.onKeyInput(key);
                                if(controls.pending()!=null && controls.pending().Kind=="wait")
                                {
                                    test.Sent=true;
                                    sent=true;
                                    this.logInfo("BB_COOP_WAIT_KEY_AFTER_MOVE_INPUT role="+state.Role+" ap="+test.Before);
                                }
                                else if(test.At==null)
                                {
                                    test.At=this.Time.getRealTimeF();
                                    this.logWarning("BB_COOP_WAIT_KEY_TEST_INPUT_REFUSED role="+state.Role+" ap="+test.Before);
                                }
                            }
							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
$t=One $t $a $b
$a='					if (outcome != null)'
$b=@'
                    if(outcome!=null)
                    {
                        local test=state.WaitKeyBench;
                        if(outcome.Kind=="turn" && "Round" in outcome.After &&
                            outcome.After.Actor.getID()==outcome.Order.Query.Actor.getID())
                            this.logInfo("BB_COOP_WAIT_KEY_SAME_ACTOR_NEW_ROUND role="+state.Role+
                                " round="+outcome.After.Round+" epoch="+outcome.After.Epoch);
                        if(outcome.Kind=="move" && test.Actor==null && outcome.Order.Query.Owner==test.Owner)
                        {
                            test.Actor=outcome.Order.Query.Actor.getID();
                            test.Before=outcome.After.AP;
                        }
                        if(outcome.Kind=="wait" && !test.Done && outcome.Order.Query.Owner==test.Owner &&
                            outcome.Order.Query.Actor.getID()==test.Actor)
                        {
                            if(!outcome.Order.Query.Actor.isWaitActionSpent() ||
                                outcome.Order.Query.Actor.getActionPoints()!=test.Before)
                                throw "BB_COOP_WAIT_KEY_TEST_RESULT_CHANGED";
                            test.Done=true;
                            this.logInfo("BB_COOP_WAIT_KEY_AFTER_MOVE_PASS role="+state.Role+" actor="+test.Owner+
                                " ap="+test.Before+" active="+outcome.After.Owner+":"+outcome.After.Slot+
                                " epoch="+outcome.After.Epoch);
                        }
                    }
					if (outcome != null)
'@
$t=One $t $a $b
if($EndKeys){
    if($GuestAuthor){throw 'Use the host for the independent F/R test'}
    $t=One $t 'state.WaitKeyBench <- {Owner="party_A",Actor=null,Before=null,Sent=false,Done=false,At=null};' @'
                state.WaitKeyBench <- {Owner="party_A",Actor=null,Before=null,Sent=false,Done=true,At=null};
                state.EndKeyBench <- {Phase=0,Actor=null,Epoch=null,GuestAction=false};
'@
    $a='							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])'
    $b=@'
                            local seq=state.EndKeyBench;
                            if(!sent && state.Role=="party_A" && current.isPlayerControlled())
                            {
                                if(seq.Phase==20)
                                {
                                    sent=true; // no auto-end while the native R confirmation is open
                                    if(this.DialogScreen.isVisible() && !this.DialogScreen.isAnimating())
                                    {
                                        this.DialogScreen.onOkPressed();
                                        if(controls.pending()!=null && controls.pending().Kind=="turn")
                                        {
                                            seq.Phase=3;
                                            this.logInfo("BB_COOP_F_R_INPUT role=party_A key=28 epoch="+seq.Epoch);
                                        }
                                        else
                                        {
                                            seq.Phase=90;
                                            this.logWarning("BB_COOP_F_R_CONFIRM_WITHOUT_ORDER");
                                        }
                                    }
                                }
                                else if(seq.Phase==0 || seq.Phase==2)
                                {
                                    if(this.isInputLocked()) sent=true;
                                    else
                                    {
                                        local keyCode=seq.Phase==0?16:28;
                                        local key={getKey=function(){return keyCode;},function getState(){return 0;},
                                            function getModifier(){return 0;}};
                                        seq.Actor=current.getID();seq.Epoch=controls.m.Ctx.Gate.m.LastEpoch;
                                        this.onKeyInput(key);
                                        if(seq.Phase==2 && controls.pending()==null)
                                        {
                                            seq.Phase=20;
                                            sent=true;
                                        }
                                        else if(controls.pending()!=null && controls.pending().Kind=="turn")
                                        {
                                            seq.Phase++;
                                            sent=true;
                                            this.logInfo("BB_COOP_F_R_INPUT role=party_A key="+keyCode+" epoch="+seq.Epoch);
                                        }
                                    }
                                }
                            }
							foreach(skill in sent ? [] : ["actives.thrust","actives.chop","actives.slash","actives.stab"])
'@
    $t=One $t $a $b
    $a='                    if(outcome!=null)'
    $b=@'
                    if(outcome!=null)
                    {
                        local seq=state.EndKeyBench, q=outcome.Order==null?null:outcome.Order.Query;
                        if(q!=null && outcome.Kind=="turn" && q.Owner==state.EndKeyBench.Owner)
                        {
                            // The guest replica does not originate the hotkey,
                            // but sees the same first and second host turn commits.
                            if(seq.Phase==0 && state.Role=="party_B") {seq.Phase=1;seq.Actor=q.Actor.getID();seq.Epoch=q.Epoch;}
                            else if(seq.Phase==2 && state.Role=="party_B") {seq.Phase=3;seq.Actor=q.Actor.getID();seq.Epoch=q.Epoch;}
                            if((seq.Phase==1 || seq.Phase==3) && q.Actor.getID()==seq.Actor && q.Epoch==seq.Epoch)
                            {
                                local used=seq.Phase==1?"F":"R";
                                seq.Phase++;
                                this.logInfo("BB_COOP_F_R_PASS role="+state.Role+" key="+used+
                                    " next="+outcome.After.Owner+":"+outcome.After.Slot+" epoch="+outcome.After.Epoch);
                            }
                        }
                        if(q!=null && seq.Phase>=4 && !seq.GuestAction && q.Owner=="party_B" &&
                           (outcome.Kind=="move" || outcome.Kind=="melee"))
                        {
                            seq.GuestAction=true;
                            this.logInfo("BB_COOP_R_GUEST_STILL_ACTS role="+state.Role+" kind="+outcome.Kind);
                        }
                    }
                    if(outcome!=null)
'@
    $b=$b.Replace('q.Owner==state.EndKeyBench.Owner','q.Owner=="party_A"').Replace('local seq=state.EndKeyBench, q=outcome.Order==null?null:outcome.Order.Query;',
        'local seq=state.EndKeyBench, q="Order" in outcome && outcome.Order!=null?outcome.Order.Query:null;')
    $t=One $t $a $b
}
if($GuestAuthor){$t=One $t 'state.WaitKeyBench <- {Owner="party_A"' 'state.WaitKeyBench <- {Owner="party_B"'}
$copies=@{}
foreach($name in @('coop_scoped_turn_handoff.nut','coop_scoped_player_controls.nut','coop_scoped_action_channel.nut')){
    if($KeepInstalled){continue}
    $from=Get-Item -LiteralPath (Join-Path $PSScriptRoot ('src\scripts\'+$name))
    $dst=Get-Item -LiteralPath (Join-Path $r.FullName ('scripts\'+$name))
    foreach($file in @($from,$dst)){
        for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
            if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected hotkey test module'}
        }
    }
    $copies[$dst.FullName]=[IO.File]::ReadAllBytes($from.FullName)
}
if($DryRun){'BB_COOP_WAIT_KEY_OVERLAY_DRY=PASS no_write';return}
foreach($dst in $copies.Keys){[IO.File]::WriteAllBytes($dst,$copies[$dst])}
[IO.File]::WriteAllText($f.FullName,$t)
'BB_COOP_WAIT_KEY_OVERLAY_STAGE=PASS no_input_injection'
