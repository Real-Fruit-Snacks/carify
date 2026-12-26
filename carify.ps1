<#
.SYNOPSIS
    Prepare an MP4 for Uconnect USB playback.
.DESCRIPTION
    Writes an MP4 with 8-bit H.264 video (Baseline/Main/High, level 4.1 or lower,
    fits 1280x720) and AAC stereo audio up to 48 kHz, moov atom first. Streams that already
    comply are copied, not re-encoded. If a drive labelled MOVIES is present the
    result replaces a matching file there after the transfer completes.

    Environment: CARIFY_USB_DIR copies to that folder instead of looking for a
    MOVIES drive. CARIFY_THEME=light for light terminals. NO_COLOR for plain output.

    https://github.com/Real-Fruit-Snacks/carify - MIT
.PARAMETER In
    Input video file.
.PARAMETER Out
    Output file. Defaults to <input-name>-car.mp4 next to the input.
.PARAMETER Force
    Overwrite the output file if it already exists.
.PARAMETER DryRun
    Probe the input and print the plan and the ffmpeg command it would run, one
    argument per line, without converting, writing or copying anything.
.PARAMETER NoUsb
    Don't copy the result to a drive labelled MOVIES.
.PARAMETER MaxHeight
    Largest frame height to allow. Default 720. The width limit is MaxHeight x 16/9.
.PARAMETER Help
    Print usage and examples.
.PARAMETER Version
    Print the version and exit.
.EXAMPLE
    carify.ps1 movie.mkv
.EXAMPLE
    carify.ps1 movie.mkv D:\out.mp4 -Force
.EXAMPLE
    carify.ps1 movie.mkv -MaxHeight 1080
.EXAMPLE
    carify.ps1 movie.mkv -DryRun
#>
[CmdletBinding(DefaultParameterSetName = 'Convert')]
param(
    [Parameter(ParameterSetName = 'Convert', Position = 0)][string]$In,
    [Parameter(ParameterSetName = 'Convert', Position = 1)][string]$Out,
    [Parameter(ParameterSetName = 'Convert')][switch]$Force,
    [Parameter(ParameterSetName = 'Convert')][switch]$DryRun,
    [Parameter(ParameterSetName = 'Convert')][switch]$NoUsb,
    [Parameter(ParameterSetName = 'Convert')][string]$MaxHeight = '720',
    [Parameter(ParameterSetName = 'Help', Mandatory = $true)][switch]$Help,
    [Parameter(ParameterSetName = 'Version', Mandatory = $true)][switch]$Version
)

# Stop at the first thing that goes wrong, a misspelled name included, instead of carrying on without it.
Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false   # programs report through their exit code, checked after each

$CarifyVersion = '1.5.1'
if ($Version) { Write-Output "carify $CarifyVersion"; exit 0 }

# --- output ----------------------------------------------------------------
# Use the RFS status colors only on interactive terminals.
$esc = [char]27
$useColor = -not $env:NO_COLOR -and -not [Console]::IsErrorRedirected -and $env:TERM -ne 'dumb' -and
    ($PSVersionTable.PSVersion.Major -ge 7 -or $env:WT_SESSION -or $env:TERM_PROGRAM)
$palette = @{
    nightshift = @{ tag = '255;146;84'; info = '116;184;232'; ok = '61;220;151'; warn = '255;194;71'; err = '255;92;108' }
    dayshift   = @{ tag = '173;61;10';  info = '24;85;129';   ok = '18;114;71';  warn = '136;88;0';   err = '185;28;46' }
}
$theme = if ($env:CARIFY_THEME -in @('dayshift', 'light')) { $palette.dayshift } else { $palette.nightshift }
$prefix = @{ tag = '[i]'; info = '[i]'; ok = '[ok]'; warn = '[!]'; err = '[x]' }
function Write-Status([string]$Label, [string]$Text, [string]$Kind = 'info') {
    $pad = "$($prefix[$Kind]) $Label".PadRight(12)
    if ($useColor) { [Console]::Error.WriteLine("$esc[38;2;$($theme[$Kind])m$pad$esc[0m $Text") }
    else { [Console]::Error.WriteLine("$pad $Text") }
}
function Exit-Carify([string]$Text, [int]$Code = 1) { Write-Status 'Error' $Text 'err'; exit $Code }
function Get-Reason($Err) { $Err.Exception.GetBaseException().Message }
trap { Exit-Carify (Get-Reason $_) }

