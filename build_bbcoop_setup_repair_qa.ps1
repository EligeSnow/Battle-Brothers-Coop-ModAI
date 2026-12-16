[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RuntimeDirectory)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$runtime=Get-Item -LiteralPath $RuntimeDirectory
if(!$runtime.PSIsContainer -or $runtime.Name -cne 'runtime' -or
   $runtime.Parent.Name -cnotmatch '^setup-powershell-[a-f0-9]{32}$' -or
   $runtime.Parent.Parent.FullName -cne $layout.Build){
    throw 'Select the local extraction of the reviewed Microsoft release.'
}
foreach($entry in $runtime,$runtime.Parent,$runtime.Parent.Parent){
    if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected runtime link.'}
}
$official=Join-Path $runtime.Parent.FullName 'PowerShell-7.6.11-win-x64.zip'
if((Get-FileHash -LiteralPath $official).Hash -cne '6BE9B24D7675E053209E4C7A388F01524D95C8EB083523B45EE40523D91A463A'){
    throw 'PowerShell archive mismatch.'
}
$out=Join-Path $layout.Build ('runtime-repair-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $out
$zip=Join-Path $out 'references.zip'
$public=[IO.Compression.ZipFile]::OpenRead($official)
$package=[IO.Compression.ZipFile]::Open($zip,[IO.Compression.ZipArchiveMode]::Create)
try{
    $refs=@($public.Entries|Where-Object FullName -cmatch '^ref/[A-Za-z0-9_.-]+\.dll$')
    if($refs.Count -ne 167){throw 'Reference assembly inventory mismatch.'}
    foreach($e in $refs){
        $reader=$e.Open()
        $writer=$package.CreateEntry($e.Name,[IO.Compression.CompressionLevel]::Optimal).Open()
        try{$reader.CopyTo($writer)}finally{$reader.Dispose();$writer.Dispose()}
    }
    foreach($name in 'LICENSE.txt','ThirdPartyNotices.txt'){
        $notice=$public.GetEntry($name)
        if(!$notice){throw 'Runtime notice missing.'}
        [IO.Compression.ZipFileExtensions]::ExtractToFile($notice,(Join-Path $out $name),$false)
    }
}finally{$public.Dispose();$package.Dispose()}
$exe=Join-Path $out 'Battle Brothers Co-op Repair.exe'
$license=Join-Path $out 'LICENSE.txt'
$notices=Join-Path $out 'ThirdPartyNotices.txt'
$csc=Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /codepage:65001 /target:winexe /platform:anycpu /reference:System.IO.Compression.dll /reference:System.Windows.Forms.dll `
    "/resource:$zip,BBCoop.PowerShellRef" "/resource:$license,BBCoop.PowerShellLicense" `
    "/resource:$notices,BBCoop.PowerShellThirdPartyNotices" "/out:$exe" (Join-Path $PSScriptRoot 'src\tools\bbcoop_setup_repair_qa.cs')
if($LASTEXITCODE -ne 0){throw 'Repair build failed.'}
"BB_RUNTIME_REPAIR_EXE=$exe"