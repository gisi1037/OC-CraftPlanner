param([Parameter(Mandatory=$true)][string]$Instance,[string]$Jdk="C:\Program Files\Java\jdk-17")
$ErrorActionPreference="Stop"
Push-Location $PSScriptRoot
try {
    & .\build.ps1 -Instance $Instance -Jdk $Jdk -Test
    $oc=Join-Path $Instance "mods\OpenComputers-1.12.71-GTNH.jar"
    & "$Jdk\bin\java.exe" -cp "build\planner-test.jar;build\OC-CraftPlanner-0.8.0.jar" planner.GuardTest
    if ($LASTEXITCODE) {throw "Guard test failed"}
    & "$Jdk\bin\java.exe" -cp "build\planner-test.jar;build\OC-CraftPlanner-0.8.0.jar" planner.StagingTest
    if ($LASTEXITCODE) {throw "Staging test failed"}
    & "$Jdk\bin\java.exe" -cp "build\planner-test.jar;build\OC-CraftPlanner-0.8.0.jar" planner.ChainTest
    if ($LASTEXITCODE) {throw "Complete chain test failed"}
    & "$Jdk\bin\javac.exe" -cp $oc -d build test\Run.java
    if ($LASTEXITCODE) {throw "LuaJ harness compilation failed"}
    Copy-Item test\auto.lua build\test.lua
    Set-Location build
    & "$Jdk\bin\java.exe" -cp "$oc;." Run
    if ($LASTEXITCODE) {throw "LuaJ tests failed"}
} finally {Pop-Location}
