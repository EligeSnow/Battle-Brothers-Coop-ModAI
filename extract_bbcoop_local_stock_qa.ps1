[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$GameArchive,
    [Parameter(Mandatory=$true)][string]$Recipe,
    [Parameter(Mandatory=$true)][string]$ToolDirectory,
    [Parameter(Mandatory=$true)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
function FilePin([string]$Path,[string]$Hash) {
    $file=Get-Item -LiteralPath $Path
    if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       (Get-FileHash -LiteralPath $file.FullName).Hash -cne $Hash){throw 'Unexpected or redirected pinned dependency.'}
    $file.FullName
}
$archive=FilePin $GameArchive '1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E'
$bbsq=FilePin (Join-Path $ToolDirectory 'bbsq.exe') '07BBD52B081ABF48340A158F746BA341F9EB5F87593A64F365436CF30915F959'
$nut=FilePin (Join-Path $ToolDirectory 'nutcracker.exe') 'BB653588301DE0C099FC69430FC699DD875205D9E5262BF09D64E8EE1A63A9A6'
$recipeFile=Get-Item -LiteralPath $Recipe
if($recipeFile.PSIsContainer -or $recipeFile.Length -gt 2MB -or
   ($recipeFile.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid local overlay recipe.'}
$plan=Get-Content -LiteralPath $recipeFile.FullName -Raw | ConvertFrom-Json -AsHashtable
if($plan.version -ne 1 -or $plan.overlays.Count -ne 4){throw 'Unknown setup recipe format.'}
$expected=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
foreach($overlay in $plan.overlays.Values){
    foreach($row in $overlay.Values){
        if($row.from[0] -cne 'game'){continue}
        $path=$row.from[1];$hash=$row.base_sha256
        if($path -cnotmatch '^scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut$' -or
           $hash -cnotmatch '^[a-f0-9]{64}$' -or ($expected.ContainsKey($path) -and $expected[$path] -cne $hash)){
            throw 'Unexpected stock script in the recipe.'
        }
        $expected[$path]=$hash
    }
}
if($expected.Count -lt 1 -or $expected.Count -gt 16){throw 'Unexpected number of original scripts.'}
if(![IO.Path]::IsPathFullyQualified($OutputDirectory) -or (Test-Path -LiteralPath $OutputDirectory)){
    throw 'Select an unused absolute local output directory.'
}
$out=[IO.Path]::GetFullPath($OutputDirectory)
$parent=Get-Item -LiteralPath (Split-Path -Parent $out)
for($d=$parent;$null -ne $d;$d=$d.Parent){
    if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected staging is not supported.'}
}
$stage=Join-Path $parent.FullName ('.bbcoop-script-stage-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $stage
$zip=[IO.Compression.ZipFile]::OpenRead($archive)
try{
    foreach($path in $expected.Keys){
        $cnut=$path.Substring(0,$path.Length-3)+'cnut'
        $entry=$zip.GetEntry($cnut)
        if(!$entry -or $entry.Length -le 0 -or $entry.Length -gt 1MB){throw 'Original archive structure differed.'}
        $tmp=Join-Path $stage ([Guid]::NewGuid().ToString('N')+'.cnut')
        $src=$entry.Open()
        $file=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew)
        try{$src.CopyTo($file)}finally{$file.Dispose();$src.Dispose()}
        $null=& $bbsq '-d' $tmp
        if($LASTEXITCODE -ne 0){throw 'The pinned mod tool could not read a script.'}
        $dest=Join-Path $stage $path.Replace('/','\')
        $null=New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force
        $psi=[Diagnostics.ProcessStartInfo]::new($nut)
        $psi.UseShellExecute=$false
        $psi.CreateNoWindow=$true
        $psi.RedirectStandardOutput=$true
        $psi.ArgumentList.Add($tmp)
        $process=[Diagnostics.Process]::Start($psi)
        $file=[IO.File]::Open($dest,[IO.FileMode]::CreateNew)
        try{
            $copy=$process.StandardOutput.BaseStream.CopyToAsync($file)
            if(!$process.WaitForExit(30000)){ $process.Kill(); throw 'Reading a stock script timed out.' }
            $copy.GetAwaiter().GetResult()
            if($process.ExitCode -ne 0 -or $file.Length -gt 2MB){throw 'Unexpected script output.'}
        }finally{$file.Dispose();$process.Dispose()}
        if((Get-FileHash -LiteralPath $dest).Hash.ToLowerInvariant() -cne $expected[$path]){
            throw "Local original script differs: $path"
        }
        Remove-Item -LiteralPath $tmp
    }
}finally{$zip.Dispose()}
[IO.Directory]::Move($stage,$out)
"BB_SETUP_STOCK_EXTRACT=PASS $($expected.Count) exact local scripts; archive unchanged"
