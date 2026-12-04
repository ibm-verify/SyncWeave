<#
.SYNOPSIS
    Opens a Windows Sandbox with this SyncWeave checkout in it, ready to build.

.DESCRIPTION
    Optional helper for the native Windows build. It writes a Windows Sandbox
    configuration (.wsb) and a small start-up script to a temporary folder on
    this computer, then starts Windows Sandbox with them. Inside the sandbox a
    PowerShell window opens in the checkout with setup_env.ps1 loaded, so you
    can run "ant resolve rename_jars" and "ant package" there.

    Windows Sandbox starts clean every time and forgets everything when it is
    closed. It has no JDK, Ant, Python or Visual Studio Build Tools, so give it
    tools in one of two ways:
      -ToolsPath     maps a folder of unpacked (portable) tools, read-only.
                     The sandbox finds a JDK (bin\javac.exe), Apache Ant
                     (bin\ant.bat) and Python (python.exe) in its subfolders.
      -InstallTools  installs Temurin JDK 21, Apache Ant and Python with winget
                     inside the sandbox (needs network). Add -InstallMsvc to
                     also install the VS 2022 C++ Build Tools, which takes a
                     long time. Without MSVC, build with -Dskip.win32.native=true.

    By default the checkout is mapped read-write, so build output lands in the
    checkout on this computer. Use -CopyRepo to map it read-only and build in
    a copy inside the sandbox instead (output is then lost when it closes).

    Host requirements: Windows 10 or 11 Pro, Enterprise or Education, with
    virtualization turned on in the firmware and the "Windows Sandbox"
    feature enabled (once, as administrator, then restart):
        Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All

.PARAMETER RepoPath
    The SyncWeave checkout. Defaults to the folder this script is in.

.PARAMETER ToolsPath
    Folder on this computer with unpacked JDK, Ant and Python, mapped
    read-only to C:\Tools in the sandbox.

.PARAMETER InstallTools
    Install JDK 21, Ant and Python with winget inside the sandbox.

.PARAMETER InstallMsvc
    With -InstallTools, also install the VS 2022 C++ Build Tools.

.PARAMETER NotesSdkPath
    Folder with the Notes C API SDK, mapped read-only to C:\NotesSDK; sets
    NOTES_SDK_HOME in the sandbox. Only needed to rebuild domchdet.dll.

.PARAMETER CopyRepo
    Map the checkout read-only and copy it (without .git) to C:\build\SyncWeave.

.PARAMETER MemoryMB
    Memory for the sandbox. Default 8192.

.PARAMETER NoNetwork
    Turn off networking in the sandbox. "ant resolve" and -InstallTools need it.

.PARAMETER ConfigOnly
    Write the .wsb file and print its path, but do not start the sandbox.

.EXAMPLE
    .\launchSandbox.ps1 -InstallTools

.EXAMPLE
    .\launchSandbox.ps1 -ToolsPath D:\portable-tools -NotesSdkPath D:\notesapi
