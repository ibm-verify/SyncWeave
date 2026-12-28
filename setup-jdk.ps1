# Copyright contributors to the SyncWeave project
#
# SPDX-License-Identifier: Apache-2.0

<#
.SYNOPSIS
    Downloads the IBM Semeru JDK and JREs needed to build SyncWeave on Windows.

.DESCRIPTION
    Windows counterpart of setup-jdk.sh, at the same Semeru release.

      - The Windows x64 JDK is unpacked into adks\ibm\jdk\windows-x64\, where
        setup_env.ps1 looks first. It is kept apart from the Linux JDK that
        setup-jdk.sh puts in adks\ibm\jdk\, so both can live in one checkout
        (build-SyncWeave.ps1 builds the same checkout in WSL with the Linux JDK).
      - The six JRE archives the installers bundle (install\build.xml) are
        saved, not unpacked, into adks\ibm\jre\ under the same names that
        setup-jdk.sh uses, so either script's downloads serve both.

    Every file is checked against the SHA-256 that Semeru publishes next to it
    (<file>.sha256.txt), pinned below. Files that are already there with the
    right hash, and a JDK that is already unpacked, are not downloaded again.
    Both folders are in .gitignore.

    Uses curl.exe and tar.exe, which ship with Windows 10 1803 and later.
    Works in Windows PowerShell 5.1 and PowerShell 7.

.PARAMETER RepoPath
    The SyncWeave checkout. Defaults to the folder this script is in.

.PARAMETER SkipJdk
    Do not download the Windows JDK.

.PARAMETER SkipJre
    Do not download the installer JREs.

.PARAMETER Force
    Download and unpack everything again, even if it is already there.

.EXAMPLE
    .\setup-jdk.ps1

.EXAMPLE
    .\setup-jdk.ps1 -SkipJre
#>
[CmdletBinding()]
param(
    [string]$RepoPath,
    [switch]$SkipJdk,
    [switch]$SkipJre,
    [switch]$Force
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# --- The Semeru release (keep in step with setup-jdk.sh) ----------------------
$SemeruTag = 'jdk-21.0.13.10'
$BaseUrl   = "https://github.com/ibmruntimes/semeru21-binaries/releases/download/$SemeruTag"

# SHA-256 from each file's published .sha256.txt.
$Jdk = @{ File = 'ibm-semeru-open-jdk_x64_windows_21.0.13.10.zip'
          Sha256 = '62ffb46c730ac3b3b64d8ee5c9e87dc2aaafc63d26dae19cf8470d0a80b00e97' }
$Jres = @(
    @{ File = 'ibm-semeru-open-jre_x64_linux_21.0.13.10.tar.gz';   Sha256 = '955d3764cc4803a4aabaa0ddc98675fe107567d293c20b8a6060375768cc8983' },
    @{ File = 'ibm-semeru-open-jre_x64_windows_21.0.13.10.zip';    Sha256 = '69016a83aec5183a19f04a2348ae75a9dc528eeed6946580221144248f8c4b3b' },
    @{ File = 'ibm-semeru-open-jre_s390x_linux_21.0.13.10.tar.gz'; Sha256 = '0734c45dc99427d4caa06ca6ebbd64e74a521f7b68017f978cd2f390d1e62b7f' },
    @{ File = 'ibm-semeru-open-jre_ppc64_aix_21.0.13.10.tar.gz';   Sha256 = '595f4e9e7b4270b114344dafab3200821ebd5d74767bcf6056faf2ccbbabfe59' },
    @{ File = 'ibm-semeru-open-jre_aarch64_mac_21.0.13.10.tar.gz'; Sha256 = 'c78a0cf14d071749776d28aedbfbabf101d4cac9a30af8145068213bd1c2921d' },
    @{ File = 'ibm-semeru-open-jre_x64_mac_21.0.13.10.tar.gz';     Sha256 = 'aa76fe17c9b3c3afd3385bb4b7a1bdca8808991c4dc8c567a82657b3d500547e' }
)
# The JDK zip unpacks to one jdk-21.0.13* folder.
$JdkFolderPattern = 'jdk-21.0.13*'

# --- Helpers ----------------------------------------------------------------
function Test-Sha256([string]$path, [string]$expected) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    return ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -eq $expected)
}

