[CmdletBinding()]
param(
    [string]$ApkPath,
    [string]$GodotPath,
    [string]$AndroidSdkPath,
    [string]$JavaHome,
    [switch]$VerifyOnly,
    [switch]$StagedSigning,
    [string]$DebugKeystorePath
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$toolRoot = Join-Path $env:LOCALAPPDATA 'ForgottenKingdomTools'
$project = Get-Content -Raw -LiteralPath (Join-Path $projectRoot 'project.godot')
$presetPath = Join-Path $projectRoot 'export_presets.cfg'
$preset = Get-Content -Raw -LiteralPath $presetPath
$version = [regex]::Match($project, '(?m)^config/version="([^"]+)"').Groups[1].Value
$presetVersion = [regex]::Match($preset, '(?m)^version/name="([^"]+)"').Groups[1].Value
$versionCode = [regex]::Match($preset, '(?m)^version/code=(\d+)').Groups[1].Value
$package = [regex]::Match($preset, '(?m)^package/unique_name="([^"]+)"').Groups[1].Value
if (!$version -or $version -ne $presetVersion -or !$versionCode -or !$package) {
    throw 'Project and Android preset version or package settings are missing or inconsistent.'
}
if (!$ApkPath) {
    $ApkPath = Join-Path $projectRoot "build/forgotten-kingdom-v$version-debug.apk"
}
$ApkPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ApkPath)
if ([IO.Path]::GetExtension($ApkPath) -ine '.apk') {
    throw 'The destination must be an .apk path.'
}

if (!$AndroidSdkPath) {
    $AndroidSdkPath = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME,
        (Join-Path $env:LOCALAPPDATA 'Android/Sdk'), (Join-Path $toolRoot 'android-sdk')) |
        Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'build-tools') -PathType Container) } |
        Select-Object -First 1
}
if (!$AndroidSdkPath) { throw 'Set -AndroidSdkPath to an Android SDK with Build Tools installed.' }
$buildTools = Get-ChildItem -LiteralPath (Join-Path $AndroidSdkPath 'build-tools') -Directory |
    Where-Object {
        (Test-Path -LiteralPath (Join-Path $_.FullName 'aapt.exe') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'apksigner.bat') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'zipalign.exe') -PathType Leaf) -and
        ([version]($_.Name -replace '-.*$') -ge [version]'35.0')
    } |
    Sort-Object { [version]($_.Name -replace '-.*$') } -Descending |
    Select-Object -First 1
if (!$buildTools) { throw 'Install Android Build Tools 35 or later with aapt, apksigner, and zipalign.' }
$aapt = Join-Path $buildTools.FullName 'aapt.exe'
$signer = Join-Path $buildTools.FullName 'apksigner.bat'
$zipalign = Join-Path $buildTools.FullName 'zipalign.exe'