#>
[CmdletBinding()]
param(
    [string]$RepoPath = $PSScriptRoot,
    [string]$ToolsPath,
    [switch]$InstallTools,
    [switch]$InstallMsvc,
    [string]$NotesSdkPath,
    [switch]$CopyRepo,
    [ValidateRange(2048, 131072)]
    [int]$MemoryMB = 8192,
    [switch]$NoNetwork,
    [switch]$ConfigOnly
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Resolve-ExistingFolder([string]$path, [string]$what) {
    if (-not (Test-Path -LiteralPath $path -PathType Container)) {
        throw "$what folder not found: $path"
    }
    return (Get-Item -LiteralPath $path).FullName.TrimEnd('\')
}

# --- Check the host --------------------------------------------------------
$sandboxExe = Join-Path $env:windir 'System32\WindowsSandbox.exe'
if (-not $ConfigOnly -and -not (Test-Path -LiteralPath $sandboxExe)) {
    Write-Host "[ERROR] Windows Sandbox is not available on this computer." -ForegroundColor Red
    Write-Host "        It needs Windows 10/11 Pro, Enterprise or Education with virtualization on."
    Write-Host "        Enable it once as administrator, then restart:"
    Write-Host "          Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All"
    exit 1
}

if ($InstallMsvc -and -not $InstallTools) {
    throw "-InstallMsvc only works together with -InstallTools."
}
if ($InstallTools -and $NoNetwork) {
    throw "-InstallTools needs networking; leave out -NoNetwork."
}

$repo = Resolve-ExistingFolder $RepoPath 'Repository'
if (-not (Test-Path -LiteralPath (Join-Path $repo 'build.xml'))) {
    throw "No build.xml in $repo. Pass -RepoPath with the SyncWeave checkout."
}
$tools = $null
if ($ToolsPath) { $tools = Resolve-ExistingFolder $ToolsPath 'Tools' }
$notes = $null
if ($NotesSdkPath) { $notes = Resolve-ExistingFolder $NotesSdkPath 'Notes C API SDK' }

if (-not $tools -and -not $InstallTools) {
    Write-Host "[WARN] Neither -ToolsPath nor -InstallTools was given. The sandbox has no JDK," -ForegroundColor Yellow
    Write-Host "       Ant or Python, so you will have to install them inside it yourself." -ForegroundColor Yellow
}

# --- Folders as the sandbox sees them --------------------------------------
$sbSetup  = 'C:\SandboxSetup'
$sbRepoMap = if ($CopyRepo) { 'C:\RepoReadOnly' } else { 'C:\SyncWeave' }
$sbBuild  = if ($CopyRepo) { 'C:\build\SyncWeave' } else { 'C:\SyncWeave' }
$sbTools  = 'C:\Tools'
$sbNotes  = 'C:\NotesSDK'

# --- Write the start-up files ----------------------------------------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$setupDir = Join-Path ([IO.Path]::GetTempPath()) "SyncWeaveSandbox-$stamp"
New-Item -ItemType Directory -Path $setupDir -Force | Out-Null

$config = [ordered]@{
    RepoMap      = $sbRepoMap
    BuildDir     = $sbBuild
    CopyRepo     = [bool]$CopyRepo
    ToolsDir     = $(if ($tools) { $sbTools } else { $null })
    NotesSdkDir  = $(if ($notes) { $sbNotes } else { $null })
    InstallTools = [bool]$InstallTools
    InstallMsvc  = [bool]$InstallMsvc
}
$utf8Bom = New-Object System.Text.UTF8Encoding $true
[IO.File]::WriteAllText((Join-Path $setupDir 'config.json'), ($config | ConvertTo-Json), $utf8Bom)

# Runs inside the sandbox at logon. Reads config.json, prepares tools, then
# opens an interactive PowerShell window in the build folder.
$startScript = @'
$ErrorActionPreference = 'Continue'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$cfg = Get-Content -LiteralPath (Join-Path $here 'config.json') -Raw | ConvertFrom-Json
Start-Transcript -Path 'C:\sandbox-setup.log' -Force | Out-Null

function Add-ToPath([string]$dir) { $env:Path = "$dir;$env:Path" }

if ($cfg.CopyRepo) {
    Write-Host "Copying the checkout to $($cfg.BuildDir) (without .git)..."
    New-Item -ItemType Directory -Path $cfg.BuildDir -Force | Out-Null
    robocopy $cfg.RepoMap $cfg.BuildDir /E /XD .git /NFL /NDL /NJH /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { Write-Host "[ERROR] Copy failed (robocopy exit $LASTEXITCODE)." -ForegroundColor Red }
}

if ($cfg.ToolsDir) {
    $javac = Get-ChildItem -LiteralPath $cfg.ToolsDir -Filter javac.exe -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($javac) { $env:JAVA_HOME = Split-Path -Parent (Split-Path -Parent $javac.FullName) }
    $antBat = Get-ChildItem -LiteralPath $cfg.ToolsDir -Filter ant.bat -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($antBat) { $env:ANT_HOME = Split-Path -Parent (Split-Path -Parent $antBat.FullName) }
    $py = Get-ChildItem -LiteralPath $cfg.ToolsDir -Filter python.exe -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($py) { Add-ToPath (Split-Path -Parent $py.FullName) }
}

if ($cfg.InstallTools) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        try {
            Add-AppxPackage -RegisterByFamilyName -MainPackage Microsoft.DesktopAppInstaller_8wekyb3d8bbwe -ErrorAction Stop
        } catch { }
    }
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        $ids = @('EclipseAdoptium.Temurin.21.JDK', 'Apache.Ant', 'Python.Python.3.11')
        foreach ($id in $ids) {
            Write-Host "Installing $id ..."
            winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
        }
        if ($cfg.InstallMsvc) {
            Write-Host "Installing VS 2022 C++ Build Tools (this takes a long time) ..."
            winget install --id Microsoft.VisualStudio.2022.BuildTools -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity --override "--passive --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
        }
        # Pick up the PATH and JAVA_HOME the installers wrote to the registry.
        $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path = "$machinePath;$userPath"
        foreach ($name in 'JAVA_HOME', 'ANT_HOME') {
            $value = [Environment]::GetEnvironmentVariable($name, 'Machine')
            if ($value) { Set-Item -Path "Env:$name" -Value $value }
        }
    } else {
        Write-Host "[ERROR] winget is not available in this sandbox, so -InstallTools could not install anything." -ForegroundColor Red
        Write-Host "        Close the sandbox and start it again with -ToolsPath and a folder of portable tools." -ForegroundColor Red
    }
}