# Runs a program and, until it exits, shows a progress bar with a spinner, the
# elapsed time and whatever $Status returns. Returns the exit code. Progress
# goes to the progress stream, so it never mixes into redirected output.
function Invoke-NativeWithProgress([string]$exe, [string[]]$arguments, [string]$activity, [scriptblock]$status) {
    $argString = ($arguments | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
    $psi = New-Object Diagnostics.ProcessStartInfo ((Get-Command $exe).Source), $argString
    $psi.UseShellExecute = $false
    $proc = [Diagnostics.Process]::Start($psi)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $spinner = '|/-\'
    $tick = 0
    while (-not $proc.WaitForExit(500)) {
        $detail = ''
        if ($status) { try { $detail = [string](& $status) } catch { } }
        Write-Progress -Activity $activity -Status ('{0} {1:hh\:mm\:ss} elapsed  {2}' -f $spinner[$tick++ % 4], $timer.Elapsed, $detail)
    }
    $proc.WaitForExit()
    Write-Progress -Activity $activity -Completed
    return $proc.ExitCode
}

# Downloads to <dest>.part, checks the hash, then renames, so an interrupted
# or bad download never leaves a file with the real name behind.
function Get-VerifiedFile([string]$file, [string]$sha256, [string]$destDir) {
    $dest = Join-Path $destDir $file
    $part = "$dest.part"
    if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force }
    Write-Host "  Downloading $file ..."
    $sizeStatus = { if (Test-Path -LiteralPath $part) { '{0:N1} MB downloaded' -f ((Get-Item -LiteralPath $part).Length / 1MB) } }.GetNewClosure()
    $curlExit = Invoke-NativeWithProgress 'curl.exe' @('--fail', '--location', '--silent', '--show-error', '--retry', '3',
        '--output', $part, "$BaseUrl/$file") "Downloading $file" $sizeStatus
    if ($curlExit -ne 0) {
        if (Test-Path -LiteralPath $part) { Remove-Item -LiteralPath $part -Force }
        throw "Download failed (curl exit $curlExit): $BaseUrl/$file"
    }
    $actual = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash
    if ($actual -ne $sha256) {
        Remove-Item -LiteralPath $part -Force
        throw "SHA-256 mismatch for $file`n  expected $sha256`n  got      $actual"
    }
    Move-Item -LiteralPath $part -Destination $dest -Force
    return $dest
}

# --- Main -------------------------------------------------------------------
# Windows PowerShell 5.1 leaves $PSScriptRoot empty in param() defaults.
if (-not $RepoPath) { $RepoPath = Split-Path -Parent $MyInvocation.MyCommand.Path }
if (-not (Test-Path -LiteralPath (Join-Path $RepoPath 'build.xml'))) {
    throw "No build.xml in $RepoPath. Pass -RepoPath with the SyncWeave checkout."
}
$repo = (Get-Item -LiteralPath $RepoPath).FullName.TrimEnd('\')
foreach ($tool in 'curl.exe', 'tar.exe') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool was not found (it ships with Windows 10 1803 and later)." }
}

$jdkDir = Join-Path $repo 'adks\ibm\jdk\windows-x64'
$jreDir = Join-Path $repo 'adks\ibm\jre'

if (-not $SkipJdk) {
    Write-Host "Semeru JDK ($SemeruTag, Windows x64) -> $jdkDir"
    New-Item -ItemType Directory -Path $jdkDir -Force | Out-Null
    $existing = Get-ChildItem -LiteralPath $jdkDir -Directory -Filter $JdkFolderPattern -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\javac.exe') } | Select-Object -First 1
    if ($existing -and -not $Force) {
        Write-Host "  Already there: $($existing.FullName)"
    } else {
        if ($existing) { Remove-Item -LiteralPath $existing.FullName -Recurse -Force }
        $zip = Get-VerifiedFile $Jdk.File $Jdk.Sha256 $jdkDir
        Write-Host "  Unpacking ..."
        $tarExit = Invoke-NativeWithProgress 'tar.exe' @('-xf', $zip, '-C', $jdkDir) "Unpacking $($Jdk.File)"
        Remove-Item -LiteralPath $zip -Force
        if ($tarExit -ne 0) { throw "Unpacking $($Jdk.File) failed (tar exit $tarExit)." }
        $existing = Get-ChildItem -LiteralPath $jdkDir -Directory -Filter $JdkFolderPattern |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin\javac.exe') } | Select-Object -First 1
        if (-not $existing) { throw "No $JdkFolderPattern folder with bin\javac.exe after unpacking $($Jdk.File)." }
        Write-Host "  JDK ready: $($existing.FullName)"
    }
}

if (-not $SkipJre) {
    Write-Host "Semeru installer JREs ($SemeruTag) -> $jreDir"
    New-Item -ItemType Directory -Path $jreDir -Force | Out-Null
    foreach ($jre in $Jres) {
        $path = Join-Path $jreDir $jre.File
        if (-not $Force -and (Test-Sha256 $path $jre.Sha256)) {
            Write-Host "  Already there: $($jre.File)"
            continue
        }
        if (-not $Force -and (Test-Path -LiteralPath $path)) { Write-Host "  $($jre.File) is there but its SHA-256 does not match; downloading it again." }
        [void](Get-VerifiedFile $jre.File $jre.Sha256 $jreDir)
    }
    Write-Host "  JREs ready."
}

Write-Host 'Done.'
