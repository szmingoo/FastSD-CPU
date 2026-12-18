param([int]$Port = 8178)

$ErrorActionPreference = 'Stop'
$env:DEVICE = 'cpu'
$env:PATH = "$(Join-Path $PSScriptRoot 'env/Lib/site-packages/openvino/libs');$env:PATH"
$python = Join-Path $PSScriptRoot 'env/Scripts/python.exe'
$source = Join-Path $PSScriptRoot 'source/fastsdcpu-main'

Push-Location -LiteralPath $source
try {
    & $python -m uvicorn backend.api.web:app --app-dir src --host 127.0.0.1 --port $Port
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