if ($cfg.NotesSdkDir) { $env:NOTES_SDK_HOME = $cfg.NotesSdkDir }

Stop-Transcript | Out-Null

$repoDir = $cfg.BuildDir
$ivyJar = Join-Path $repoDir 'ivy\ivy.jar'
$inner = @"
Set-Location -LiteralPath '$($repoDir -replace "'", "''")'
. .\setup_env.ps1
# Ivy must be on Ant's core classpath; -lib does that without touching ANT_HOME\lib.
`$env:ANT_ARGS = '-lib "$($ivyJar -replace "'", "''")"'
Write-Host ''
Write-Host 'SyncWeave sandbox ready. Setup log: C:\sandbox-setup.log' -ForegroundColor Cyan
Write-Host '  ant resolve rename_jars'
Write-Host '  ant package'
Write-Host '  ant compile -Dskip.win32.native=true   (if MSVC is not installed)'
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($inner))
Start-Process powershell.exe -ArgumentList @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
'@
[IO.File]::WriteAllText((Join-Path $setupDir 'sandbox-start.ps1'), $startScript, $utf8Bom)

# --- Write the .wsb --------------------------------------------------------
function Escape-Xml([string]$text) { return [Security.SecurityElement]::Escape($text) }

function MappedFolder([string]$hostFolder, [string]$sandboxFolder, [bool]$readOnly) {
    $ro = if ($readOnly) { 'true' } else { 'false' }
    return @"
    <MappedFolder>
      <HostFolder>$(Escape-Xml $hostFolder)</HostFolder>
      <SandboxFolder>$(Escape-Xml $sandboxFolder)</SandboxFolder>
      <ReadOnly>$ro</ReadOnly>
    </MappedFolder>
"@
}

$mapped = @()
$mapped += MappedFolder $setupDir $sbSetup $true
$mapped += MappedFolder $repo $sbRepoMap ([bool]$CopyRepo)
if ($tools) { $mapped += MappedFolder $tools $sbTools $true }
if ($notes) { $mapped += MappedFolder $notes $sbNotes $true }

$networking = if ($NoNetwork) { 'Disable' } else { 'Default' }
$logon = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File $sbSetup\sandbox-start.ps1"

$wsb = @"
<Configuration>
  <VGpu>Disable</VGpu>
  <Networking>$networking</Networking>
  <MemoryInMB>$MemoryMB</MemoryInMB>
  <MappedFolders>
$($mapped -join "`r`n")
  </MappedFolders>
  <LogonCommand>
    <Command>$(Escape-Xml $logon)</Command>
  </LogonCommand>
</Configuration>
"@
$wsbPath = Join-Path $setupDir 'SyncWeave.wsb'
[IO.File]::WriteAllText($wsbPath, $wsb, (New-Object System.Text.UTF8Encoding $false))

Write-Host "Sandbox configuration: $wsbPath"
Write-Host "  Checkout : $repo -> $sbRepoMap ($(if ($CopyRepo) { 'read-only, copied to ' + $sbBuild } else { 'read-write' }))"
if ($tools) { Write-Host "  Tools    : $tools -> $sbTools (read-only)" }
if ($notes) { Write-Host "  Notes SDK: $notes -> $sbNotes (read-only)" }

if ($ConfigOnly) { exit 0 }

if (Get-Process -Name 'WindowsSandbox', 'WindowsSandboxClient', 'WindowsSandboxRemoteSession' -ErrorAction SilentlyContinue) {
    Write-Host "[WARN] Windows Sandbox seems to be running already. On many Windows versions only one" -ForegroundColor Yellow
    Write-Host "       can run at a time; close it first if the new one does not open." -ForegroundColor Yellow
}

Start-Process -FilePath $sandboxExe -ArgumentList "`"$wsbPath`""
Write-Host "Windows Sandbox is starting. A PowerShell window opens inside it when setup is done."
