[CmdletBinding()]
param([string]$LocalArchive)
$ErrorActionPreference='Stop'
$layout=& (Join-Path $PSScriptRoot 'get_bbcoop_layout_qa.ps1')
$root=$layout.Build
$buildNode=Get-Item -LiteralPath $root
if(!$buildNode.PSIsContainer -or ($buildNode.Attributes -band [IO.FileAttributes]::ReparsePoint)){
    throw 'Only the ordinary local setup build folder is accepted.'
}
$archivePin='FD442ABB2D2E40A32D142E2EDC8371E2BABB1C19C55912AF005279C6D203485D'
$official='https://www.adammil.net/files/133/bbros.zip'
$byteLimit=1MB
if($LocalArchive){
    $item=Get-Item -LiteralPath $LocalArchive
    if($item.PSIsContainer -or $item.Length -gt $byteLimit -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){
        throw 'Expected the original bounded mod-kit release archive.'
    }
    $bytes=[IO.File]::ReadAllBytes($item.FullName)
}else{
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $client=[Net.Http.HttpClient]::new($handler)
    $client.Timeout=[TimeSpan]::FromSeconds(30)
    $limit=[Threading.CancellationTokenSource]::new([TimeSpan]::FromSeconds(30))
    try{
        $reply=$client.GetAsync($official,[Net.Http.HttpCompletionOption]::ResponseHeadersRead,$limit.Token).GetAwaiter().GetResult()
        try{
            if([int]$reply.StatusCode -ne 200 -or $reply.Content.Headers.ContentLength -gt $byteLimit){
                throw 'The verified tools release could not be retrieved.'
            }
            $raw=$reply.Content.ReadAsStream($limit.Token)
            $buffer=[byte[]]::new(32768)
            $memory=[IO.MemoryStream]::new()
            try{
                do{
                    $got=$raw.ReadAsync($buffer,0,$buffer.Length,$limit.Token).GetAwaiter().GetResult()
                    if($memory.Length + $got -gt $byteLimit){throw 'Tools archive exceeded its size limit.'}
                    if($got){$memory.Write($buffer,0,$got)}
                }while($got)
                $bytes=$memory.ToArray()
            }finally{$memory.Dispose();$raw.Dispose()}
        }finally{$reply.Dispose()}
    }finally{$limit.Dispose();$client.Dispose();$handler.Dispose()}
}
if([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]]$bytes)) -cne $archivePin){
    throw 'The mod-kit release hash differs; no tools were extracted.'
}
$expected=@{
    'bbsq.exe'='07BBD52B081ABF48340A158F746BA341F9EB5F87593A64F365436CF30915F959'
    'nutcracker.exe'='BB653588301DE0C099FC69430FC699DD875205D9E5262BF09D64E8EE1A63A9A6'
}
$stage=Join-Path $root ('setup-tools-'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -Path $stage -ItemType Directory
$memory=[IO.MemoryStream]::new([byte[]]$bytes,$false)
$zip=[IO.Compression.ZipArchive]::new($memory,[IO.Compression.ZipArchiveMode]::Read)
try{
    foreach($name in $expected.Keys){
        $item=$zip.GetEntry('bin/'+$name)
        if(!$item -or $item.Length -lt 100KB -or $item.Length -gt $byteLimit){throw 'The verified program is missing.'}
        $target=Join-Path $stage $name
        $reader=$item.Open()
        $file=[IO.File]::Open($target,[IO.FileMode]::CreateNew)
        try{$reader.CopyTo($file)}finally{$file.Dispose();$reader.Dispose()}
        if((Get-FileHash -LiteralPath $target).Hash -cne $expected[$name]){
            throw 'An extracted tool differs from the verified release.'
        }
    }
}finally{$zip.Dispose();$memory.Dispose()}
"BB_SETUP_TOOL_DIRECTORY=$stage"
