$ErrorActionPreference = 'Stop'
$revision = '3a667e7e53b2dc2256ff362cb9b32a6f2c460029'
$repo = 'https://huggingface.co/rupeshs/flux3-image-klein-int4-ov'
$modelDir = Join-Path $PSScriptRoot '..\models\flux3-image-klein-int4-ov'
$partsDir = Join-Path $PSScriptRoot 'download-parts'
$chunkSize = 16MB
$treeUrl = "https://huggingface.co/api/models/rupeshs/flux3-image-klein-int4-ov/tree/${revision}?recursive=true"
$files = Invoke-RestMethod $treeUrl -TimeoutSec 25
$parts = foreach ($file in $files | Where-Object { $_.type -eq 'file' }) {
    $target = Join-Path $modelDir $file.path
    if ((Test-Path -LiteralPath $target) -and (Get-Item -LiteralPath $target).Length -eq $file.size) {
        continue
    }
    $partFolder = Join-Path $partsDir ($file.path.Replace('/', '_'))
    New-Item -ItemType Directory -Path $partFolder -Force | Out-Null
    for ($offset = 0L; $offset -lt $file.size; $offset += $chunkSize) {
        $end = [Math]::Min($offset + $chunkSize, [long]$file.size) - 1
        [pscustomobject]@{
            Key = $file.path
            Size = [long]$file.size
            Offset = $offset
            End = $end
            Part = Join-Path $partFolder ("{0:D12}.part" -f $offset)
            Target = $target
            Hash = $file.lfs.oid
        }
    }
}

$parts | ForEach-Object -ThrottleLimit 16 -Parallel {
    $ErrorActionPreference = 'Stop'
    $part = $_
    $length = $part.End - $part.Offset + 1
    if ((Test-Path -LiteralPath $part.Part) -and (Get-Item -LiteralPath $part.Part).Length -eq $length) { return }
    $temp = "$($part.Part).download"
    $uri = "$using:repo/resolve/$using:revision/$($part.Key)?download=true&part=$($part.Offset)"
    $expected = "bytes $($part.Offset)-$($part.End)/$($part.Size)"
    for ($attempt = 1; $attempt -le 4; $attempt++) {
        try {
            $response = Invoke-WebRequest -Uri $uri -Headers @{ Range = "bytes=$($part.Offset)-$($part.End)" } `
                -OutFile $temp -PassThru -ConnectionTimeoutSeconds 20 -OperationTimeoutSeconds 45 -ProgressAction SilentlyContinue
            if ((Get-Item -LiteralPath $temp).Length -ne $length) { throw "Incorrect length for $($part.Key) $expected" }
            if ($length -lt $part.Size -and ($response.Headers['Content-Range'] -join '') -ne $expected) {
                throw "Incorrect range for $($part.Key) $expected"
            }
            Move-Item -LiteralPath $temp -Destination $part.Part -Force
            break
        } catch {
            if ($attempt -eq 4) { throw }
            Start-Sleep -Seconds $attempt
        }
    }
}

foreach ($group in ($parts | Group-Object Key)) {
    $ordered = $group.Group | Sort-Object Offset
    $item = $ordered[0]
    New-Item -ItemType Directory -Path (Split-Path $item.Target -Parent) -Force | Out-Null
    $temp = "$($item.Target).assembled"
    $assembled = [IO.File]::Create($temp)
    try {
        foreach ($part in $ordered) {
            if ((Get-Item -LiteralPath $part.Part).Length -ne ($part.End - $part.Offset + 1)) {
                throw "Incomplete part $($part.Part)"
            }
            $stream = [IO.File]::OpenRead($part.Part)
            try { $stream.CopyTo($assembled) } finally { $stream.Dispose() }
        }
    } finally { $assembled.Dispose() }
    if ($item.Hash -and (Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash -ne $item.Hash) {
        throw "SHA256 mismatch for $($item.Key)"
    }
    Move-Item -LiteralPath $temp -Destination $item.Target -Force
    Write-Output "Verified $($item.Key) ($($item.Size) bytes)"
}