function Confirm-ElfLoadAlignment([IO.Compression.ZipArchiveEntry]$Entry, [int]$Machine) {
    # Inspect the ELF64 header and program table directly from the package stream.
    $pageSize = 16384
    $reader = [IO.BinaryReader]::new($Entry.Open())
    try {
        $header = $reader.ReadBytes(64)
        if ($header.Length -ne 64 -or [BitConverter]::ToUInt32($header, 0) -ne 0x464C457F -or
            $header[4] -ne 2 -or $header[5] -ne 1 -or [BitConverter]::ToUInt16($header, 18) -ne $Machine) {
            throw "Invalid ELF64 header or ABI in $($Entry.FullName)"
        }
        $tableOffset = [BitConverter]::ToUInt64($header, 32)
        $entrySize = [BitConverter]::ToUInt16($header, 54)
        $entryCount = [BitConverter]::ToUInt16($header, 56)
        $tableBytes = [long]$entrySize * $entryCount
        if ($tableOffset -lt 64 -or $entrySize -lt 56 -or $entryCount -eq 0 -or
            $tableBytes -gt $Entry.Length -or $tableOffset -gt ($Entry.Length - $tableBytes)) {
            throw "Invalid ELF program table in $($Entry.FullName)"
        }
        $remaining = $tableOffset - 64
        while ($remaining -gt 0) {
            $skip = [int][Math]::Min([double]$remaining, 8192)
            if ($reader.ReadBytes($skip).Length -ne $skip) { throw "Truncated ELF program table in $($Entry.FullName)" }
            $remaining -= $skip
        }
        $loadCount = 0
        for ($index = 0; $index -lt $entryCount; $index++) {
            $segment = $reader.ReadBytes($entrySize)
            if ($segment.Length -ne $entrySize) { throw "Truncated ELF program table in $($Entry.FullName)" }
            if ([BitConverter]::ToUInt32($segment, 0) -ne 1) { continue } # PT_LOAD
            $offset = [BitConverter]::ToUInt64($segment, 8)
            $address = [BitConverter]::ToUInt64($segment, 16)
            $alignment = [BitConverter]::ToUInt64($segment, 48)
            if ($alignment -lt $pageSize -or ($alignment -band ($alignment - 1)) -ne 0 -or
                $offset % $pageSize -ne $address % $pageSize) {
                throw "ELF LOAD segment $index in $($Entry.FullName) is not 16 KiB aligned."
            }
            $loadCount++
        }
        if (!$loadCount) { throw "No ELF LOAD segments found in $($Entry.FullName)" }
        Write-Host "Verified $($Entry.FullName) ($loadCount LOAD segments)."
    } finally {
        $reader.Dispose()
    }
}

function Confirm-Apk([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "APK was not found at $Path" }
    # aapt can fail to open an absolute path through a non-ASCII directory on Windows.
    Push-Location -LiteralPath (Split-Path -Parent $Path)
    try {
        $fileName = Split-Path -Leaf $Path
        $badging = & $aapt dump badging $fileName
        if ($LASTEXITCODE -ne 0) { throw "Could not read the APK manifest at $Path" }
        $metadata = $badging | Where-Object { $_ -like 'package: *' } | Select-Object -First 1
        $expected = "name='$package' versionCode='$versionCode' versionName='$version'"
        if (!$metadata -or !$metadata.Contains($expected)) {
            throw "Expected $expected. Read from APK: $metadata"
        }
        & $signer verify --verbose $fileName
        if ($LASTEXITCODE -ne 0) { throw "APK signature verification failed at $Path" }
        & $zipalign -c -P 16 4 $fileName
        if ($LASTEXITCODE -ne 0) { throw "APK ZIP alignment failed at $Path" }
        $archive = [IO.Compression.ZipFile]::OpenRead($Path)
        try {
            foreach ($abi in @{ 'arm64-v8a' = 183; 'x86_64' = 62 }.GetEnumerator()) {
                if ($preset -notmatch "(?m)^architectures/$($abi.Key)=true\s*$") { continue }
                $libraries = @($archive.Entries | Where-Object FullName -like "lib/$($abi.Key)/*.so")
                if (!$libraries.Count) { throw "APK is missing native libraries for $($abi.Key)." }
                foreach ($library in $libraries) {
                    Confirm-ElfLoadAlignment $library $abi.Value
                }
            }
        } finally {
            $archive.Dispose()
        }
        Write-Host 'Verified APK ZIP alignment (16 KiB).'
        Write-Host "Verified $package $version ($versionCode)."
    } finally {
        Pop-Location
    }
}

