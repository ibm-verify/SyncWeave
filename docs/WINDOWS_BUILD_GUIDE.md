# SyncWeave — Native Windows Build & Development Guide

This guide describes how to set up a native Windows development environment and build SyncWeave directly on Windows using PowerShell or Command Prompt, without requiring WSL, Docker, or Cygwin.

---

## 1. Prerequisites & Tool Installation

Install the required tools using `winget` in an Administrator PowerShell terminal:

```powershell
# 1. Java 21 (or Java 11) JDK
winget install EclipseAdoptium.Temurin.21.JDK

# 2. Apache Ant (1.10.15+)
winget install Apache.Ant

# 3. Python 3.9+
winget install Python.Python.3.11

# 4. Visual Studio 2022 Build Tools (Required for Win32 native C/C++ service/connectors)
winget install Microsoft.VisualStudio.2022.BuildTools --override "--passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"

# 5. Git for Windows
winget install Git.Git
```

---

## 2. Environment Configuration

### Option A: PowerShell (Recommended)
Dot-source the provided environment script in your PowerShell session:
```powershell
cd C:\path\to\SyncWeave
. .\setup_env.ps1
```

### Option B: Command Prompt (CMD)
```cmd
cd C:\path\to\SyncWeave
call setup_env.bat
```

### Required Environment Variables

| Variable | Recommended Value / Description |
| :--- | :--- |
| `JAVA_HOME` | Path to JDK (e.g., `C:\Program Files\Eclipse Adoptium\jdk-21.0.x-hotspot`) |
| `ANT_HOME` | Path to Apache Ant (e.g., `C:\Program Files\apache-ant-1.10.17`) |
| `TOOLS_HOME` | Path to SyncWeave tools (automatically set to `%SYNC_HOME%\tools`) |
| `PATH` | Must include `%JAVA_HOME%\bin`, `%ANT_HOME%\bin`, and `python` |

---

## 3. One-Time Setup: Apache Ivy

Ivy must be placed in Ant's `lib` folder so Ant's system classloader can resolve dependencies:

```powershell
Copy-Item .\ivy\ivy.jar "$env:ANT_HOME\lib\ivy.jar" -Force
```

---

## 4. Building the Project

### Step 1: Resolve Dependencies
Download third-party JARs into `lib/ivy/`:
```cmd
ant resolve rename_jars
```

### Step 2: Developer Build (`ant package`)
Compiles all Java code, OSGi bundles, and generates the Eclipse Configuration Editor (CE) RCP archives:
```cmd
ant package
```

**Key Outputs from `ant package`:**
- `export/jars/` — Core server and connector JARs (`miserver.jar`, `diserverapi.jar`, etc.)
- `export/osgi/embedded/` — OSGi plugin bundles
- `export/ce_eclipse/` — Configuration Editor platform zips (e.g. `eclipsece-win32.win32.x86_64.zip`)

### Step 3: Full Release Build (`ant images`)
Compiles Java, builds Windows Service binaries, generates Javadocs, and creates distributable ZIP packages in `ship/`:
```cmd
ant images
```

**Key Outputs from `ant images`:**
- `ship/zip_bundles/` — Distributable archives (`TDI_BaseWin.zip`, `TDI_ServerWinX86_64.zip`, `TDI_CEWin.zip`, etc.)
- `ship/install/` — Windows installer scripts (`install.bat`, `install_ce.vbs`)

---

## 5. Compiling Win32 Native Components (C/C++)

To compile or rebuild the 64-bit Windows Service executable (`ibmdiservice.exe`) and Win32 connectors:

```cmd
cd src\com\ibm\di\Win32\WinService
build.bat
```
Output executable: `src\com\ibm\di\Win32\WinService\bin64\ibmdiservice.exe`

---

## 6. Running Unit & Verification Tests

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

## 7. Troubleshooting Common Windows Build Issues

### 1. `JAVA_HOME is not defined correctly`
- Verify that `JAVA_HOME` points to a full JDK containing `bin\javac.exe`, not a JRE.

### 2. `python: command not found` or `python.exe was not found`
- In Windows Settings $\to$ "Manage App Execution Aliases", disable the Windows Store "App Installer" aliases for `python.exe` and `python3.exe`, or install Python via `winget` with "Add to PATH" checked.

### 3. Classpath colons splitting drive letters
- Ensure all paths in custom properties use semicolons (`;`) or Ant `<path>` structures. All core files (`rules_mk/tools_setup.xml`) have been migrated to `${path.separator}`.

### 4. MSVC Compiler / NMake not found
- Run the build from a "x64 Native Tools Command Prompt for VS 2022" or ensure `setup_env.bat` / `setup_env.ps1` successfully locates `vcvarsall.bat`.
