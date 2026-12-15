param(
  [Parameter(Mandatory=$true)][string]$Instance,
  [string]$Jdk="C:\Program Files\Java\jdk-17",
  [string]$SrgJar,
  [switch]$Test
)
$ErrorActionPreference="Stop"
Push-Location $PSScriptRoot
try {
if (!$SrgJar) {
  $SrgJar=(Get-ChildItem "$HOME\.gradle\caches\unimined" -Recurse -Filter "*-1.7.10-searge.jar" | Select-Object -First 1).FullName
}
$prism=Split-Path (Split-Path (Split-Path $Instance))
$guava="$prism\libraries\com\google\guava\guava\17.0\guava-17.0.jar"
$oc="$Instance\mods\OpenComputers-1.12.71-GTNH.jar"
$ae="$Instance\mods\appliedenergistics2-rv3-beta-1104-GTNH.jar"
$deps=@((Get-ChildItem "$Instance\mods\gtnhlib-*.jar").FullName,$oc,$ae,$SrgJar,$guava,"$Instance\mods\Avaritia-1.100.jar","$Instance\mods\gregtech-5.09.54.275.jar")
foreach ($file in $deps) {if (!$file -or !(Test-Path $file)) {throw "Missing dependency $file. See README."}}
function Build-Jar($folder, $name, $extra) {
  $classes="build\$folder-$([guid]::NewGuid())"
  New-Item -ItemType Directory $classes | Out-Null
  $sources=(Get-ChildItem "$folder\planner\*.java").FullName
  & "$Jdk\bin\javac.exe" --release 8 -Xlint:-options -encoding UTF-8 -proc:none -cp (($deps+$extra) -join ';') -d $classes $sources
  if ($LASTEXITCODE) {throw "Compilation failed"}
  if ($folder -eq "src") {
    New-Item -ItemType Directory "$classes\assets\occraftplanner" -Force | Out-Null
    Copy-Item program\auto.lua "$classes\assets\occraftplanner\auto.lua"
  }
  & "$Jdk\bin\jar.exe" cf $name -C $classes .
  if ($LASTEXITCODE) {throw "Packaging failed"}
  Write-Output $name
}
$mod="build\OC-CraftPlanner-0.8.1.jar"
Build-Jar src $mod @()
if ($Test) { Build-Jar test "build\planner-test.jar" @($mod) }
} finally { Pop-Location }
