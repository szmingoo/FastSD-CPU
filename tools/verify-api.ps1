param([int]$Port = 8178)

$ErrorActionPreference = 'Stop'
$model = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../models/flux3-image-klein-int4-ov')).Path.Replace('\', '/')
$output = Join-Path $PSScriptRoot 'smoke-test'
New-Item -ItemType Directory -Path $output -Force | Out-Null
$endpoint = "http://127.0.0.1:$Port/api"
$info = Invoke-RestMethod "$endpoint/info" -ConnectionTimeoutSeconds 120
if ($info.device_type -ne 'cpu') { throw "Expected the CPU device" }

$request = @{
    openvino_lcm_model_id = $model
    use_openvino = $true
    use_offline_model = $true
    image_width = 512
    image_height = 512
    inference_steps = 4
    number_of_images = 1
    seed = 302
    use_seed = $true
    prompt = 'A red ceramic mug centered on a clean white desk, simple product photograph, no text.'
    diffusion_task = 'text_to_image'
}

foreach ($phase in 'generated', 'edited') {
    $response = Invoke-RestMethod "$endpoint/generate" -Method Post -ContentType 'application/json' `
        -Body ($request | ConvertTo-Json -Compress) -ConnectionTimeoutSeconds 900 -OperationTimeoutSeconds 900
    if ($response.error -or @($response.images).Count -ne 1 -or -not $response.images[0]) {
        throw "$phase returned no image: $($response.error)"
    }
    $bytes = [Convert]::FromBase64String($response.images[0])
    if ($bytes.Length -lt 4 -or $bytes[0] -ne 0xFF -or $bytes[1] -ne 0xD8) {
        throw "$phase returned an invalid JPEG"
    }
    [IO.File]::WriteAllBytes((Join-Path $output "$phase.jpg"), $bytes)
    Write-Output "$phase JPEG, $($bytes.Length) bytes, $($response.latency) seconds"
    $request.diffusion_task = 'edit_image'
    $request.prompt = 'Change only the ceramic mug color to blue. Preserve its shape, the white desk, and the camera framing.'
    $request.init_image = $response.images[0]
}