# --- arguments -------------------------------------------------------------
if ($Help) {
    @"
Carify  $CarifyVersion
Prepare an MP4 for Uconnect USB playback.

Usage   carify.ps1 <video> [output.mp4] [-DryRun] [-NoUsb] [-MaxHeight px] [-Force]
Plan    carify.ps1 "road trip.mkv" -DryRun
Save    carify.ps1 "road trip.mkv" -NoUsb

Carify saves <video-name>-car.mp4 next to the source. If a drive named
MOVIES is present, it also replaces the same-named file on that drive.
Use -Force to replace local output, -MaxHeight 720 for the default limit,
-Version for the version, or Get-Help .\carify.ps1 -Full for more options.
"@
    exit 0
}
if (-not $In) { Exit-Carify 'expected a video. Run carify.ps1 -Help for examples.' 2 }
if ($MaxHeight -notmatch '^[0-9]{1,8}$' -or [int]$MaxHeight -lt 144 -or [int]$MaxHeight -gt 4320) {
    Exit-Carify '-MaxHeight must be a whole number from 144 to 4320' 2
}
# MaxHeight is bound to a string so invalid input receives a usage diagnostic.
$heightLimit = [int][math]::Floor([int]$MaxHeight / 2) * 2
$MaxWidth = [int][math]::Floor(([math]::Floor($heightLimit * 16 / 9) + 1) / 2) * 2

foreach ($tool in 'ffmpeg', 'ffprobe') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        Exit-Carify "$tool not found. Install it with:  winget install Gyan.FFmpeg   (then open a new terminal)"
    }
}

# Files are handled with .NET, not Test-Path/Move-Item: PowerShell's providers
# read a colon in a Linux file name ("a: b.mkv") as a drive and fail.
$here = (Get-Location -PSProvider FileSystem).ProviderPath
function Get-FullPath([string]$Path) {
    try { [IO.Path]::GetFullPath([IO.Path]::Combine($here, $Path)) } catch { $null }
}
$inArg = $In
$In = Get-FullPath $In
if (-not $In -or -not [IO.File]::Exists($In)) { Exit-Carify "file not found: $inArg" }
if (-not $Out) {
    $stem = [IO.Path]::GetFileNameWithoutExtension($In)
    if (-not $stem) { $stem = [IO.Path]::GetFileName($In) }
    $Out = [IO.Path]::Combine([IO.Path]::GetDirectoryName($In), $stem + '-car.mp4')
}
$outArg = $Out
$Out = Get-FullPath $Out
if (-not $Out) { Exit-Carify "not a usable output path: $outArg" }
$outDir = [IO.Path]::GetDirectoryName($Out)
if (-not [IO.Directory]::Exists($outDir)) { Exit-Carify "output folder does not exist: $outDir" }

