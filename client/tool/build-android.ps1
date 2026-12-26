param([switch]$ArmOnly)
$ErrorActionPreference = "Stop"
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    flutter pub get --offline
    if ($LASTEXITCODE -ne 0) {
        flutter pub get
        if ($LASTEXITCODE -ne 0) { throw "Flutter dependencies are unavailable" }
    }

    # Flutter 3.41 on Windows sometimes leaves the debug integration-test
    # registration in the generated Java source. Gradle excludes it in release.
    $path = Join-Path $PWD 'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java'
    $source = [IO.File]::ReadAllText($path)
    $pattern = '(?ms)^    try \{\s*flutterEngine\.getPlugins\(\)\.add\(new dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin\(\)\);\s*\} catch \(Exception e\) \{\s*Log\.e\(TAG, "Error registering plugin integration_test,[^\r\n]+\s*\}\r?\n'
    $release = $source -replace $pattern, ''
    if ($release -match 'dev\.flutter\.plugins\.integration_test') { throw "Unexpected Flutter test registration" }
    if ($source -ne $release) { [IO.File]::WriteAllText($path, $release, [Text.UTF8Encoding]::new($false)) }
    try {
        $targetArgs = @()
        if ($ArmOnly) { $targetArgs = @('--target-platform=android-arm,android-arm64') }
        flutter build apk --release --no-tree-shake-icons --no-pub @targetArgs
        if ($LASTEXITCODE -ne 0) { throw "APK build failed" }
        $apk = Get-Item 'build/app/outputs/flutter-apk/app-release.apk'
        if ($apk.Length -ge 200000000) { throw "APK exceeds 200 MB" }
        $fileName = if ($ArmOnly) { 'FitFlow-v2.1-arm.apk' } else { 'FitFlow-v2.apk' }
        Copy-Item -LiteralPath $apk.FullName -Destination (Join-Path '..' $fileName)
        Write-Output "$fileName ($($apk.Length) bytes)"
    } finally {
        if ($source -ne $release) { [IO.File]::WriteAllText($path, $source, [Text.UTF8Encoding]::new($false)) }
    }
} finally { Pop-Location }
