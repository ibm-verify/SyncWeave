# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0

<#
.SYNOPSIS
    Opens a Windows Sandbox with this SyncWeave checkout in it, ready to build.

.DESCRIPTION
    Optional helper for the native Windows build. It writes a Windows Sandbox
    configuration (.wsb) and a small start-up script to a temporary folder on
    this computer, then starts Windows Sandbox with them. Inside the sandbox a
    PowerShell window opens in the checkout with setup_env.ps1 loaded, so you
    can run "ant resolve rename_jars" and "ant package" there.

    With no switches it does what a build normally needs, the same as
        .\launchSandbox.ps1 -InstallTools -CopyRepo -CopyBack
    Turn any of these off with :$false, for example -CopyBack:$false.

    Windows Sandbox starts clean every time and forgets everything when it is
    closed. It has no JDK, Ant, Python or Visual Studio Build Tools, so it gets
    tools in one of two ways:
      -ToolsPath     maps a folder of unpacked (portable) tools, read-only.
                     The sandbox finds a JDK (bin\javac.exe), Apache Ant
                     (bin\ant.bat) and Python (python.exe) in its subfolders.
                     Giving it turns the -InstallTools default off.
      -InstallTools  (default) downloads portable Apache Ant, Python and lxml zips
                     inside the sandbox (needs network), checks each against a
                     pinned checksum and unpacks it to C:\SandboxTools, then
                     runs the repo's setup-jdk.ps1 for the IBM Semeru JDK and
                     the installer JREs (adks\ibm). Windows Sandbox has no
                     winget, so no installer is used. Add -InstallMsvc to also install the
                     VS 2022 C++ Build Tools (signature-checked bootstrapper),
                     which takes a long time. Without MSVC, build with
                     -Dskip.win32.native=true.

    -CopyRepo (default) copies the checkout (without .git, export and ship)
    onto the sandbox's own disk once and builds there. -CopyBack (default)
    copies export, ship and the logs back to the checkout on this computer
    after each build; with -CopyBack:$false the output is lost when the
    sandbox closes.

    With -CopyRepo:$false the checkout is mapped read-write and the build runs
    in it, so output lands in the checkout directly. Every file the build reads
    or writes then crosses the sandbox's shared-folder boundary, which is slow
    for a build that touches tens of thousands of files.

    In the sandbox window, Invoke-SandboxBuild runs Ant with per-target
    timings, writes sandbox-build.log and, with -CopyBack, copies the output
    back. For example:  Invoke-SandboxBuild images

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
    Download Ant, Python and lxml (checksum-pinned zips) inside the sandbox and
    run setup-jdk.ps1 for the Semeru JDK and installer JREs. On by default,
    unless -ToolsPath or -NoNetwork is given; -InstallTools:$false turns it off.

.PARAMETER InstallMsvc
    With -InstallTools, also install the VS 2022 C++ Build Tools.

.PARAMETER NotesSdkPath
    Folder with the Notes C API SDK, mapped read-only to C:\NotesSDK; sets
    NOTES_SDK_HOME in the sandbox. Only needed to rebuild domchdet.dll.

.PARAMETER CopyRepo
    Copy the checkout (without .git, export and ship) to C:\build\SyncWeave on
    the sandbox's own disk and build there. On by default; -CopyRepo:$false
    builds in the mapped checkout instead.

.PARAMETER CopyBack
    With -CopyRepo: map the checkout read-write so that, after each build,
    export and ship are mirrored back into it (replacing what is there) along
    with sandbox-build.log and sandbox-setup.log. Nothing else in the checkout
    is written. On by default with -CopyRepo; with -CopyBack:$false the
    checkout is mapped read-only.

.PARAMETER MemoryMB
    Memory for the sandbox. Default 8192.

.PARAMETER NoNetwork
    Turn off networking in the sandbox. "ant resolve" and -InstallTools need it.

.PARAMETER ConfigOnly
    Write the .wsb file and print its path, but do not start the sandbox.