$isWin = $env:OS -eq 'Windows_NT'
$cmp = if ($isWin) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
# Read the actual file IDs without changing the timestamps on either file.
# Resolve hard links, short names and case-insensitive aliases.
function Test-SameFile([string]$A, [string]$B) {
    if ([string]::Equals($A, $B, $cmp)) { return $true }
    if (-not [IO.File]::Exists($A) -or -not [IO.File]::Exists($B)) { return $false }
    try {
        if (-not $isWin) {
            & /bin/test $A -ef $B
            if ($LASTEXITCODE -gt 1) { throw 'file comparison failed' }
            return $LASTEXITCODE -eq 0
        }
        if (-not ('Carify.FileIdentity' -as [type])) {
            Add-Type -ErrorAction Stop -TypeDefinition @"
using System;
using System.IO;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace Carify {
    public static class FileIdentity {
        [StructLayout(LayoutKind.Sequential)]
        private struct FileInfo {
            public uint Attributes;
            public System.Runtime.InteropServices.ComTypes.FILETIME Created, Accessed, Written;
            public uint Volume, SizeHigh, SizeLow, Links, IdHigh, IdLow;
        }
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle handle, out FileInfo info);
        private static FileInfo Read(string path) {
            using (FileStream file = File.Open(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
                FileInfo info;
                if (!GetFileInformationByHandle(file.SafeFileHandle, out info))
                    throw new Win32Exception(Marshal.GetLastWin32Error());
                return info;
            }
        }
        public static bool Same(string a, string b) {
            FileInfo first = Read(a), second = Read(b);
            return first.Volume == second.Volume && first.IdHigh == second.IdHigh && first.IdLow == second.IdLow;
        }
    }
}
"@
        }
        return [Carify.FileIdentity]::Same($A, $B)
    }
    catch { Exit-Carify "cannot compare $A and $B. $(Get-Reason $_)" }
}

function Save-StagedFile([string]$Stage, [string]$Path, [bool]$Replace) {
    if (Test-SameFile $In $Path) { throw "output would overwrite the input: $Path" }
    if ([IO.Directory]::Exists($Path)) { throw "a folder already exists at $Path" }
    if ($Replace -and [IO.File]::Exists($Path)) {
        if ([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) {
            throw "output is a link: $Path"
        }
        # Replace inside the destination directory. Never delete the old file first.
        [IO.File]::Replace($Stage, $Path, [NullString]::Value)
    }
    else { [IO.File]::Move($Stage, $Path) }
}
if (Test-SameFile $In $Out) { Exit-Carify "output would overwrite the input: $Out" }
if ([IO.Directory]::Exists($Out)) { Exit-Carify "output is a folder, not a file: $Out" }
if ([IO.File]::Exists($Out) -and -not $Force) {
    Exit-Carify "output already exists: $Out (use -Force to overwrite)"
}

# --- probe -----------------------------------------------------------------
# V (capital) skips cover art stored as a video stream. file: stops ffmpeg
# treating a name with colons as a protocol.
function Get-StreamInfo([string]$Select) {
    # Windows PowerShell takes a program's message for an error of the script's own when the output is redirected.
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & ffprobe -v error -select_streams $Select `
            -show_entries 'stream=codec_name,pix_fmt,profile,level,width,height,color_transfer,avg_frame_rate,r_frame_rate,channels,sample_rate' `
            -of 'default=noprint_wrappers=1' "file:$In" 2>$null
    }
    # PowerShell 7 gives a reason of its own here that has nothing to do with the program.
    catch { Exit-Carify "ffprobe could not start: $((Get-Command ffprobe).Source)" }
    if ($LASTEXITCODE -ne 0) { Exit-Carify "ffprobe could not read $In" }
    $info = @{}
    foreach ($line in @($lines)) {
        $k, $v = "$line" -split '=', 2
        if ($k -and -not $info.ContainsKey($k)) { $info[$k] = "$v".Trim() }
    }
    $info
}
function ConvertTo-Number($Value, [int]$Default) {
    $n = 0
    if ([int]::TryParse("$Value", [ref]$n) -and $n -ge 0) { $n } else { $Default }
}

$v = Get-StreamInfo 'V:0'
$a = Get-StreamInfo 'a:0'
$vcodec = $v['codec_name']; $vpix = $v['pix_fmt']; $vprof = $v['profile']
$vlevel = ConvertTo-Number $v['level'] 999
$vwidth = ConvertTo-Number $v['width'] 99999
$vheight = ConvertTo-Number $v['height'] 99999
$acodec = $a['codec_name']
$achan = ConvertTo-Number $a['channels'] 99
$arate = ConvertTo-Number $a['sample_rate'] 99999
# Frames per second as a fraction. 0/1 when the file gives none, which limits nothing.
[long]$fpsNum = 0; [long]$fpsDen = 1
foreach ($rate in $v['avg_frame_rate'], $v['r_frame_rate']) {
    if ($rate -match '^([1-9][0-9]*)/([1-9][0-9]*)$') { $fpsNum = $Matches[1]; $fpsDen = $Matches[2]; break }
}

