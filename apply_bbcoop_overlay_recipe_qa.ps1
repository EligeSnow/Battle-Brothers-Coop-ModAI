[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$StockDirectory,
    [Parameter(Mandatory=$true)][string]$Recipe
)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$build=$layout.Build
function RegularItem([string]$Path) {
    $i=Get-Item -LiteralPath $Path
    $node=$i
    while($node){
        if($node.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Redirected recipe path is not accepted.'}
        $node=if($node -is [IO.FileInfo]){$node.Directory}else{$node.Parent}
    }
    $i
}
$manifestFile=RegularItem $Recipe
$stock=RegularItem $StockDirectory
if($manifestFile.PSIsContainer -or $manifestFile.Length -gt 2MB -or
   $manifestFile.DirectoryName -cne $build -or $manifestFile.Name -cnotmatch '^overlay-recipe-[a-f0-9]{32}\.json$' -or
   !$stock.PSIsContainer -or $stock.Parent.FullName -cne $build -or $stock.Name -cnotmatch '^setup-local-stock-[a-f0-9]{32}$'){
    throw 'Only the approved local generated inputs are accepted.'
}
$utf8=[Text.UTF8Encoding]::new($false,$true)
$recipeText=[IO.File]::ReadAllText($manifestFile.FullName,$utf8)
$manifest=ConvertFrom-Json -InputObject $recipeText -AsHashtable
$layers=@('campaign-peer-watch-mod','campaign-variable-roster-mod','campaign-result-rejoin-mod','campaign-save-roundtrip-mod')
$nativePath='^scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut$'
$projectPath='^src/scripts/[A-Za-z0-9_-]+\.nut$'
$endings=@{none='';crlf="`r`n";lf="`n";cr="`r"}
$outputs=[Collections.Generic.List[object]]::new()
$cache=@{}
if($manifest.version -ne 1 -or $manifest.overlays.Count -ne $layers.Count){throw 'Unknown recipe layout.'}
foreach($layer in $layers){
    $entries=$manifest.overlays[$layer]
    if(!$entries -or $entries.Count -gt 64){throw 'Invalid script count.'}
    foreach($name in $entries.Keys){
        $row=$entries[$name];$where=$row.from[1]
        if($name -cnotmatch $nativePath -or $row.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $row.base_sha256 -cnotmatch '^[a-f0-9]{64}$'){
            throw 'Unexpected script path or hash.'
        }
        switch -CaseSensitive ($row.from[0]){
            'game'{if($where -cnotmatch $nativePath){throw 'Unexpected original path.'};$origin=Join-Path $stock.FullName $where}
            'project'{if($where -cnotmatch $projectPath){throw 'Unexpected source path.'};$origin=Join-Path $PSScriptRoot $where}
            'empty'{if($where -cne ''){throw 'Unexpected empty path.'};$origin=''}
            default{throw 'Unexpected script origin.'}
        }
        if(!$cache.ContainsKey($origin)){
            if($origin){
                $f=RegularItem $origin
                if($f.PSIsContainer -or $f.Length -gt 2MB){throw 'Unexpected original script size.'}
                $bytes=[IO.File]::ReadAllBytes($f.FullName)
            }else{$bytes=[byte[]]::new(0)}
            $text=$utf8.GetString($bytes)
            $rows=[Collections.Generic.List[string]]::new()
            foreach($line in [regex]::Matches($text,'([^\r\n]*)(\r\n|\n|\r|$)')){
                if($line.Length){$rows.Add($line.Groups[1].Value)}
            }
            $cache[$origin]=@{Rows=$rows;Sha=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]]$bytes)).ToLowerInvariant()}
        }
        $entry=$cache[$origin]
        if($entry.Sha -cne $row.base_sha256){throw "Original file differs: $name"}
        $sb=[Text.StringBuilder]::new()
        foreach($op in $row.ops){
            if($op[0] -ceq 'insert' -and $op.Count -eq 2 -and $op[1] -is [string]){
                $null=$sb.Append($op[1])
            }elseif($op[0] -ceq 'ref' -and $op.Count -eq 4 -and $op[1] -is [long] -and $op[2] -is [long] -and
                    $op[1] -ge 0 -and $op[2] -gt 0 -and $op[1] -lt $entry.Rows.Count -and $op[2] -le $entry.Rows.Count-$op[1] -and
                    $op[3] -cin @('none','crlf','lf','cr')){
                for($i=$op[1];$i -lt ($op[1]+$op[2]);$i++){
                    $null=$sb.Append($entry.Rows[[int]$i]).Append($endings[$op[3]])
                }
            }elseif($op[0] -ceq 'indent_ref' -and $op.Count -eq 5 -and $op[1] -is [long] -and
                    $op[1] -ge 0 -and $op[1] -lt $entry.Rows.Count -and $op[2] -is [string] -and $op[3] -is [string] -and
                    $op[2] -cmatch '^[ \t]{0,256}\z' -and $op[3] -cmatch '^[ \t]{0,256}\z' -and $op[4] -cin @('none','crlf','lf','cr')){
                $line=$entry.Rows[[int]$op[1]].Trim([char[]]@(' ',"`t"))
                $null=$sb.Append($op[2]).Append($line).Append($op[3]).Append($endings[$op[4]])
            }else{throw "Unknown or invalid patch instruction in $name"}
            if($sb.Length -gt 2MB){throw 'Expanded text exceeded limits.'}
        }
        $bytes=$utf8.GetBytes($sb.ToString())
        if($bytes.Length -gt 2MB -or [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant() -cne $row.sha256){
            throw "Reconstructed file differs: $name"
        }
        $outputs.Add(@{Relative=(Join-Path $layer $name);Bytes=$bytes})
    }
}
$destination=Join-Path $build ('overlay-reproduced-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $destination
foreach($file in $outputs){
    $path=Join-Path $destination $file.Relative
    $null=New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force
    $handle=[IO.File]::Open($path,[IO.FileMode]::CreateNew)
    try{$handle.Write($file.Bytes,0,$file.Bytes.Length)}finally{$handle.Dispose()}
}
"BB_REPRODUCED_OVERLAYS=$destination"
"BB_SETUP_RECIPE_APPLY=PASS $($outputs.Count) exact scripts; Python not required"