function Export-StagedDebugApk([string]$Candidate, [string]$PresetPath) {
    if (!$DebugKeystorePath) {
        $DebugKeystorePath = Join-Path $toolRoot 'editor_data/keystores/debug.keystore'
    }
    if (!(Test-Path -LiteralPath $DebugKeystorePath -PathType Leaf)) {
        throw 'Set -DebugKeystorePath to the existing Android debug keystore.'
    }
    $keystore = (Resolve-Path -LiteralPath $DebugKeystorePath).ProviderPath

    $sections = [regex]::Matches($preset, '(?ms)^\[preset\.(\d+)\]\r?\n.*?(?=^\[preset\.\d+\]\r?$|\z)')
    $android = $sections | Where-Object { $_.Value -match '(?m)^name="Android"\r?$' } | Select-Object -First 1
    if (!$android -or $android.Value -notmatch '(?m)^package/signed=true\r?$') {
        throw 'Could not find the signed Android export preset.'
    }
    $stageName = "Android Staged Debug $([guid]::NewGuid().ToString('N'))"
    $nextIndex = 1 + ($sections | ForEach-Object { [int]$_.Groups[1].Value } | Measure-Object -Maximum).Maximum
    $clone = $android.Value.Replace("[preset.$($android.Groups[1].Value)", "[preset.$nextIndex")
    $clone = $clone.Replace('name="Android"', ('name="' + $stageName + '"')).
        Replace('runnable=true', 'runnable=false').
        Replace('package/signed=true', 'package/signed=false')

    $bytes = [IO.File]::ReadAllBytes($PresetPath)
    $stagedText = [Text.Encoding]::UTF8.GetString($bytes).TrimEnd() + [Environment]::NewLine * 2 + $clone
    $work = Join-Path $staging 'export'
    [IO.Directory]::CreateDirectory($work) | Out-Null
    $unsigned = Join-Path $staging 'unsigned.apk'
    $env:TEMP = $work
    $env:TMP = $work
    try {
        [IO.File]::WriteAllText($PresetPath, $stagedText, [Text.UTF8Encoding]::new($false))
        & $GodotPath --headless --export-debug $stageName $unsigned
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $unsigned -PathType Leaf)) {
            throw 'Unsigned Android export failed. The destination was not replaced.'
        }
    } finally {
        if ([IO.File]::ReadAllText($PresetPath) -ceq $stagedText) {
            [IO.File]::WriteAllBytes($PresetPath, $bytes)
        } else {
            Write-Warning "The export preset file changed during the build. Check for the temporary preset named $stageName."
        }
        $env:TEMP = $staging
        $env:TMP = $staging
    }
    $resolvedWork = (Resolve-Path -LiteralPath $work).ProviderPath
    if ($resolvedWork -ne $work -or (Split-Path -Parent $resolvedWork) -ne $staging) {
        throw 'Unexpected Android temporary directory.'
    }
    Remove-Item -LiteralPath $resolvedWork -Recurse -Force

    $previousDigest = ''
    if (Test-Path -LiteralPath $ApkPath -PathType Leaf) {
        $previousDigest = Get-ApkSignerDigest $ApkPath
    } elseif ($reference) {
        $previousDigest = Get-ApkSignerDigest $reference.FullName
    }
    Push-Location -LiteralPath $staging
    try {
        & $zipalign -c -P 16 4 (Split-Path -Leaf $unsigned)
        if ($LASTEXITCODE -ne 0) {
            $aligned = Join-Path $staging 'aligned.apk'
            & $zipalign -P 16 4 (Split-Path -Leaf $unsigned) (Split-Path -Leaf $aligned)
            if ($LASTEXITCODE -ne 0) { throw 'Android ZIP alignment failed.' }
            Remove-Item -LiteralPath $unsigned
            $unsigned = $aligned
        }
        if ($drive -and $drive.IsReady -and $drive.AvailableFreeSpace -lt (Get-Item -LiteralPath $unsigned).Length) {
            throw 'Not enough space for the signed APK. Use -ApkPath on a drive with more space.'
        }
        $signArgs = @('sign', '--ks', $keystore, '--ks-pass', 'pass:android', '--ks-key-alias', 'androiddebugkey',
            '--out', (Split-Path -Leaf $Candidate), (Split-Path -Leaf $unsigned))
        & $signer @signArgs
        if ($LASTEXITCODE -ne 0) { throw 'Android debug signing failed. The destination was not replaced.' }
    } finally {
        Pop-Location
    }
    if ($previousDigest -and (Get-ApkSignerDigest $Candidate) -ne $previousDigest) {
        throw 'The signing certificate differs from the existing APK. The destination was not replaced.'
    }
    Remove-Item -LiteralPath $unsigned
}