if (-not $vcodec) { Exit-Carify "no video stream found in $In" }
$aDesc = if ($acodec) { "$acodec ${achan}ch" } else { 'none' }
$mode = if ($DryRun) { 'Dry run. No files will be written.' } else { 'Prepare MP4' }
Write-Status 'Carify' "$CarifyVersion  $mode" 'tag'
Write-Status 'Input' $In
Write-Status 'Source' "video $vcodec/$vpix/$vprof ${vwidth}x${vheight}  audio $aDesc"

# --- H.264 level -----------------------------------------------------------
# Whole-number division. / gives a fraction in PowerShell, and [int] rounds it.
function Get-Quotient([long]$Number, [long]$By) { [long](($Number - $Number % $By) / $By) }
function Get-QuotientUp([long]$Number, [long]$By) { Get-Quotient ($Number + $By - 1) $By }
# The frame FFmpeg's scale filter will make: inside the size box, same shape.
$fitW = [math]::Min($vwidth, $MaxWidth); $fitH = [math]::Min($vheight, $heightLimit)
$outW = $fitW; $outH = $fitH
if ($vwidth -gt 0 -and $vheight -gt 0) {
    $outW = [math]::Min($fitW, (Get-Quotient (2 * $fitH * [long]$vwidth + $vheight) (2 * $vheight)))
    $outH = [math]::Min($fitH, (Get-Quotient (2 * $fitW * [long]$vheight + $vwidth) (2 * $vwidth)))
}
$blocks = (Get-QuotientUp $outW 16) * (Get-QuotientUp $outH 16)
# H.264 table A-1: level, then its limits in 16x16 blocks per second, blocks per
# frame and kb/s (High profile). A frame too large for 4.1, which takes a raised
# -MaxHeight, gets the first level that holds it at its frame rate.
foreach ($row in (41, 245760, 8192, 62500), (42, 522240, 8704, 62500), (50, 589824, 22080, 168750), (51, 983040, 36864, 300000),
    (52, 2073600, 36864, 300000), (60, 4177920, 139264, 300000), (61, 8355840, 139264, 600000), (62, 16711680, 139264, 1000000)) {
    $level, $blockRate, $frameBlocks, $maxKbps = $row
    if ($blocks -gt $frameBlocks) { continue }
    # Keep one frame in $cut to stay within the level.
    $cut = Get-QuotientUp ($fpsNum * $blocks) ($blockRate * $fpsDen)
    if ($level -eq 41 -or $cut -le 1) { break }
}
# No level goes past 172 frames per second.
$cut = [math]::Max($cut, (Get-QuotientUp $fpsNum (172 * $fpsDen)))
$newNum = $fpsNum; $newDen = $fpsDen
if ($cut -gt 1) {
    # Dropping every second or third frame keeps motion even. If that would leave
    # fewer than film's 23.976, take the most whole frames the level allows.
    $newDen = $fpsDen * $cut
    if ($newNum * 1001 -lt 24000 * $newDen) { $newNum = Get-Quotient $blockRate $blocks; $newDen = 1 }
}
# At most two decimals, with a point in every locale.
function Format-FrameRate([long]$Number, [long]$By) {
    ((Get-Quotient (200 * $Number + $By) (2 * $By)) / 100).ToString('0.##', [Globalization.CultureInfo]::InvariantCulture)
}
$levelName = '{0}.{1}' -f (Get-Quotient $level 10), ($level % 10)

