<#
.SYNOPSIS
    Builds every homm2-modern component: cnc-ddraw, wing32, ogg-winmm and dpwebsp.

.DESCRIPTION
    Two ways to build, with the same results:

      msvc  Visual Studio 2022 or later, with "Desktop development with C++".
      gcc   w64devkit (GCC for Windows, free and open source). The script
            downloads a pinned version once into .tools\, checks its SHA-256,
            and uses it from there. Nothing is installed system-wide.

    "auto" (the default) uses Visual Studio when it is installed, otherwise
    GCC. The binaries go to out\<compiler>-<configuration>\, together with the
    recommended ini files (settings\), the component licenses and the source
    commit of each component.

.EXAMPLE
    .\build.ps1
.EXAMPLE
    .\build.ps1 -Compiler gcc
.EXAMPLE
    .\build.ps1 -Compiler msvc -Configuration Debug
#>
[CmdletBinding()]
param(
    [ValidateSet('auto', 'msvc', 'gcc')]
    [string]$Compiler = 'auto',

    [ValidateSet('Release', 'Debug')]
    [string]$Configuration = 'Release',

    # Where the binaries go (default: out\ next to this script).
    [string]$OutDir = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

# ---- pinned GCC toolchain ---------------------------------------------------
# w64devkit, x86 edition: GCC that makes 32-bit Windows binaries (DirectPlay
# and the game are 32-bit). https://github.com/skeeto/w64devkit
$W64Version = '2.11.0'
$W64File    = "w64devkit-x86-$W64Version.7z.exe"
$W64Url     = "https://github.com/skeeto/w64devkit/releases/download/v$W64Version/$W64File"
$W64Sha256  = 'F7E8C79EACC4CBDD718A4CBB6519F2F370311017DC08F7750ABEDB4340D1B65D'

$Root  = $PSScriptRoot
$Tools = Join-Path $Root '.tools'
if (-not $OutDir) { $OutDir = Join-Path $Root 'out' }

function Write-Step([string]$text) { Write-Host "`n==> $text" -ForegroundColor Cyan }

function Invoke-Checked([string]$what, [scriptblock]$cmd) {
    & $cmd
    if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" }
}

# ---- sources ------------------------------------------------------------------

function Initialize-Sources {
    $missing = @('cnc-ddraw', 'wing32', 'ogg-winmm', 'dpwebsp') |
        Where-Object { -not (Test-Path (Join-Path $Root "$_\*")) }
    if (-not $missing) { return }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw "Missing component folders ($($missing -join ', ')). Clone with: git clone --recurse-submodules <url>"
    }
    Write-Step "Fetching submodules: $($missing -join ', ')"
    Invoke-Checked 'git submodule update' { git -C $Root submodule update --init --recursive }
}

function Get-SourceCommit([string]$dir) {
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $c = git -C $dir rev-parse HEAD 2>$null
        if ($LASTEXITCODE -eq 0 -and $c) {
            $dirty = git -C $dir status --porcelain --untracked-files=no 2>$null
            if ($dirty) { return "$c (with local changes)" }
            return $c
        }
    }
    return 'unknown'
}

# ---- Visual Studio ------------------------------------------------------------

function Find-VisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) { return $null }
    $path = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $path) { return $null }
    $msbuild = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
    $vcvars = Join-Path $path 'VC\Auxiliary\Build\vcvars32.bat'
    if (-not $msbuild -or -not (Test-Path $vcvars)) { return $null }
    return [pscustomobject]@{ Path = $path; MSBuild = $msbuild; VcVars = $vcvars; VsWhereDir = Split-Path $vswhere }
}