function Get-ApkSignerDigest([string]$Path) {
    Push-Location -LiteralPath (Split-Path -Parent $Path)
    try {
        $digest = & $signer verify --print-certs (Split-Path -Leaf $Path) |
            Select-String -Pattern 'certificate SHA-256 digest:\s*([0-9a-f]{64})'
        if ($LASTEXITCODE -ne 0 -or !$digest -or @($digest).Count -ne 1) {
            throw "Could not verify the signer certificate in $Path."
        }
        return $digest.Matches[0].Groups[1].Value
    } finally {
        Pop-Location
    }
}

$oldJavaHome = $env:JAVA_HOME
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$staging = $null
$inProject = $false
try {
    if (!$JavaHome) { $JavaHome = $env:JAVA_HOME }
    if (!$JavaHome -and !(Get-Command java.exe -ErrorAction SilentlyContinue)) {
        $bundledJava = Get-ChildItem -LiteralPath $toolRoot -Directory -Filter 'jdk-*' -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin/java.exe') -PathType Leaf } |
            Select-Object -First 1
        if ($bundledJava) { $JavaHome = $bundledJava.FullName }
    }
    if ($JavaHome) { $env:JAVA_HOME = $JavaHome }
    if ($VerifyOnly) {
        Confirm-Apk $ApkPath
        return
    }
    if (!$GodotPath) { $GodotPath = Join-Path $toolRoot 'Godot_v4.7.2-stable_win64_console.exe' }
    if (!(Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
        throw 'Set -GodotPath to the Godot console executable.'
    }
    $GodotPath = (Resolve-Path -LiteralPath $GodotPath).ProviderPath
    $parent = Split-Path -Parent $ApkPath
    $previousBuilds = Join-Path $projectRoot 'build'
    if (Test-Path -LiteralPath $previousBuilds -PathType Container) {
        $reference = Get-ChildItem -LiteralPath $previousBuilds -Filter 'forgotten-kingdom*-debug.apk' -File |
            Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
        $volume = [IO.Path]::GetPathRoot($ApkPath)
        $drive = [IO.DriveInfo]::GetDrives() | Where-Object Name -eq $volume | Select-Object -First 1
        if ($reference -and $drive -and $drive.IsReady) {
            $available = $drive.AvailableFreeSpace
            if ($available -lt $reference.Length) {
                Write-Warning ('APK output drive {0} has {1:N0} MiB free. The last APK used {2:N0} MiB, before temporary files. Use -ApkPath on a drive with more space.' -f
                    $volume, ($available / 1MB), ($reference.Length / 1MB))
            }
        }
    }
    [IO.Directory]::CreateDirectory($parent) | Out-Null
    $staging = Join-Path $parent ('.android-' + [guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($staging) | Out-Null
    $candidate = Join-Path $staging 'candidate.apk'
    $env:TEMP = $staging
    $env:TMP = $staging
    Push-Location -LiteralPath $projectRoot
    $inProject = $true
    if ($StagedSigning) {
        Export-StagedDebugApk $candidate $presetPath
    } else {
        & $GodotPath --headless --export-debug Android $candidate
        if ($LASTEXITCODE -ne 0) { throw 'Godot Android export failed. The destination was not replaced.' }
    }
    Confirm-Apk $candidate
    if ([IO.File]::Exists($ApkPath)) {
        [IO.File]::Replace($candidate, $ApkPath, [NullString]::Value)
    } else {
        [IO.File]::Move($candidate, $ApkPath)
    }
    Write-Host "Android debug APK: $ApkPath"
} finally {
    if ($inProject) { Pop-Location }
    $env:JAVA_HOME = $oldJavaHome
    $env:TEMP = $oldTemp
    $env:TMP = $oldTmp
    if ($staging -and (Test-Path -LiteralPath $staging -PathType Container)) {
        $resolvedStage = (Resolve-Path -LiteralPath $staging).ProviderPath
        if ($resolvedStage -eq $staging -and (Split-Path -Parent $resolvedStage) -eq (Split-Path -Parent $ApkPath)) {
            Remove-Item -LiteralPath $resolvedStage -Recurse -Force
        }
    }
}