# --- decide ----------------------------------------------------------------
# Video is copied only if it's 8-bit 4:2:0 H.264 in a profile and level the
# head unit decodes, the frame already fits the size box, and the frame rate
# fits the level. The label alone isn't enough: some files claim 4.1 and exceed it.
$goodProfiles = 'Constrained Baseline', 'Baseline', 'Main', 'High'
if ($vcodec -ne 'h264' -or $vpix -ne 'yuv420p' -or $vprof -notin $goodProfiles -or
    $vlevel -gt $level -or $cut -gt 1 -or $vwidth -gt $MaxWidth -or $vheight -gt $heightLimit -or
    ($level -gt 41 -and $vlevel -lt $level)) {
    $slower = ''; $drop = ''
    if ($cut -gt 1) {
        $slower = ", $(Format-FrameRate $newNum $newDen) fps instead of $(Format-FrameRate $fpsNum $fpsDen)"
        $drop = "fps=$newNum/$newDen,"
    }
    Write-Status 'Video' "Encode H.264 High, 8-bit, up to ${MaxWidth}x${heightLimit}$slower"
    # Limited range: a full-range (yuvj420p) source would otherwise come out full range again
    # and be re-encoded on every run.
    $vopts = @('-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-profile:v', 'high',
        '-level:v', $levelName, '-maxrate', "${maxKbps}k", '-bufsize', "${maxKbps}k",
        '-pix_fmt', 'yuv420p', '-color_range', 'tv', '-vf',
        "${drop}scale=w='min($MaxWidth,iw)':h='min($heightLimit,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2:out_range=tv")
}
else {
    Write-Status 'Video' 'Copy H.264 without re-encoding' 'ok'
    $vopts = @('-c:v', 'copy')
}
if ($level -gt 41) {
    Write-Status 'Check' "${outW}x${outH} needs H.264 level $levelName. Many head units stop at 4.1." 'warn'
}
if ($v['color_transfer'] -in 'smpte2084', 'arib-std-b67') {
    Write-Status 'Check' "HDR source ($($v['color_transfer'])). Colors may look washed out without tone mapping." 'warn'
}

# Audio is copied only if it's AAC with at most two channels and 48 kHz.
if (-not $acodec) {
    Write-Status 'Check' 'no audio stream. The MP4 will be silent.' 'warn'
    $aopts = @('-an')
}
elseif ($acodec -ne 'aac' -or $achan -gt 2 -or $arate -gt 48000) {
    $aopts = @('-map', '0:a:0', '-c:a', 'aac', '-ac', '2', '-b:a', '160k')
    if ($arate -gt 48000) {
        Write-Status 'Audio' 'Encode AAC stereo at 160 kb/s, 48 kHz'
        $aopts += '-ar', '48000'
    }
    else { Write-Status 'Audio' 'Encode AAC stereo at 160 kb/s' }
}
else {
    Write-Status 'Audio' 'Copy AAC without re-encoding' 'ok'
    $aopts = @('-map', '0:a:0', '-c:a', 'copy')
}

# --- encode ----------------------------------------------------------------
Write-Status 'Output' $Out
if ($NoUsb) { Write-Status 'USB' 'Skip the copy' }
elseif ($env:CARIFY_USB_DIR) { Write-Status 'USB' "Replace a matching file in $env:CARIFY_USB_DIR" }
else { Write-Status 'USB' 'Replace a matching file on MOVIES if connected' }
$nonce = [DateTime]::UtcNow.Ticks
$tmp = [IO.Path]::Combine($outDir, '.' + [IO.Path]::GetFileName($Out) + ".$PID$nonce.part")
$stats = if ([Console]::IsErrorRedirected) { '-nostats' } else { '-stats' }
$ffArgs = @('-hide_banner', '-nostdin', '-loglevel', 'warning', $stats, '-y', '-i', "file:$In",
    '-map', '0:V:0') + $vopts + $aopts + @('-sn', '-dn', '-map_metadata', '0',
    '-movflags', '+faststart', '-f', 'mp4', "file:$tmp")
