# SyncWeave - Native Windows Build & Development Guide

This guide describes how to set up a native Windows development environment and build SyncWeave directly on Windows using PowerShell or Command Prompt, without requiring WSL, Docker, or Cygwin.

---

## 1. Prerequisites & Tool Installation

To build without installing anything on your computer, use Windows Sandbox instead (section 6).

**JDK and installer JREs.** From the repository root, run:

```powershell
.\setup-jdk.ps1
```

This downloads the IBM Semeru 21 JDK and unpacks it into `adks\ibm\jdk\windows-x64`. It also saves the six JREs that `ant images` bundles into the install packages in `adks\ibm\jre`. Each file is checked against its published SHA-256, and both folders are ignored by git. Nothing is installed. An installed JDK 21 (Temurin, Semeru, Oracle) also works for compiling, but `ant images` still needs the JREs from `setup-jdk.ps1`.

**Other tools.** Install these with `winget` in an Administrator PowerShell terminal, or any other way:

```powershell
# Apache Ant (1.10.15+)
winget install Apache.Ant

# Python 3.9+, then lxml for the TMS XML to .properties conversion
winget install Python.Python.3.11
python -m pip install lxml

# Visual Studio 2022 Build Tools (only to rebuild the Win32 native service and connectors; see section 5)
winget install Microsoft.VisualStudio.2022.BuildTools --override "--passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"

# Git for Windows
winget install Git.Git
```

---

## 2. Environment Configuration

Dot-source the environment script in each new PowerShell session (Windows PowerShell 5.1 or PowerShell 7+). Without the leading `. ` its settings are lost when it ends:
```powershell
cd C:\path\to\SyncWeave
. .\setup_env.ps1
```

