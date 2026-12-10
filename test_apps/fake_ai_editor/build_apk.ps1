$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$sdk = "$env:LOCALAPPDATA\Android\Sdk"
$androidJar = "$sdk\platforms\android-36\android.jar"
$buildTools = Get-ChildItem "$sdk\build-tools" | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName

$outDir = "$root\build"
if (Test-Path $outDir) { Remove-Item -Recurse -Force $outDir }
New-Item -ItemType Directory -Force -Path "$outDir\classes", "$outDir\gen", "$outDir\dex" | Out-Null

# 1. Package base APK
& "$buildTools\aapt2.exe" link `
  -o "$outDir\base.apk" `
  --manifest "$root\AndroidManifest.xml" `
  -I $androidJar `
  --java "$outDir\gen"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 2. Compile Java source against android-36 SDK
& 'C:\Program Files\Java\jdk-25\bin\javac.exe' `
  --release 11 `
  -classpath $androidJar `
  -d "$outDir\classes" `
  "$root\src\com\kvs\basics\fakeeditor\FakeEditorActivity.java"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 3. Convert .class to classes.dex using d8
$classFiles = @(Get-ChildItem -Recurse "$outDir\classes" -Filter *.class | ForEach-Object { $_.FullName })
& "$buildTools\d8.bat" --release --output "$outDir\dex" --lib $androidJar $classFiles
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 4. Add classes.dex into APK, zipalign, and sign
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open("$outDir\base.apk", [System.IO.Compression.ZipArchiveMode]::Update)
[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$outDir\dex\classes.dex", "classes.dex") | Out-Null
$zip.Dispose()

& "$buildTools\zipalign.exe" -f 4 "$outDir\base.apk" "$outDir\aligned.apk"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$debugKs = "$env:USERPROFILE\.android\debug.keystore"
if (!(Test-Path $debugKs)) {
  $debugKs = "$outDir\test-debug.jks"
  & 'C:\Program Files\Java\jdk-25\bin\keytool.exe' -genkeypair -v -keystore $debugKs -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 365 -alias androiddebugkey -storepass android -keypass android -dname 'CN=Android Debug,O=Android,C=US' | Out-Null
}
& "$buildTools\apksigner.bat" sign --ks $debugKs --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out "$outDir\fake_ai_editor.apk" "$outDir\aligned.apk"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& "$buildTools\apksigner.bat" verify "$outDir\fake_ai_editor.apk"
Write-Output "Built test APK cleanly: $outDir\fake_ai_editor.apk"