if ($DryRun) { Write-Output (@('ffmpeg') + $ffArgs); exit 0 }
try { [IO.File]::Open($tmp, [IO.FileMode]::CreateNew).Dispose() }
catch { Exit-Carify "could not reserve a temporary file in ${outDir}: $(Get-Reason $_)" }
try {
    # As in Get-StreamInfo: a warning from ffmpeg must not end the conversion. Its exit code decides.
    $ErrorActionPreference = 'Continue'
    try { & ffmpeg @ffArgs } catch { Exit-Carify "ffmpeg could not start: $(Get-Reason $_)" }
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -ne 0) { Exit-Carify "ffmpeg failed (exit $LASTEXITCODE)" }
    if (-not [IO.File]::Exists($tmp) -or [IO.FileInfo]::new($tmp).Length -eq 0) { Exit-Carify 'ffmpeg wrote no video' }
    try { Save-StagedFile $tmp $Out $Force.IsPresent }
    catch {
        if (-not $Force -and [IO.File]::Exists($Out)) {
            Exit-Carify "output already exists: $Out (another carify wrote it while this one converted)"
        }
        Exit-Carify "could not replace ${Out}: $(Get-Reason $_)"
    }
}
finally {
    if ([IO.File]::Exists($tmp)) { try { [IO.File]::Delete($tmp) } catch { $null = $_ } }
}

$size = (New-Object IO.FileInfo $Out).Length
$human = if ($size -ge 1MB) { '{0} MB' -f [math]::Floor($size / 1MB) } else { '{0} KB' -f [math]::Floor($size / 1KB) }
Write-Status 'Saved' "$Out ($human)" 'ok'

# --- usb -------------------------------------------------------------------
if ($NoUsb) { exit 0 }

$dest = $null; $fs = $null
if ($env:CARIFY_USB_DIR) {
    $usbDir = Get-FullPath $env:CARIFY_USB_DIR
    if ($usbDir -and [IO.Directory]::Exists($usbDir)) { $dest = $usbDir }
    else { Write-Status 'Check' "CARIFY_USB_DIR is not a folder: $env:CARIFY_USB_DIR" 'warn' }
}
elseif ($isWin) {
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "VolumeName = 'MOVIES'" -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($disk) { $dest = $disk.DeviceID + '\'; $fs = $disk.FileSystem }
}
else {
    $user = if ($env:USER) { $env:USER } else { & id -un }
    foreach ($p in "/run/media/$user/MOVIES", "/media/$user/MOVIES", '/media/MOVIES', '/Volumes/MOVIES') {
        if ([IO.Directory]::Exists($p)) { $dest = $p; break }
    }
}
if (-not $dest) {
    if (-not $env:CARIFY_USB_DIR) { Write-Status 'USB' 'No MOVIES drive found. Kept the local MP4.' }
    exit 0
}

$target = [IO.Path]::Combine($dest, [IO.Path]::GetFileName($Out))
if (Test-SameFile $In $target) { Exit-Carify "USB copy would overwrite the input: $target. The local MP4 is saved." }
if (Test-SameFile $Out $target) {
    Write-Status 'USB' "Already saved in $dest"
    Write-Status 'USB' 'Saved. Eject the drive before unplugging it.' 'ok'
    exit 0
}
if ($fs -eq 'FAT32' -and $size -gt 4294967295) {
    Exit-Carify "$dest is FAT32, which caps files at 4 GB. The local MP4 is saved. Try a lower -MaxHeight."
}
$stage = [IO.Path]::Combine($dest, '.carify-' + [Guid]::NewGuid().ToString('N'))
Write-Status 'USB' "Copying to $target"
$owned = $false
try {
    [IO.File]::Open($stage, [IO.FileMode]::CreateNew).Dispose()
    $owned = $true
    [IO.File]::Copy($Out, $stage, $true)
    if ([IO.FileInfo]::new($stage).Length -ne [IO.FileInfo]::new($Out).Length) {
        throw 'incomplete transfer'
    }
    Save-StagedFile $stage $target $true
    $owned = $false
}
catch { Exit-Carify "copy to $dest failed: $(Get-Reason $_). The local MP4 is saved." }
finally {
    if ($owned) { try { [IO.File]::Delete($stage) } catch { Write-Status 'Check' "Could not remove $stage" 'warn' } }
}
Write-Status 'USB' 'Saved. Eject the drive before unplugging it.' 'ok'