If Windows refuses to run scripts, allow local scripts for your account once:
```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

The script sets up the session and reports `[OK]`, `[WARN]` or `[INFO]` for each tool:

| Item | What `setup_env.ps1` does |
| :--- | :--- |
| JDK | Keeps `JAVA_HOME` if it points to a JDK; otherwise looks in `adks\ibm\jdk\windows-x64` (from `setup-jdk.ps1`), then under Program Files (Adoptium, Semeru, Java). Puts its `bin` first on `PATH` |
| Installer JREs | Counts the JREs in `adks\ibm\jre`; `ant images` needs all six |
| Ant | Keeps `ANT_HOME` if valid; otherwise looks in `ant\apache-ant-*`, `C:\Program Files\apache-ant-*`, `C:\apache-ant-*` and `C:\tools\apache-ant-*`, then `PATH` |
| Ivy | Adds `-lib ivy\ivy.jar` to `ANT_ARGS`, unless `ivy.jar` is already in `ANT_HOME\lib` |
| Python | Runs each `python.exe` on `PATH` and uses the first working Python 3, including the Microsoft Store Python (but not the "Python was not found" stub). Checks that `lxml` imports |
| MSVC | Finds the VS 2022 C++ tools with `vswhere` and sets `VCVARSALL_BAT`; if there are none, it tells you to add `-Dskip.win32.native=true` |
| Notes SDK | Checks `NOTES_SDK_HOME` / `NOTES_SDK_INCLUDE` if set (only for `domchdet.dll`) |
| Other | Sets `SYNC_HOME` to the checkout and `TOOLS_HOME` to its `tools` folder |

---

## 3. Apache Ivy

Ivy must be on Ant's own classpath. `setup_env.ps1` does that with `ANT_ARGS`, so there is nothing to do. If you run Ant without `setup_env.ps1`, either set it yourself or copy the jar into the Ant installation:

```powershell
$env:ANT_ARGS = '-lib "' + (Resolve-Path .\ivy\ivy.jar) + '"'
```

---

## 4. Building the Project

Run these in the PowerShell session where you loaded `setup_env.ps1`. Without the VS 2022 C++ tools, add `"-Dskip.win32.native=true"` to each `ant` command (in quotes, because PowerShell splits `-D…=…` otherwise). The prebuilt native files are then packaged (see section 5).

### Step 1: Resolve Dependencies
Download third-party JARs into `lib/ivy/`:
```powershell
ant resolve rename_jars
```

### Step 2: Developer Build (`ant package`)
Compiles all Java code, OSGi bundles, and generates the Eclipse Configuration Editor (CE) RCP archives:
```powershell
ant package
```

**Key Outputs from `ant package`:**
- `export/jars/` - Core server and connector JARs (`miserver.jar`, `diserverapi.jar`, etc.)
- `export/osgi/embedded/` - OSGi plugin bundles
- `export/ce_eclipse/` - Configuration Editor platform zips (e.g. `eclipsece-win32.win32.x86_64.zip`)

### Step 3: Full Release Build (`ant images`)
Compiles Java, generates Javadocs, and creates the distributable bundles and the install packages for every platform in `ship/`. It needs the six JREs from `setup-jdk.ps1` in `adks\ibm\jre`. It packages the native binaries that are in the tree; to rebuild those first, see section 5:
```powershell
ant resolve rename_jars images
```

**Key Outputs from `ant images`:**
- `ship/zip_bundles/` - Distributable archives (`TDI_BaseWin.zip`, `TDI_ServerWinX86_64.zip`, `TDI_CEWin.zip`, etc.)
- `ship/install/` - Install packages: `SyncWeave-<version>-win32-x86_64.zip` and `.tgz` files for Linux x86_64, Linux s390x, AIX ppc64 and macOS x86_64 / aarch64, each with its install scripts and JRE

**Files the build rewrites.** A build in your checkout rewrites a few committed files: the jars in `lib/ivy` (`rename_jars`), `examples/MSOutlook/MSOutlookConnector.jar`, and a `build.xml` under `tools/eclipse/eclipse_runtime` (PDE). Don't commit them; put them back with:
```powershell
git restore lib/ivy examples/MSOutlook/MSOutlookConnector.jar tools/eclipse
```

---

## 5. Compiling Win32 Native Components (C/C++)

The native parts need the Visual Studio 2022 Build Tools from step 1. Each `build.bat` sets up a **64-bit** MSVC environment by itself (through `src\com\ibm\di\Win32\msvc_x64_env.bat`), unless the shell already is one, such as an "x64 Native Tools Command Prompt". A 32-bit prompt is switched to x64, because its x86 tools cannot link the `/MACHINE:X64` builds. Every `build.bat` exits non-zero when anything fails.

| Component | Built by | Output | Needs |
| :--- | :--- | :--- | :--- |
| Windows Service `ibmdiservice.exe` | `ant compile` (target `compile-win32-service`) | `src\com\ibm\di\Win32\WinService\bin64\` | MSVC |
| Windows Users and Groups connector `WindowsUsers.dll` | `ant compile-win32-connectors` (optional) | copied to `lib\64\` | MSVC, `JAVA_HOME` |
| Domino Change Detection connector `domchdet.dll` | `ant compile-win32-connectors` (optional) | copied to `lib\64\` | MSVC, `JAVA_HOME`, Notes C API SDK |

- `ant compile` fails if `ibmdiservice.exe` does not build. To build without MSVC, pass `-Dskip.win32.native=true`; the committed `bin64\ibmdiservice.exe` is then kept and packaged.
- `ant package` and `ant images` do not compile native code. They package the `ibmdiservice.exe` in `WinService\bin64` and the DLLs in `lib\64`, which are committed prebuilt binaries unless you rebuilt them.
- `ant compile-win32-connectors` overwrites the prebuilt DLLs in `lib\64`, so `git status` shows them as changed afterwards.
- The JNI headers come from `%JAVA_HOME%\include` and `%JAVA_HOME%\include\win32` (any current JDK). Set `JNI_INCLUDE` to use another folder that holds `jni.h`.

### Notes C API SDK (only for `domchdet.dll`)

The HCL (formerly IBM) Notes/Domino C API SDK, release 8.5 or later, is not in this repository. Download it from HCL and tell the build where it is with either:

| Variable | Meaning |
| :--- | :--- |
| `NOTES_SDK_HOME` | SDK root. Must hold `include\global.h`, and the 64-bit `notes.lib` in `lib\mswin64`, `lib\64` or `lib` |
| `NOTES_SDK_INCLUDE` and `NOTES_SDK_LIB` | The folder with `global.h` and the folder with the 64-bit `notes.lib`, if your layout differs |

```powershell
$env:NOTES_SDK_HOME = "C:\notesapi"
ant compile-win32-connectors
```

Without any of these, `ant compile-win32-connectors` builds `WindowsUsers.dll`, skips `domchdet.dll` with a warning and keeps the prebuilt one. If a variable is set but points to the wrong place, the build stops and names the missing file. For compatibility, `%ADKS_ROOT%\ibm\notes\8.5` is used when only `ADKS_ROOT` is set.

### Building one component by hand

```cmd
cd src\com\ibm\di\Win32\WinService
build.bat
```
The same works in `NT4UserMetaDataConnector` and `DominoChangeDetectionConnector`; their output stays in that folder's `bin64\` (nothing is copied to `lib\64`).

---

## 6. Optional: Build in Windows Sandbox (`launchSandbox.ps1`)

`launchSandbox.ps1` opens a throwaway Windows Sandbox with this checkout in it, so you can try the build on a clean Windows without changing your own machine. It is optional; nothing else in the build uses it.

**Host requirements**
- Windows 10 or 11 Pro, Enterprise or Education, with virtualization turned on in the firmware (BIOS/UEFI).
- The Windows Sandbox feature, enabled once in an Administrator PowerShell, then restart:
  ```powershell
  Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All
  ```
- Enough free memory for the sandbox (8 GB by default, change with `-MemoryMB`).

**Usual use.** With no switches the script downloads the tools, builds on the sandbox's own disk and copies the output back to your checkout:

```powershell
# From the repository root on the host
.\launchSandbox.ps1
```

This is the same as `.\launchSandbox.ps1 -InstallTools -CopyRepo -CopyBack`. Turn any of the three off with `:$false`, for example `-CopyBack:$false`.

A setup window shows progress while it copies the checkout and downloads the tools. Windows Sandbox has no `winget`, so `-InstallTools` downloads portable Apache Ant, Python and `lxml`, checks each against a pinned checksum, then runs `setup-jdk.ps1` for the IBM Semeru JDK and the installer JREs. Then a build window opens in `C:\build\SyncWeave` with `setup_env.ps1` loaded and Ivy on Ant's classpath. Run:

```powershell
Invoke-SandboxBuild images
```

`Invoke-SandboxBuild` logs per-target timings to `sandbox-build.log` and copies `export`, `ship` and the logs back to the checkout on the host. After a build with plain `ant`, run `Save-BuildOutput` to do that copy; the window reminds you. Without MSVC, `-Dskip.win32.native=true` is added for you.

| Option | Effect |
| :--- | :--- |
| `-InstallTools` (default) | Downloads Ant, Python and `lxml` and runs `setup-jdk.ps1` in the sandbox (needs network). Off when `-ToolsPath` or `-NoNetwork` is given |
| `-InstallMsvc` | Also installs the VS 2022 C++ Build Tools (takes a long time) |
| `-ToolsPath D:\portable-tools` | Maps a folder of unpacked JDK, Ant and Python read-only to `C:\Tools` instead of downloading (looks for `bin\javac.exe`, `bin\ant.bat` and `python.exe`) |
| `-CopyRepo` (default) | Copies the checkout (without `.git`, `export` and `ship`) to `C:\build\SyncWeave` and builds there. `-CopyRepo:$false` builds in the checkout mapped to `C:\SyncWeave`, which is much slower |
| `-CopyBack` (default) | Maps the checkout read-write so `export`, `ship` and the logs can be copied back. With `-CopyBack:$false` the output is lost when the sandbox closes |
| `-NotesSdkPath` | Maps the Notes C API SDK read-only to `C:\NotesSDK` and sets `NOTES_SDK_HOME` |
| `-NoNetwork` | Turns off networking (then `ant resolve` and `-InstallTools` cannot work) |
| `-ConfigOnly` | Only writes the `.wsb` file and prints its path |

On many Windows versions only one sandbox can run at a time, and everything inside it is discarded when you close it.

---

## 7. Running Unit & Verification Tests

### Unit Tests
```cmd
cd unit_tests\bin
runTestSuite.bat
```

### Configuration Verification Tests (CVT)
```cmd
cd unit_tests\bin
runcvt.bat
```

---

## 8. Troubleshooting Common Windows Build Issues

### 1. `JAVA_HOME is not defined correctly`
- Verify that `JAVA_HOME` points to a full JDK containing `bin\javac.exe`, not a JRE.

### 2. `python: command not found` or `python.exe was not found`
- In Windows Settings $\to$ "Manage App Execution Aliases", disable the Windows Store "App Installer" aliases for `python.exe` and `python3.exe`, or install Python via `winget` with "Add to PATH" checked.

### 3. Classpath colons splitting drive letters
- Ensure all paths in custom properties use semicolons (`;`) or Ant `<path>` structures. All core files (`rules_mk/tools_setup.xml`) have been migrated to `${path.separator}`.

### 4. MSVC Compiler / NMake not found
- Install the Visual Studio 2022 Build Tools with the C++ workload (step 1). The `build.bat` scripts find them with `vswhere`, or use the `vcvarsall.bat` that `setup_env.ps1` stores in `VCVARSALL_BAT`. You can also run the build from an "x64 Native Tools Command Prompt for VS 2022".
- To build without MSVC, pass `-Dskip.win32.native=true` to Ant.

### 5. `LNK1112: module machine type 'x64' conflicts with target machine type 'x86'`
- The 32-bit MSVC tools were used. Current `build.bat` scripts switch to x64 by themselves; if you call `nmake` directly, use an "x64 Native Tools Command Prompt".

### 6. `Notes C API SDK` errors when building `domchdet.dll`
- Set `NOTES_SDK_HOME` (or `NOTES_SDK_INCLUDE` and `NOTES_SDK_LIB`) as described in section 5. `notes.lib` must be the 64-bit one.