.EXAMPLE
    .\launchSandbox.ps1
    Downloads the tools, builds on the sandbox disk, copies the output back.

.EXAMPLE
    .\launchSandbox.ps1 -InstallMsvc
    The same, plus the VS 2022 C++ Build Tools for the native Windows parts.

.EXAMPLE
    .\launchSandbox.ps1 -CopyRepo:$false
    Builds directly in the mapped checkout (slower).

.EXAMPLE
    .\launchSandbox.ps1 -ToolsPath D:\portable-tools -NotesSdkPath D:\notesapi
#>
[CmdletBinding()]
param(
    [string]$RepoPath,
    [string]$ToolsPath,
    [switch]$InstallTools,
    [switch]$InstallMsvc,
    [string]$NotesSdkPath,
    [switch]$CopyRepo,
    [switch]$CopyBack,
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

# Defaults: download the tools, build on the sandbox's own disk and copy the
# output back. Each applies only when its switch is not given, so it can be
# turned off with, for example, -CopyRepo:$false.
if (-not $PSBoundParameters.ContainsKey('InstallTools')) { $InstallTools = [switch](-not $ToolsPath -and -not $NoNetwork) }
if (-not $PSBoundParameters.ContainsKey('CopyRepo'))     { $CopyRepo = [switch]$true }
if (-not $PSBoundParameters.ContainsKey('CopyBack'))     { $CopyBack = [switch][bool]$CopyRepo }

if ($InstallMsvc -and -not $InstallTools) {
    throw "-InstallMsvc only works together with -InstallTools."
}
if ($CopyBack -and -not $CopyRepo) {
    throw "-CopyBack only works together with -CopyRepo (without -CopyRepo the build already writes to the checkout)."
}
if ($InstallTools -and $NoNetwork) {
    throw "-InstallTools needs networking; leave out -NoNetwork."
}

# Windows PowerShell 5.1 leaves $PSScriptRoot empty in param() defaults, so default it here.
if (-not $RepoPath) { $RepoPath = Split-Path -Parent $MyInvocation.MyCommand.Path }
$repo = Resolve-ExistingFolder $RepoPath 'Repository'
if (-not (Test-Path -LiteralPath (Join-Path $repo 'build.xml'))) {
    throw "No build.xml in $repo. Pass -RepoPath with the SyncWeave checkout."
}
$tools = $null
if ($ToolsPath) { $tools = Resolve-ExistingFolder $ToolsPath 'Tools' }
$notes = $null
if ($NotesSdkPath) { $notes = Resolve-ExistingFolder $NotesSdkPath 'Notes C API SDK' }

if (-not $tools -and -not $InstallTools) {
    Write-Host "[WARN] -InstallTools is off and no -ToolsPath was given. The sandbox has no JDK," -ForegroundColor Yellow
    Write-Host "       Ant or Python, so you will have to install them inside it yourself." -ForegroundColor Yellow
}

# --- Folders as the sandbox sees them --------------------------------------
$sbSetup  = 'C:\SandboxSetup'
$sbRepoMap = if ($CopyRepo) { 'C:\HostRepo' } else { 'C:\SyncWeave' }
$sbBuild  = if ($CopyRepo) { 'C:\build\SyncWeave' } else { 'C:\SyncWeave' }
$sbTools  = 'C:\Tools'
$sbNotes  = 'C:\NotesSDK'

# --- Write the start-up files ----------------------------------------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$setupDir = Join-Path ([IO.Path]::GetTempPath()) "SyncWeaveSandbox-$stamp-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
New-Item -ItemType Directory -Path $setupDir -Force | Out-Null

$config = [ordered]@{
    RepoMap      = $sbRepoMap
    BuildDir     = $sbBuild
    CopyRepo     = [bool]$CopyRepo
    CopyBack     = [bool]$CopyBack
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
$Host.UI.RawUI.WindowTitle = 'SyncWeave sandbox setup'
Write-Host 'SyncWeave sandbox setup. This window closes and the build window opens when it is done.' -ForegroundColor Cyan
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$cfg = Get-Content -LiteralPath (Join-Path $here 'config.json') -Raw | ConvertFrom-Json
# With a read-write checkout the log lands next to the code on the host too.
$setupLog = if ($cfg.CopyRepo -and -not $cfg.CopyBack) { 'C:\sandbox-setup.log' } else { Join-Path $cfg.RepoMap 'sandbox-setup.log' }
Start-Transcript -Path $setupLog -Force | Out-Null
$failures = New-Object System.Collections.Generic.List[string]
# Invoke-WithProgress and Invoke-RobocopyWithProgress (progress bars for long steps).
. (Join-Path $here 'sandbox-build-helpers.ps1')

function Add-ToPath([string]$dir) { $env:Path = "$dir;$env:Path" }

# Downloads $url to $file and checks it against a pinned checksum.
# curl --fail makes HTTP errors fail instead of saving the error page.
function Get-VerifiedDownload([string]$url, [string]$file, [string]$algorithm, [string]$expected, [string]$name) {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
    $status = { if (Test-Path -LiteralPath $file) { '{0:N1} MB downloaded' -f ((Get-Item -LiteralPath $file).Length / 1MB) } }.GetNewClosure()
    $exit = Invoke-WithProgress -FilePath 'curl.exe' -Activity "Downloading $name" -Status $status `
        -Arguments @('--fail', '--location', '--silent', '--show-error', '--retry', '3', '--output', $file, $url)
    if ($exit -ne 0) {
        Write-Host "  [ERROR] download failed (curl exit $exit): $url" -ForegroundColor Red
        return $false
    }
    $actual = (Get-FileHash -LiteralPath $file -Algorithm $algorithm).Hash
    if ($actual -ne $expected) {
        Write-Host "  [ERROR] $algorithm mismatch for $url" -ForegroundColor Red
        Write-Host "          expected $expected" -ForegroundColor Red
        Write-Host "          got      $actual" -ForegroundColor Red
        Remove-Item -LiteralPath $file -Force
        return $false
    }
    return $true
}

# tar.exe (built in) unpacks zips far faster than Expand-Archive in PS 5.1.
function Expand-Zip([string]$zip, [string]$dest) {
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    return (Invoke-WithProgress -FilePath 'tar.exe' -Arguments @('-xf', $zip, '-C', $dest) `
        -Activity "Unpacking $([IO.Path]::GetFileName($zip))")
}

if ($cfg.CopyRepo) {
    Write-Host "Copying the checkout to $($cfg.BuildDir) (without .git, export and ship)..."
    New-Item -ItemType Directory -Path $cfg.BuildDir -Force | Out-Null
    $copyTimer = [Diagnostics.Stopwatch]::StartNew()
    # Full paths in /XD so only the top-level export and ship (old build output)
    # are skipped, not any source folder that happens to have the same name.
    $skipDirs = @((Join-Path $cfg.RepoMap '.git'), (Join-Path $cfg.RepoMap 'export'), (Join-Path $cfg.RepoMap 'ship'))
    $copyOptions = @('/E', '/MT:16', '/R:2', '/W:2', '/XD') + $skipDirs + @('/XF', 'sandbox-build.log', 'sandbox-setup.log')
    $copyExit = Invoke-RobocopyWithProgress $cfg.RepoMap $cfg.BuildDir $copyOptions 'Copying the checkout into the sandbox'
    $copyTimer.Stop()
    if ($copyExit -ge 8) {
        $failures.Add("Copying the checkout failed (robocopy exit $copyExit)")
    } else {
        Write-Host ("Copied the checkout in {0:hh\:mm\:ss}." -f $copyTimer.Elapsed)
    }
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
    # Windows Sandbox has no winget (App Installer is not in its image), so
    # download portable zips and check each against a pinned checksum.
    # Checksums come from the publishers: Adoptium .sha256.txt, Apache .sha512,
    # and python.org's release page, which lists only MD5 for 3.11.9.
    $dlRoot = 'C:\SandboxTools'
    $dlTemp = Join-Path $dlRoot '_downloads'
    New-Item -ItemType Directory -Path $dlTemp -Force | Out-Null
    # The JDK (and the installer JREs) come from the repo's own setup-jdk.ps1
    # below, so the sandbox builds with the project's IBM Semeru release.
    $downloads = @(
        @{ Name = 'Apache Ant 1.10.15'; Kind = 'ant'; Algorithm = 'SHA512'
           Url  = 'https://archive.apache.org/dist/ant/binaries/apache-ant-1.10.15-bin.zip'
           Hash = '1de7facbc9874fa4e5a2f045d5c659f64e0b89318c1dbc8acc6aae4595c4ffaf90a7b1ffb57f958dd08d6e086d3fff07aa90e50c77342a0aa5c9b4c36bff03a9'
           Dest = $dlRoot; HomeDir = (Join-Path $dlRoot 'apache-ant-1.10.15') },
        @{ Name = 'Python 3.11.9 (embeddable)'; Kind = 'python'; Algorithm = 'MD5'
           Url  = 'https://www.python.org/ftp/python/3.11.9/python-3.11.9-embed-amd64.zip'
           Hash = '6d9aa08531d48fcc261ba667e2df17c4'
           Dest = (Join-Path $dlRoot 'python-3.11.9'); HomeDir = (Join-Path $dlRoot 'python-3.11.9') },
        # lxml for tools\tmsxml_to_properties\tmsxml_to_properties.py. The embeddable
        # Python has no pip, but its python311._pth puts its own folder on sys.path,
        # so unpacking the wheel there makes "import lxml" work. Hash from PyPI.
        @{ Name = 'lxml 5.3.0 (cp311 win_amd64 wheel)'; Kind = 'lxml'; Algorithm = 'SHA256'
           Url  = 'https://files.pythonhosted.org/packages/c3/b5/91c2249bfac02ee514ab135e9304b89d55967be7e53e94a879b74eec7a5c/lxml-5.3.0-cp311-cp311-win_amd64.whl'
           Hash = '9c52100e2c2dbb0649b90467935c4b0de5528833c76a35ea1a2691ec9f1ee7a1'
           Dest = (Join-Path $dlRoot 'python-3.11.9'); HomeDir = (Join-Path $dlRoot 'python-3.11.9') }
    )
    foreach ($d in $downloads) {
        Write-Host "Downloading $($d.Name) ..."
        $zip = Join-Path $dlTemp ([IO.Path]::GetFileName($d.Url))
        if (-not (Get-VerifiedDownload $d.Url $zip $d.Algorithm $d.Hash $d.Name)) {
            $failures.Add("$($d.Name): download or checksum failed"); continue
        }
        $tarExit = Expand-Zip $zip $d.Dest
        if ($tarExit -ne 0) {
            $failures.Add("$($d.Name): unpacking failed (tar exit $tarExit)"); continue
        }
        Remove-Item -LiteralPath $zip -Force
        switch ($d.Kind) {
            'ant'    { $env:ANT_HOME = $d.HomeDir }
            'python' { Add-ToPath $d.HomeDir }
            'lxml'   { }
        }
    }

    # IBM Semeru JDK (Windows x64) and the six installer JREs, checksum-checked,
    # into the build folder's adks\ibm. Already-present files (for example copied
    # in by -CopyRepo from a host that ran setup-jdk.ps1) are not downloaded again.
    $setupJdk = Join-Path $cfg.BuildDir 'setup-jdk.ps1'
    if (Test-Path -LiteralPath $setupJdk) {
        Write-Host 'Running setup-jdk.ps1 (Semeru JDK and installer JREs) ...'
        # In this session (not a child powershell.exe), so its progress bars show
        # here and its messages land in the setup log.
        $jdkOk = $true
        try { & $setupJdk -RepoPath $cfg.BuildDir }
        catch {
            $jdkOk = $false
            Write-Host "  [ERROR] $($_.Exception.Message)" -ForegroundColor Red
            $failures.Add("setup-jdk.ps1 failed: $(($_.Exception.Message -split "`n")[0])")
        }
        if ($jdkOk) {
            $semeru = Get-ChildItem -LiteralPath (Join-Path $cfg.BuildDir 'adks\ibm\jdk\windows-x64') -Directory -Filter 'jdk-21*' -ErrorAction SilentlyContinue |
                Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\javac.exe') } | Select-Object -First 1
            if ($semeru) { $env:JAVA_HOME = $semeru.FullName }
        }
    } else {
        $failures.Add("setup-jdk.ps1 not found in $($cfg.BuildDir); cannot get the Semeru JDK and JREs")
    }

    if ($cfg.InstallMsvc) {
        Write-Host "Installing VS 2022 C++ Build Tools (this takes a long time) ..."
        $vsb = Join-Path $dlTemp 'vs_BuildTools.exe'
        $vsbExit = Invoke-WithProgress -FilePath 'curl.exe' -Activity 'Downloading the VS 2022 Build Tools bootstrapper' `
            -Arguments @('--fail', '--location', '--silent', '--show-error', '--retry', '3', '--output', $vsb, 'https://aka.ms/vs/17/release/vs_BuildTools.exe')
        # The bootstrapper changes with every VS update, so check its Authenticode
        # signature instead of a pinned hash.
        $sig = if ($vsbExit -eq 0) { Get-AuthenticodeSignature -LiteralPath $vsb } else { $null }
        if (-not $sig -or $sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
            $failures.Add('VS 2022 Build Tools: download failed or the bootstrapper is not validly signed by Microsoft')
        } else {
            $vsArgs = @('--quiet', '--wait', '--norestart', '--nocache',
                        '--add', 'Microsoft.VisualStudio.Workload.VCTools', '--includeRecommended')
            $vsExit = Invoke-WithProgress -FilePath $vsb -Arguments $vsArgs -Activity 'Installing VS 2022 C++ Build Tools'
            if ($vsExit -notin 0, 3010) {
                $failures.Add("VS 2022 Build Tools: installer exit code $vsExit")
            }
        }
    }
}

if ($cfg.NotesSdkDir) { $env:NOTES_SDK_HOME = $cfg.NotesSdkDir }

# Check the tools are really there, so a failed setup is obvious before "ant".
if ($cfg.InstallTools -or $cfg.ToolsDir) {
    if (-not ($env:JAVA_HOME -and (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\javac.exe')))) {
        $failures.Add('JDK: no javac.exe (JAVA_HOME not set to a JDK)')
    }
    if (-not ($env:ANT_HOME -and (Test-Path -LiteralPath (Join-Path $env:ANT_HOME 'bin\ant.bat')))) {
        $failures.Add('Ant: no ant.bat (ANT_HOME not set)')
    }
    # Ignore the Microsoft Store alias in WindowsApps, which is not a real Python.
    $realPython = Get-Command python.exe -All -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike '*\WindowsApps\*' }
    if (-not $realPython) {
        $failures.Add('Python: no python.exe on PATH')
    } else {
        & $realPython[0].Source -c 'import lxml.etree' 2>$null
        if ($LASTEXITCODE -ne 0) { $failures.Add('Python: lxml cannot be imported (needed for TMS XML conversion)') }
    }
}

if ($failures.Count -gt 0) {
    Write-Host ''
    Write-Host 'SETUP FAILED:' -ForegroundColor Red
    foreach ($f in $failures) { Write-Host "  - $f" -ForegroundColor Red }
} else {
    Write-Host 'Setup finished without errors.' -ForegroundColor Green
}

Stop-Transcript | Out-Null

$repoDir = $cfg.BuildDir
$ivyJar = Join-Path $repoDir 'ivy\ivy.jar'
$skipNative = if ($cfg.InstallMsvc) { '' } else { ' "-Dskip.win32.native=true"' }
$failureLines = ($failures | ForEach-Object { "Write-Host '  - $($_ -replace "'", "''")' -ForegroundColor Red" }) -join "`r`n"
$copyNote = if ($cfg.CopyBack) {
    @"
Write-Host 'Building in $($repoDir -replace "'", "''"), a copy on the sandbox disk.' -ForegroundColor Cyan
Write-Host 'Invoke-SandboxBuild copies export, ship and sandbox-build.log back to the host checkout by itself.' -ForegroundColor Cyan
Write-Host 'REMINDER: after a build with plain ant, run  Save-BuildOutput  or the output stays in the sandbox.' -ForegroundColor Yellow
# After every command line that ran plain ant, repeat the reminder before the prompt.
`$global:LastAntReminder = 0
function global:prompt {
    `$last = Get-History -Count 1
    if (`$last -and `$last.Id -ne `$global:LastAntReminder -and `$last.CommandLine -match '(^|[;|&(]\s*)ant(\.bat)?(\s|$)') {
        `$global:LastAntReminder = `$last.Id
        Write-Host ''
        Write-Host 'REMINDER: run  Save-BuildOutput  to copy export, ship and sandbox-build.log back to the host.' -ForegroundColor Yellow
    }
    "PS `$(`$executionContext.SessionState.Path.CurrentLocation)> "
}
"@
} elseif ($cfg.CopyRepo) {
    "Write-Host 'Building in $($repoDir -replace "'", "''"), a copy on the sandbox disk. The output is lost when the sandbox closes (relaunch without -CopyBack:`$false to keep it).' -ForegroundColor Yellow"
} else { '' }
$inner = @"
Set-Location -LiteralPath '$($repoDir -replace "'", "''")'
. .\setup_env.ps1
# Ivy must be on Ant's core classpath; -lib does that without touching ANT_HOME\lib.
`$env:ANT_ARGS = '-lib "$($ivyJar -replace "'", "''")"'
Write-Host ''
if ($($failures.Count) -gt 0) {
    Write-Host 'SETUP FAILED - the build will not work until this is fixed:' -ForegroundColor Red
$failureLines
}
. 'C:\SandboxSetup\sandbox-build-helpers.ps1'
Write-Host 'SyncWeave sandbox ready. Setup log: $($setupLog -replace "'", "''")' -ForegroundColor Cyan
Write-Host 'Build with per-target timings and a log (sandbox-build.log):'
Write-Host '  Invoke-SandboxBuild images         (no targets: resolve rename_jars package)'
Write-Host '  Invoke-SandboxBuild clean'
Write-Host 'Or run Ant yourself:'
Write-Host '  ant resolve rename_jars package$($skipNative -replace "'", "''") *>&1 | Tee-Object sandbox-build.log'
$(if ($cfg.CopyBack) { "Write-Host '  Save-BuildOutput                   (copy the output back to the host after plain ant)'" })
$copyNote
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($inner))
Start-Process powershell.exe -ArgumentList @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
'@
[IO.File]::WriteAllText((Join-Path $setupDir 'sandbox-start.ps1'), $startScript, $utf8Bom)

# Dot-sourced into the build window inside the sandbox.
$helpersScript = @'
$script:SandboxConfig = Get-Content -LiteralPath 'C:\SandboxSetup\config.json' -Raw | ConvertFrom-Json

# Quotes arguments for a command line (Windows C runtime rules, enough for paths and URLs).
function ConvertTo-ArgumentString([string[]]$arguments) {
    ($arguments | ForEach-Object {
        if ($_ -eq '') { '""' }
        elseif ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' }
        else { $_ }
    }) -join ' '
}

# Runs a program and, until it exits, shows a progress bar with a spinner, the
# elapsed time and whatever $Status returns, so long silent steps (copies,
# downloads, unpacking) visibly keep moving. Returns the exit code.
function Invoke-WithProgress {
    param([string]$FilePath, [string[]]$Arguments, [string]$Activity, [scriptblock]$Status, [switch]$HideOutput)
    $exe = (Get-Command $FilePath -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if (-not $exe) { $exe = $FilePath }
    $psi = New-Object Diagnostics.ProcessStartInfo $exe, (ConvertTo-ArgumentString $Arguments)
    $psi.UseShellExecute = $false
    # Discard stdout (read asynchronously so a full pipe never blocks the program).
    $psi.RedirectStandardOutput = [bool]$HideOutput
    $proc = [Diagnostics.Process]::Start($psi)
    if ($HideOutput) { $proc.BeginOutputReadLine() }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $spinner = '|/-\'
    $tick = 0
    while (-not $proc.WaitForExit(500)) {
        $detail = ''
        if ($Status) { try { $detail = [string](& $Status) } catch { } }
        $line = '{0} {1:hh\:mm\:ss} elapsed  {2}' -f $spinner[$tick++ % 4], $timer.Elapsed, $detail
        Write-Progress -Activity $Activity -Status $line
    }
    $proc.WaitForExit()
    Write-Progress -Activity $Activity -Completed
    return $proc.ExitCode
}

# robocopy with a live count of copied files: it logs one line per file to a
# temporary log, and the progress bar counts the lines as they arrive.
function Invoke-RobocopyWithProgress([string]$Source, [string]$Destination, [string[]]$Options, [string]$Activity) {
    $log = Join-Path $env:TEMP ('robocopy-{0}.log' -f [guid]::NewGuid().ToString('N').Substring(0, 8))
    $counter = @{ Position = 0L; Files = 0 }
    $status = {
        if (-not (Test-Path -LiteralPath $log)) { return 'starting' }
        $fs = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite, Delete')
        try {
            $fs.Position = $counter.Position
            $buffer = New-Object byte[] 262144
            while (($n = $fs.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $counter.Files += [Text.Encoding]::ASCII.GetString($buffer, 0, $n).Split("`n").Count - 1
            }
            $counter.Position = $fs.Position
        } finally { $fs.Dispose() }
        '{0:N0} files copied' -f $counter.Files
    }.GetNewClosure()
    $robocopyArgs = @($Source, $Destination) + $Options + @('/NDL', '/NJH', '/NJS', '/NP', "/LOG:$log")
    $exit = Invoke-WithProgress -FilePath 'robocopy.exe' -Arguments $robocopyArgs -Activity $Activity -Status $status -HideOutput
    Remove-Item -LiteralPath $log -Force -ErrorAction SilentlyContinue
    return $exit
}

function Invoke-SandboxBuild {
    <#
    .SYNOPSIS
        Runs Ant with per-target timings (ProfileLogger) into sandbox-build.log.
        With -CopyBack, then copies export, ship and the logs to the host checkout.
        With no arguments it runs: resolve rename_jars package
        -Dskip.win32.native=true is added when MSVC was not found.
    #>
    $antArgs = @($args)
    if ($antArgs.Count -eq 0) { $antArgs = @('resolve', 'rename_jars', 'package') }
    if (-not $env:VCVARSALL_BAT -and -not ($antArgs | Where-Object { $_ -like '-Dskip.win32.native*' })) {
        $antArgs += '-Dskip.win32.native=true'
    }
    $log = Join-Path $SandboxConfig.BuildDir 'sandbox-build.log'
    Write-Host "ant $($antArgs -join ' ')" -ForegroundColor Cyan
    $timer = [Diagnostics.Stopwatch]::StartNew()
    & ant -logger org.apache.tools.ant.listener.ProfileLogger @antArgs *>&1 | Tee-Object -FilePath $log
    $timer.Stop()
    $ok = [bool](Select-String -LiteralPath $log -Pattern '^BUILD SUCCESSFUL' -Quiet)
    $result = if ($ok) { 'passed' } else { 'FAILED' }
    $colour = if ($ok) { 'Green' } else { 'Red' }
    Write-Host ("Build {0} in {1:hh\:mm\:ss}." -f $result, $timer.Elapsed) -ForegroundColor $colour
    if ($SandboxConfig.CopyBack) { Save-BuildOutput }
}

function Save-BuildOutput {
    <#
    .SYNOPSIS
        Mirrors export and ship from the sandbox build folder into the host
        checkout (replacing what is there) and copies the logs. Only with -CopyBack.
    #>
    if (-not $SandboxConfig.CopyBack) {
        if ($SandboxConfig.CopyRepo) {
            Write-Host 'This sandbox was started without -CopyBack, so it cannot write to the host checkout.' -ForegroundColor Yellow
        } else {
            Write-Host 'Nothing to copy: the build already writes to the host checkout.'
        }
        return
    }
    $hostRepo = $SandboxConfig.RepoMap
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $failed = $false
    foreach ($dir in 'export', 'ship') {
        $src = Join-Path $SandboxConfig.BuildDir $dir
        if (-not (Test-Path -LiteralPath $src)) { continue }
        Write-Host "Copying $dir back to the host checkout..."
        $exit = Invoke-RobocopyWithProgress $src (Join-Path $hostRepo $dir) @('/MIR', '/MT:16', '/R:2', '/W:2') "Copying $dir back to the host checkout"
        if ($exit -ge 8) {
            $failed = $true
            Write-Host "[ERROR] Copying $dir back failed (robocopy exit $exit)." -ForegroundColor Red
        }
    }
    $buildLog = Join-Path $SandboxConfig.BuildDir 'sandbox-build.log'
    if (Test-Path -LiteralPath $buildLog) { Copy-Item -LiteralPath $buildLog -Destination $hostRepo -Force }
    $timer.Stop()
    if ($failed) {
        Write-Host ("Copy-back finished with errors in {0:hh\:mm\:ss}." -f $timer.Elapsed) -ForegroundColor Red
    } else {
        Write-Host ("Copied the output back in {0:hh\:mm\:ss}." -f $timer.Elapsed) -ForegroundColor Green
    }
}
'@
[IO.File]::WriteAllText((Join-Path $setupDir 'sandbox-build-helpers.ps1'), $helpersScript, $utf8Bom)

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
$mapped += MappedFolder $repo $sbRepoMap ([bool]$CopyRepo -and -not $CopyBack)
if ($tools) { $mapped += MappedFolder $tools $sbTools $true }
if ($notes) { $mapped += MappedFolder $notes $sbNotes $true }

$networking = if ($NoNetwork) { 'Disable' } else { 'Default' }
# The LogonCommand itself runs without a visible window, so "start" opens the
# setup script in a console window of its own, where its progress bars show.
$logon = "cmd.exe /c start `"SyncWeave sandbox setup`" powershell.exe -NoProfile -ExecutionPolicy Bypass -File $sbSetup\sandbox-start.ps1"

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
$repoMode = if ($CopyBack) { "read-write, copied to $sbBuild; export, ship and logs copied back after each build" }
            elseif ($CopyRepo) { "read-only, copied to $sbBuild; output stays in the sandbox" }
            else { 'read-write, built in place' }
Write-Host "  Checkout : $repo -> $sbRepoMap ($repoMode)"
if ($tools) { Write-Host "  Tools    : $tools -> $sbTools (read-only)" }
if ($notes) { Write-Host "  Notes SDK: $notes -> $sbNotes (read-only)" }

if ($ConfigOnly) { exit 0 }

if (Get-Process -Name 'WindowsSandbox', 'WindowsSandboxClient', 'WindowsSandboxRemoteSession' -ErrorAction SilentlyContinue) {
    Write-Host "[WARN] Windows Sandbox seems to be running already. On many Windows versions only one" -ForegroundColor Yellow
    Write-Host "       can run at a time; close it first if the new one does not open." -ForegroundColor Yellow
}

Start-Process -FilePath $sandboxExe -ArgumentList "`"$wsbPath`""
Write-Host "Windows Sandbox is starting. A PowerShell window opens inside it when setup is done."
