[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory)][string]$Mod,[switch]$DryRun)
$ErrorActionPreference='Stop'
$root=Get-Item -LiteralPath (Resolve-Path -LiteralPath $Mod).ProviderPath
if(!$root.PSIsContainer -or $root.Name -cne 'mod' -or
   $root.Parent.Name -cnotmatch '^[0-9]{8}-[0-9]{6}-[AB]-[a-f0-9]{8}$' -or
   $root.Parent.Parent.Name -cne 'role-qa'){
    throw 'Resource witness may stage only into a disposable role-qa mod.'
}
$f=Get-Item -LiteralPath (Join-Path $root.FullName 'scripts/states/world_state.nut')
for($i=$f;$i;$i=if($i -is [IO.FileInfo]){$i.Directory}else{$i.Parent}){
    if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected resource stage path.'}
}
$s=[IO.File]::ReadAllText($f.FullName).Replace([string][char]13,'')
if($s.IndexOf('function coopLivePreviewWorld(') -lt 0 -or $s.IndexOf('CoopResourceObservationQA') -ge 0){
    throw 'Expected an uninstrumented v9 co-op world.'
}
function Replace-One([string]$Old,[string]$New){
    if([regex]::Matches($script:s,[regex]::Escape($Old)).Count -ne 1){throw "Resource witness seam missing: $Old"}
    $script:s=$script:s.Replace($Old,$New)
}
$tab2=([string][char]9)*2
$tab3=([string][char]9)*3
$newline=[string][char]10
$a=$tab2+'this.coopUpdateMapClockAndCompany(rootCold);'
$b=@($a,($tab2+'if (!("CoopResourceObservationQA" in rootCold))'),
    ($tab3+'rootCold.CoopResourceObservationQA <- this.new("scripts/coop_world_resource_observation_qa");'),
    ($tab2+'rootCold.CoopResourceObservationQA.frame(this,rootCold);')) -join $newline
Replace-One $a $b
$a=$tab3+'this.m.Assets.update(this);'
$b=@(($tab3+'rootCold.CoopResourceObservationQA.before(this,rootCold);'),$a,
    ($tab3+'rootCold.CoopResourceObservationQA.after(this,rootCold);')) -join $newline
Replace-One $a $b
if($DryRun){
    "BB_COOP_RESOURCE_STAGE_DRY=PASS nativeUpdates=$([regex]::Matches($s,'this[.]m[.]Assets[.]update[(]this[)];').Count)"
    return
}
$module='coop_world_resource_observation_qa.nut'
$to=Join-Path $root.FullName "scripts/$module"
if(Test-Path -LiteralPath $to){throw 'Resource witness already staged.'}
if($PSCmdlet.ShouldProcess($root.FullName,'Add disposable read-only resource witness')){
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "src/scripts/$module") -Destination $to
    [IO.File]::WriteAllText($f.FullName,$s)
}