function Build-Msvc($vs, [string]$stage, [string]$obj) {
    $cfg = $Configuration

    Write-Step "cnc-ddraw (MSBuild, $cfg|x86)"
    Invoke-Checked 'cnc-ddraw' { & $vs.MSBuild (Join-Path $Root 'cnc-ddraw\cnc-ddraw.sln') -nologo -v:m -m "-p:Configuration=$cfg" '-p:Platform=x86' }
    Copy-Item (Join-Path $Root "cnc-ddraw\bin\$cfg\ddraw.dll") $stage

    Write-Step "dpwebsp (MSBuild, $cfg|x86)"
    Invoke-Checked 'dpwebsp' { & $vs.MSBuild (Join-Path $Root 'dpwebsp\dpwebsp.sln') -nologo -v:m -m "-p:Configuration=$cfg" '-p:Platform=x86' }
    foreach ($f in 'dpwebsp.dll', 'dpwebsp.ini', 'dplayx.dll', 'dplay.dll', 'dptest.exe') {
        Copy-Item (Join-Path $Root "dpwebsp\bin\$cfg\$f") $stage
    }

    Write-Step "ogg-winmm (MSBuild, $cfg|x86)"
    Invoke-Checked 'ogg-winmm' { & $vs.MSBuild (Join-Path $Root 'ogg-winmm\ogg-winmm.sln') -nologo -v:m -m "-p:Configuration=$cfg" '-p:Platform=x86' }
    Copy-Item (Join-Path $Root "ogg-winmm\bin\$cfg\winmm.dll") $stage

    # wing32's project is in the VS 2008 format, which MSBuild no longer
    # reads; build its single source file with cl directly (same settings).
    Write-Step "wing32 (cl, $cfg)"
    $src = Join-Path $Root 'wing32'
    $flags = if ($cfg -eq 'Debug') { '/Od /Zi /MTd /D_DEBUG' } else { '/O2 /MT /DNDEBUG' }
    $bat = Join-Path $obj 'wing32.cmd'
    @"
@echo off
set "PATH=$($vs.VsWhereDir);%PATH%"
call "$($vs.VcVars)" >nul || exit /b 1
cd /d "$obj"
cl /nologo $flags /DWIN32 /D_WINDOWS /D_USRDLL /LD "$src\wing32.cpp" /Fe:wing32.dll /link /DEF:"$src\wing32.def" gdi32.lib user32.lib
"@ | Set-Content -Encoding ASCII $bat
    Invoke-Checked 'wing32' { cmd /c "`"$bat`"" }
    Copy-Item (Join-Path $obj 'wing32.dll') $stage
}

# ---- GCC (w64devkit) ----------------------------------------------------------

function Get-W64devkit {
    $dir = Join-Path $Tools "w64devkit-x86-$W64Version"
    $gcc = Join-Path $dir 'bin\gcc.exe'
    if (Test-Path $gcc) { return (Join-Path $dir 'bin') }

    New-Item -ItemType Directory -Force $Tools | Out-Null
    $pkg = Join-Path $Tools $W64File
    if (-not (Test-Path $pkg)) {
        Write-Step "Downloading w64devkit $W64Version (about 60 MB)"
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
        try { Invoke-WebRequest -Uri $W64Url -OutFile "$pkg.part" -UseBasicParsing }
        finally { $ProgressPreference = $old }
        Move-Item "$pkg.part" $pkg -Force
    }
    $hash = (Get-FileHash -Algorithm SHA256 $pkg).Hash
    if ($hash -ne $W64Sha256) {
        Remove-Item $pkg -Force
        throw "w64devkit download has the wrong SHA-256 ($hash); deleted it. Expected $W64Sha256."
    }

    Write-Step "Unpacking w64devkit into $dir"
    $tmp = Join-Path $Tools 'unpack'
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    # a 7-Zip self-extractor: -o<folder> -y
    $p = Start-Process -FilePath $pkg -ArgumentList "-o`"$tmp`"", '-y' -Wait -PassThru -WindowStyle Hidden
    if ($p.ExitCode -ne 0 -or -not (Test-Path (Join-Path $tmp 'w64devkit\bin\gcc.exe'))) {
        throw "Unpacking $W64File failed (exit code $($p.ExitCode))"
    }
    Move-Item (Join-Path $tmp 'w64devkit') $dir
    Remove-Item -Recurse -Force $tmp
    return (Join-Path $dir 'bin')
}

function Build-Gcc([string]$bin, [string]$stage, [string]$obj) {
    $env:PATH = "$bin;$env:PATH"
    $jobs = [Math]::Max(1, [int]$env:NUMBER_OF_PROCESSORS)
    $debug = $Configuration -eq 'Debug'

    Write-Step "cnc-ddraw (GCC, its own Makefile)"
    $dir = Join-Path $Root 'cnc-ddraw'
    Invoke-Checked 'cnc-ddraw clean' { make -C $dir -s clean }
    if ($debug) { Invoke-Checked 'cnc-ddraw' { make -C $dir "-j$jobs" WINDRES=windres DEBUG=1 } }
    else        { Invoke-Checked 'cnc-ddraw' { make -C $dir "-j$jobs" WINDRES=windres } }
    Copy-Item (Join-Path $dir 'ddraw.dll') $stage
    Invoke-Checked 'cnc-ddraw clean' { make -C $dir -s clean }   # its objects live in its source folders

    Write-Step "dpwebsp (GCC, Makefile)"
    $dir = Join-Path $Root 'dpwebsp'
    Invoke-Checked 'dpwebsp clean' { make -C $dir -s clean }
    if ($debug) { Invoke-Checked 'dpwebsp' { make -C $dir "-j$jobs" 'CFLAGS=-O0 -g -Wall -Wno-unknown-pragmas -Wno-format-truncation' 'LDFLAGS=-static' } }
    else        { Invoke-Checked 'dpwebsp' { make -C $dir "-j$jobs" } }
    foreach ($f in 'dpwebsp.dll', 'dpwebsp.ini', 'dplayx.dll', 'dplay.dll', 'dptest.exe') {
        Copy-Item (Join-Path $dir "bin\gcc\$f") $stage
    }

    Write-Step "ogg-winmm (GCC, Makefile)"
    $dir = Join-Path $Root 'ogg-winmm'
    Invoke-Checked 'ogg-winmm clean' { make -C $dir -s clean }
    if ($debug) { Invoke-Checked 'ogg-winmm' { make -C $dir "-j$jobs" 'CFLAGS=-std=gnu99 -O0 -g -w -D_DEBUG' 'LDFLAGS=-static' } }
    else        { Invoke-Checked 'ogg-winmm' { make -C $dir "-j$jobs" } }
    Copy-Item (Join-Path $dir 'bin\gcc\winmm.dll') $stage

    # wing32: one C-compatible source file (named .cpp), built as C so that
    # its exports keep their plain names, as wing32.def lists them.
    Write-Step "wing32 (GCC)"
    $src = Join-Path $Root 'wing32'
    $opt = if ($debug) { @('-O0', '-g') } else { @('-O2', '-s') }
    Invoke-Checked 'wing32' {
        gcc @opt -Wall -shared -static '-Wl,--enable-stdcall-fixup' -o (Join-Path $obj 'wing32.dll') `
            -x c (Join-Path $src 'wing32.cpp') -x none (Join-Path $src 'wing32.def') -lgdi32
    }
    Copy-Item (Join-Path $obj 'wing32.dll') $stage
}

# ---- main -----------------------------------------------------------------------

Initialize-Sources

$vs = $null
if ($Compiler -ne 'gcc') { $vs = Find-VisualStudio }
if ($Compiler -eq 'msvc' -and -not $vs) {
    throw 'Visual Studio with "Desktop development with C++" was not found. Use -Compiler gcc.'
}
$use = if ($vs) { 'msvc' } else { 'gcc' }

$stage = Join-Path $OutDir "$use-$($Configuration.ToLower())"
$obj = Join-Path $OutDir "obj\$use-$($Configuration.ToLower())"
foreach ($d in $stage, $obj) {
    if (Test-Path $d) { Remove-Item -Recurse -Force $d }
    New-Item -ItemType Directory -Force $d | Out-Null
}

if ($use -eq 'msvc') {
    Write-Host "Compiler: Visual Studio ($($vs.Path))"
    Build-Msvc $vs $stage $obj
}
else {
    $bin = Get-W64devkit
    Write-Host "Compiler: w64devkit $W64Version ($bin)"
    Build-Gcc $bin $stage $obj
}

# the recommended settings (they replace the components' default ini files)
Copy-Item (Join-Path $Root 'settings\ddraw.ini') $stage
Copy-Item (Join-Path $Root 'settings\winmm.ini') $stage

# licenses and sources, as each license asks
Write-Step 'Licenses and sources'
$lic = Join-Path $stage 'licenses'
New-Item -ItemType Directory -Force $lic | Out-Null
Copy-Item (Join-Path $Root 'cnc-ddraw\LICENSE') (Join-Path $lic 'cnc-ddraw-LICENSE.txt')
Copy-Item (Join-Path $Root 'cnc-ddraw\src\detours\LICENSE.md') (Join-Path $lic 'cnc-ddraw-detours-LICENSE.txt')
Copy-Item (Join-Path $Root 'dpwebsp\LICENSE') (Join-Path $lic 'dpwebsp-LICENSE.txt')
Copy-Item (Join-Path $Root 'wing32\COPYING') (Join-Path $lic 'wing32-COPYING.txt')
Copy-Item (Join-Path $Root 'ogg-winmm\LICENSE.txt') (Join-Path $lic 'ogg-winmm-LICENSE.txt')
Copy-Item (Join-Path $Root 'ogg-winmm\third_party\ogg\COPYING') (Join-Path $lic 'ogg-winmm-libogg-COPYING.txt')
Copy-Item (Join-Path $Root 'ogg-winmm\third_party\vorbis\COPYING') (Join-Path $lic 'ogg-winmm-libvorbis-COPYING.txt')

$sources = @"
Built $(Get-Date -Format 'yyyy-MM-dd') with $(if ($use -eq 'msvc') { 'Visual Studio' } else { "w64devkit $W64Version (GCC)" }), $Configuration.

Component   Files                                        License       Source commit
cnc-ddraw   ddraw.dll                                    MIT           $(Get-SourceCommit (Join-Path $Root 'cnc-ddraw'))
wing32      wing32.dll                                   LGPL-2.1+     $(Get-SourceCommit (Join-Path $Root 'wing32'))
ogg-winmm   winmm.dll                                    GPL-2.0       $(Get-SourceCommit (Join-Path $Root 'ogg-winmm'))
dpwebsp     dpwebsp.dll dpwebsp.ini dplayx.dll dplay.dll  MIT           $(Get-SourceCommit (Join-Path $Root 'dpwebsp'))
            dptest.exe

The full source of each component, at these commits, is in its repository
(listed in homm2-modern's README). wing32.dll (LGPL) and winmm.dll (GPL):
their source must be available to everyone who receives them.
ddraw.ini and winmm.ini are the recommended settings from homm2-modern's
settings folder.
"@
Set-Content -Encoding UTF8 (Join-Path $stage 'SOURCES.txt') $sources

Write-Step "Done: $stage"
Get-ChildItem $stage -File | Select-Object Name, @{ n = 'KB'; e = { [Math]::Ceiling($_.Length / 1KB) } } | Format-Table -AutoSize | Out-String | Write-Host
