[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod,[Parameter(Mandatory=$true)][string]$StockEvent,[switch]$Exercise)
$ErrorActionPreference='Stop'
function Checked([string]$Path) {
    $file=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Path).ProviderPath
    for($i=$file;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
        if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected contract UI path.'}
    }
    $file
}
$r=Checked $Mod
if(!$r.PSIsContainer -or $r.Name -cne 'mod' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated generated BB role can stage this preview of the live contract menu.'
}
$input=Checked $StockEvent
if($input.PSIsContainer -or $input.Length -gt 40KB -or
   (Get-FileHash -LiteralPath $input.FullName).Hash -cne '2A005426D2DCF5A9C1D9008F9BB0E3AEC8D6BFA65A0C47729C67D3CFC05A6F09'){
    throw 'Unexpected pinned stock event script.'
}
$world=Checked (Join-Path $r.FullName 'scripts\states\world_state.nut')
$event=Join-Path $r.FullName 'scripts\ui\screens\world\world_event_screen.nut'
if(Test-Path -LiteralPath $event){throw 'Existing event override in this role.'}
function Swap([string]$s,[string]$a,[string]$b){
    $a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
    if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Unexpected exact contract menu seam.'}
    return $s.Replace($a,$b)
}
$e=[IO.File]::ReadAllText($input.FullName).Replace([string][char]13,'')
$a=@'
	function onButtonPressed( _buttonID )
	{
'@
$b=@'
	function onButtonPressed( _buttonID )
	{
		local root=this.getroottable();
		if ("CoopLiveContractView" in root)
		{
			local stock=this.coopStockEventButton;
			local manager=this.World.Contracts.processInput;
			return root.CoopLiveContractView.press(this,_buttonID,stock,manager);
		}
		return this.coopStockEventButton(_buttonID);
	}

	function coopStockEventButton( _buttonID )
	{
'@
$e=Swap $e $a $b
$a=@'
	function onScreenHidden()
	{
'@
$b=@'
	function onScreenHidden()
	{
		local root=this.getroottable();
		if ("CoopLiveContractView" in root) root.CoopLiveContractView.hidden(this);
'@
$e=Swap $e $a $b
$a=@'
		return result;
'@
$b=@'
		local root=this.getroottable();
		return "CoopLiveContractView" in root ? root.CoopLiveContractView.render(this,result,_event):result;
'@
$e=Swap $e $a $b
$w=[IO.File]::ReadAllText($world.FullName).Replace([string][char]13,'')
$a=@'
		this.coopUpdateMapClockAndCompany(rootCold);
'@
$b=@'
		this.coopUpdateMapClockAndCompany(rootCold);
		if (this.coopLivePreviewWorld(rootCold) &&
			rootCold.coopNativeWorldPhase()=="WORLD" &&
			rootCold.coopNativePeerLink()=="LIVE" &&
			"coopNativeArmApplicationLane" in rootCold)
		{
			if (!("CoopLiveApplicationMux" in rootCold))
			{
				local mux=this.new("scripts/coop_live_application_mux");
				if (mux.configure(rootCold)) rootCold.CoopLiveApplicationMux <- mux;
			}
			if (!("CoopLiveContractView" in rootCold) && "CoopLiveApplicationMux" in rootCold &&
				rootCold.CoopLiveApplicationMux.ready())
			{
				local wire=this.new("scripts/coop_contract_live_transport"),
					control=this.new("scripts/coop_shared_bandit_ui_controller"),
					view=this.new("scripts/coop_contract_event_view");
				local labels={Invite="Invite partner", Select="Match partner's contract",
					Accept="Accept as a shared contract"};
				local refresh=function(screen,item) {
					if(screen.m.JSHandle!=null && screen.isVisible() && !screen.isAnimating())
						screen.m.JSHandle.asyncCall("loadEvent",screen.convertEventToUIData(item));
				};
				if(wire.setup(rootCold,rootCold.CoopLiveApplicationMux) &&
					control.attach(rootCold,this.World,wire,true) && view.attach(control,rootCold,refresh,labels))
				{
					rootCold.CoopLiveContractView <- view;
					this.logInfo("COOP_LIVE_CONTRACT_MENU_READY role="+rootCold.coopNativeLocalPartyId());
				}
			}
		}
		if ("CoopLiveContractView" in rootCold && this.isVisible() && !this.isInLoadingScreen())
			rootCold.CoopLiveContractView.tick(this.getEventScreen());
'@
$w=Swap $w $a $b
if($Exercise){
    $tick='rootCold.CoopLiveContractView.tick(this.getEventScreen());'
    $driver=@'
rootCold.CoopLiveContractView.tick(this.getEventScreen());
		if ("CoopLiveContractView" in rootCold && "CoopScopedNative" in rootCold &&
			rootCold.CoopScopedNative!=null && "Checkpoint" in rootCold.CoopScopedNative &&
			rootCold.CoopScopedNative.Checkpoint.Done && this.isVisible() && !this.isInLoadingScreen())
		{
			if (!("CoopLiveContractMenuProbe" in rootCold))
			{
				local p=this.new("scripts/coop_contract_menu_live_probe");
				if (!p.start(this.World,"contract.drive_away_bandits,66,100,R,73,85"))
					throw "COOP_LIVE_CONTRACT_MENU_QA_NO_NATURAL_OFFER";
				rootCold.CoopLiveContractMenuProbe <- p;
			}
			rootCold.CoopLiveContractMenuProbe.tick(rootCold,this);
		}
'@
    $w=Swap $w $tick $driver
}
$modules=@('coop_live_application_mux.nut','coop_contract_live_transport.nut','coop_contract_event_view.nut',
    'coop_shared_bandit_ui_controller.nut','coop_shared_bandit_contract.nut','coop_shared_bandit_contract_wire.nut',
    'coop_shared_bandit_acceptance.nut','coop_shared_bandit_event_overlay.nut',
    'coop_shared_bandit_application_provider.nut','coop_location_encounter_plan.nut')
if($Exercise){$modules+=@('coop_contract_menu_live_probe.nut','coop_shared_bandit_bootstrap_qa.nut')}
$copy=@()
foreach($name in $modules){
    $from=Checked (Join-Path $PSScriptRoot "src\scripts\$name")
    $to=Join-Path $r.FullName "scripts\$name"
    if(Test-Path -LiteralPath $to){
        $existing=Checked $to
        if((Get-FileHash -LiteralPath $from.FullName).Hash -cne (Get-FileHash -LiteralPath $existing.FullName).Hash){
            throw 'Generated role already has a differing contract module.'
        }
    }else{
        $copy+=@{From=$from.FullName;To=$to}
    }
}
$parent=Split-Path -Parent $event
if(!(Test-Path -LiteralPath $parent)){[IO.Directory]::CreateDirectory($parent)|Out-Null}
if((Checked $parent).FullName -cne $parent){throw 'Unexpected event output directory.'}
foreach($item in $copy){[IO.File]::Copy($item.From,$item.To,$false)}
[IO.File]::WriteAllText($event,$e)
[IO.File]::WriteAllText($world.FullName,$w)
'BB_COOP_LIVE_CONTRACT_MENU_STAGE=PASS pinned_stock_ui'
