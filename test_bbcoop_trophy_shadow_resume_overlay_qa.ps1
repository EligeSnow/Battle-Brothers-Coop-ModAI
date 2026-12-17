[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Mod)
$ErrorActionPreference='Stop'
$r=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if($r.Name -cne 'mod' -or $r.Parent.Parent.Name -cne 'role-qa' -or
   $r.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $r.Parent.Parent.Parent.Parent.Parent.Name -cnotmatch '^Battle Brothers Co-op GUI regression [a-f0-9]{32}$'){
    throw 'Only an isolated QA role can check a cold trophy receipt.'
}
$world=Join-Path $r.FullName 'scripts\states\world_state.nut'
foreach($p in @($world,(Split-Path -Parent $world),$r.FullName)){
    if((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint){
        throw 'Redirected trophy witness path.'
    }
}
$s=[IO.File]::ReadAllText($world).Replace([string][char]13,'')
$a=@'
		root.CoopPreviewResumed <- true;
'@
$b=@'
		local witness=this.new("scripts/coop_item_claim_cold_witness");
		local commands=this.new("scripts/coop_item_claim_wire");
		local receipt=witness.check(this.World.Statistics.getFlags(),this.World.Assets.getStash(),
			root.coopNativeSessionSeed(),role,commands);
		if(receipt==null) throw "COOP_TROPHY_COLD_QA_RECEIPT_OR_ITEM";
		this.logInfo("COOP_TROPHY_COLD_CONFIRMED role="+role+" board="+receipt.Board+" serial="+receipt.Serial);
		root.CoopPreviewResumed <- true;
'@
$a=$a.Replace([string][char]13,'');$b=$b.Replace([string][char]13,'')
if([regex]::Matches($s,[regex]::Escape($a)).Count -ne 1){throw 'Missing cold shadow witness seam.'}
foreach($name in @('coop_item_claim_cold_witness.nut','coop_item_claim_wire.nut')){
    $src=Join-Path $PSScriptRoot "src\scripts\$name"
    $dst=Join-Path $r.FullName "scripts\$name"
    if((Get-Item -LiteralPath $src).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected trophy witness source.'}
    [IO.File]::Copy($src,$dst,$false)
}
[IO.File]::WriteAllText($world,$s.Replace($a,$b))
