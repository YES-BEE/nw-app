param(
    [Parameter(Mandatory = $true)]
    [string]$DeviceId,
    [string]$FlutterPath = 'flutter',
    [string]$AdbPath = 'adb'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command $AdbPath -ErrorAction SilentlyContinue)) {
    $sdkRoot = $env:ANDROID_HOME
    if (-not $sdkRoot) { $sdkRoot = $env:ANDROID_SDK_ROOT }
    if (-not $sdkRoot) { $sdkRoot = Join-Path $env:LOCALAPPDATA 'Android\sdk' }
    $AdbPath = Join-Path $sdkRoot 'platform-tools\adb.exe'
}

$devices = & $AdbPath devices
if ($LASTEXITCODE -ne 0) { throw 'Unable to list Android devices.' }
$connected = $devices | Where-Object {
    $fields = $_ -split '\s+'
    $fields.Count -ge 2 -and $fields[0] -eq $DeviceId -and $fields[1] -eq 'device'
}
if (-not $connected) { throw "Device '$DeviceId' is not connected and authorized. Run flutter devices." }
$abi = & $AdbPath -s $DeviceId shell getprop ro.product.cpu.abi
if ($LASTEXITCODE -ne 0 -or "$abi".Trim() -ne 'arm64-v8a') {
    throw 'This command builds for ARM64 Android phones. Select an ARM64 phone.'
}

Push-Location $projectRoot
try {
    & $FlutterPath build apk --debug --target-platform android-arm64 --dart-define-from-file=config/development.json
    if ($LASTEXITCODE -ne 0) { throw 'Phone APK build failed; installation skipped.' }

    # Keep a separate phone artifact: flutter run on an emulator overwrites app-debug.apk.
    $sourceApk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-debug.apk'
    $phoneApk = Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-phone-debug.apk'
    Copy-Item -LiteralPath $sourceApk -Destination $phoneApk -Force
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($phoneApk)
    try {
        if (-not $archive.GetEntry('lib/arm64-v8a/libflutter.so')) {
            throw 'APK is missing the ARM64 Flutter engine; installation skipped.'
        }
    } finally {
        $archive.Dispose()
    }

    & $AdbPath -s $DeviceId install -r $phoneApk
    if ($LASTEXITCODE -ne 0) { throw 'APK installation failed.' }
    & $AdbPath -s $DeviceId shell am start -W -n com.nw.nwpad/.MainActivity
    if ($LASTEXITCODE -ne 0) { throw 'App launch failed.' }
} finally {
    Pop-Location
}
