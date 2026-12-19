param([Parameter(Mandatory=$true)][string]$Instance,[string]$Jdk="C:\Program Files\Java\jdk-17")
$ErrorActionPreference="Stop"
Push-Location $PSScriptRoot
try {
    & .\build.ps1 -Instance $Instance -Jdk $Jdk -Test
    $oc=Join-Path $Instance "mods\OpenComputers-1.12.71-GTNH.jar"
    $cp="build\planner-test.jar;build\OC-CraftPlanner-0.8.1.jar"
    & "$Jdk\bin\java.exe" -cp $cp planner.GuardTest
    if ($LASTEXITCODE) {throw "Guard test failed"}
    & "$Jdk\bin\java.exe" -cp $cp planner.StagingTest
    if ($LASTEXITCODE) {throw "Staging test failed"}
    & "$Jdk\bin\java.exe" -cp $cp planner.ChainTest
    if ($LASTEXITCODE) {throw "Complete chain test failed"}
    & "$Jdk\bin\javac.exe" -cp $oc -d build test\Run.java
    if ($LASTEXITCODE) {throw "LuaJ harness compilation failed"}
    Set-Location build
    foreach ($program in "auto","dtpf") {
        Copy-Item "..\test\$program.lua" test.lua
        & "$Jdk\bin\java.exe" -cp "$oc;." Run
        if ($LASTEXITCODE) {throw "$program LuaJ tests failed"}
    }
} finally {Pop-Location}
