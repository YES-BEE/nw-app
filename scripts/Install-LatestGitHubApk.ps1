param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')]
    [string]$Repository,
    [Parameter(Mandatory = $true)]
    [string]$Branch,
    [Parameter(Mandatory = $true)]
    [string]$DeviceId,
    [string]$AdbPath = 'adb'
)

$ErrorActionPreference = 'Stop'
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Install GitHub CLI, then run gh auth login before using this script.'
}
if (-not (Get-Command $AdbPath -ErrorAction SilentlyContinue)) {
    $sdkRoot = $env:ANDROID_HOME
    if (-not $sdkRoot) { $sdkRoot = $env:ANDROID_SDK_ROOT }
    if (-not $sdkRoot) { $sdkRoot = Join-Path $env:LOCALAPPDATA 'Android\sdk' }
    $AdbPath = Join-Path $sdkRoot 'platform-tools\adb.exe'
}
if (-not (Get-Command $AdbPath -ErrorAction SilentlyContinue)) {
    throw 'ADB was not found. Install Android SDK Platform Tools or pass -AdbPath.'
}
$devices = & $AdbPath devices
if ($LASTEXITCODE -ne 0) { throw 'Unable to list Android devices.' }
$connected = $devices | Where-Object {
    $fields = $_ -split '\s+'
    $fields.Count -ge 2 -and $fields[0] -eq $DeviceId -and $fields[1] -eq 'device'
}
if (-not $connected) { throw "Start or authorize device '$DeviceId' first. Use adb devices to list devices." }
$abi = & $AdbPath -s $DeviceId shell getprop ro.product.cpu.abi
if ($LASTEXITCODE -ne 0) { throw 'Unable to read the device CPU architecture.' }
$abi = "$abi".Trim()
if ($abi -notin @('arm64-v8a', 'armeabi-v7a', 'x86_64')) { throw "Unsupported CPU architecture: $abi" }

# Only push builds from the explicitly selected branch; PR artifacts are not uploaded.
$runJson = & gh run list --repo $Repository --workflow flutter.yml --branch $Branch --event push --status success --limit 1 --json databaseId,headSha,url
if ($LASTEXITCODE -ne 0) { throw 'Unable to find builds. Check gh auth status and repository access.' }
$runs = @($runJson | ConvertFrom-Json)
if ($runs.Count -eq 0) { throw "No successful push build found for $Repository on $Branch." }
$run = $runs[0]
if ("$($run.headSha)" -notmatch '^[0-9a-f]{40}$' -or "$($run.databaseId)" -notmatch '^\d+$') {
    throw 'GitHub returned an invalid run ID or commit SHA.'
}
Write-Host "Selected build: $($run.url) (commit $($run.headSha))"
$artifact = "nw-pad-android-debug-$($run.headSha)"
$projectRoot = Split-Path -Parent $PSScriptRoot
$downloadDir = Join-Path $projectRoot ("build\github-apk\" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
& gh run download $run.databaseId --repo $Repository --name $artifact --dir $downloadDir
if ($LASTEXITCODE -ne 0) { throw 'Artifact download failed. Artifacts expire after 30 days; run a new push build if needed.' }
$apk = Join-Path $downloadDir 'app-debug.apk'
$checksumFile = Join-Path $downloadDir 'app-debug.apk.sha256'
$checksum = (Get-Content -LiteralPath $checksumFile -Raw).Trim()
if ($checksum -notmatch '^([0-9a-fA-F]{64})\s+\*?app-debug\.apk$') { throw 'Invalid APK checksum file.' }
$expectedHash = $Matches[1]
if ((Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash -ne $expectedHash) {
    throw 'APK checksum mismatch; installation skipped.'
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::OpenRead($apk)
try {
    if (-not $archive.GetEntry("lib/$abi/libflutter.so")) {
        throw "APK is missing the Flutter engine for $abi; installation skipped."
    }
} finally {
    $archive.Dispose()
}
& $AdbPath -s $DeviceId install -r $apk
if ($LASTEXITCODE -ne 0) {
    throw 'APK installation failed. A signing-key conflict requires a matching build or a manual uninstall (which deletes app data).'
}
& $AdbPath -s $DeviceId shell am start -W -n com.nw.nwpad/.MainActivity
if ($LASTEXITCODE -ne 0) { throw 'App launch failed.' }
Write-Host "Installed APK: $apk"
