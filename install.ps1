# Installs carify.ps1 to $HOME\bin from the latest release, after checking its SHA-256, and puts
# that folder on your user PATH.
#   irm https://github.com/Real-Fruit-Snacks/carify/releases/latest/download/install.ps1 | iex
# Offline, in the folder unzipped from a release's carify-<version>-offline.zip:
#   .\install.ps1
#   (run as a file next to carify.ps1, it installs that copy instead of downloading)
# To remove carify and its PATH entry again:
#   .\install.ps1 -Uninstall
# $env:CARIFY_BIN = '<dir>'   install somewhere else
# $env:CARIFY_NO_PATH = '1'  keep the user PATH as it is
# $env:CARIFY_REF = 'v1.5.0'  install that release instead of the latest (v1.2.0 or newer)
# $env:CARIFY_REF = 'main'    install unreleased code, which has no checksum to check
# $env:CARIFY_URL = '<url>'   download the script from a mirror you trust, without a checksum
param([switch]$Uninstall)
& {
    param([switch]$Uninstall)
    $ErrorActionPreference = 'Stop'
    # Windows PowerShell draws a progress bar that slows downloads down.
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $releases = 'https://github.com/Real-Fruit-Snacks/carify/releases'
    $ref = $env:CARIFY_REF
    $bin = if ($env:CARIFY_BIN) { $env:CARIFY_BIN } else { Join-Path $HOME 'bin' }
    $bin = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($bin)
    # Where the script comes from, and the release's checksum list where there is one.
    $sums = $null
    if ($env:CARIFY_URL) { $url = $env:CARIFY_URL }
    elseif (-not $ref) { $url = "$releases/latest/download/carify.ps1"; $sums = "$releases/latest/download/SHA256SUMS.txt" }
    elseif ($ref -match '^v[0-9]') { $url = "$releases/download/$ref/carify.ps1"; $sums = "$releases/download/$ref/SHA256SUMS.txt" }
    else { $url = "https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/$ref/carify.ps1" }
    # $PSScriptRoot is this script's folder when it runs as a file, and empty when it is piped
    # to iex. CARIFY_URL or CARIFY_REF still mean download.
    $local = if ($PSScriptRoot -and -not $env:CARIFY_URL -and -not $env:CARIFY_REF) { Join-Path $PSScriptRoot 'carify.ps1' }
    $isWin = $env:OS -eq 'Windows_NT'

    # The execution policy a new PowerShell window will run carify.ps1 under. Not Get-ExecutionPolicy
    # on its own: run as "powershell -ExecutionPolicy Bypass -File .\install.ps1" that says Bypass,
    # which lasts only as long as this process. Same order as PowerShell: Group Policy first.
    function Get-SavedExecutionPolicy {
        foreach ($scope in 'MachinePolicy', 'UserPolicy', 'CurrentUser', 'LocalMachine') {
            $p = "$(Get-ExecutionPolicy -Scope $scope)"
            if ($p -ne 'Undefined') { return $p }
        }
        'Undefined'
    }
    # Report the policy of future shells without changing any scope. Carify is installed by now, so a
    # policy that can't be read must not end the installer with an error. Windows PowerShell can't read
    # it when PowerShell 7 started it through another program, such as Git Bash.
    function Show-ScriptPolicy {
        try { $policy = Get-SavedExecutionPolicy } catch { return }
        if ($policy -in 'AllSigned', 'Restricted', 'Undefined') {
            Write-Host "[!] Execution policy $policy may block unsigned scripts. Check with your administrator."
        }
    }

    # A PATH value without one folder. All the rest stays as it is, empty entries too. A semicolon
    # between quotes is part of an entry.
    function Get-PathWithout([string]$Value, [string]$Folder) {
        @($Value -split ';(?=(?:[^"]*"[^"]*")*[^"]*$)' | Where-Object { $_.TrimEnd('\', '/') -ne $Folder.TrimEnd('\', '/') }) -join ';'
    }
    # The user PATH as it is saved. .NET's GetEnvironmentVariable fills in the variables in it, and its
    # SetEnvironmentVariable would save them like that: %JAVA_HOME%\bin becomes a fixed folder.
    $pathKey = 'Environment'
    function Read-UserPath {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pathKey)
        if (-not $key) { return '' }
        try {
            if ($key.GetValueNames() -notcontains 'Path') { return '' }
            if ($key.GetValueKind('Path') -notin 'String', 'ExpandString') { throw '[x] Your user PATH is not saved as text. Left it alone.' }
            $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
        }
        finally { $key.Dispose() }
    }
    function Write-UserPath([string]$Value) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($pathKey)
        try {
            # The kind says whether Windows fills in variables, so an existing value keeps its own.
            $kind = if ($key.GetValueNames() -contains 'Path') { $key.GetValueKind('Path') } else { 'ExpandString' }
            if ($Value) { $key.SetValue('Path', $Value, $kind) } else { $key.DeleteValue('Path', $false) }
        }
        finally { $key.Dispose() }
        # No variable has this name. The call only tells running programs that variables have changed.
        [Environment]::SetEnvironmentVariable('CARIFY_PATH_CHANGED', [NullString]::Value, 'User')
    }
    $dest = Join-Path $bin 'carify.ps1'
    $marker = '(?m)^\$CarifyVersion = ''[0-9]+\.[0-9]+\.[0-9]+''\r?$'
    if ($Uninstall) {
        if (-not [IO.File]::Exists($dest)) { Write-Host "[i] Carify is not installed in $bin"; return }
        if ([IO.File]::ReadAllText($dest) -notmatch $marker) { throw "[x] $dest is not Carify. Left it alone." }
        [IO.File]::Delete($dest)
        Write-Host "[ok] Removed $dest"
        if ($isWin -and $env:CARIFY_NO_PATH -ne '1') {
            $userPath = Read-UserPath
            $without = Get-PathWithout $userPath $bin
            if ($without -ceq $userPath) { return }
            # The folder may hold your other tools, which need the entry.
            if ([IO.Directory]::Exists($bin) -and @([IO.Directory]::GetFileSystemEntries($bin)).Count) {
                Write-Host "[i] Kept $bin on your user PATH, because it holds other files."
            }
            else {
                Write-UserPath $without
                Write-Host "[ok] Removed $bin from your user PATH for new terminals."
            }
        }
        return
    }

    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    if ($local -and [IO.File]::Exists($local)) {
        $from = $local
        Write-Host "[i] Installing the local script from $local"
        $bytes = [IO.File]::ReadAllBytes($local)
    }
    else {
        $from = $url
        Write-Host "[i] Downloading Carify ($(if ($ref) { $ref } else { 'latest release' }))"
        # The bytes as sent: what the checksum covers, and what is installed.
        [byte[]]$bytes = (Invoke-WebRequest -UseBasicParsing -Uri $url).RawContentStream.ToArray()
        if ($sums) {
            try { $list = [Text.Encoding]::ASCII.GetString((Invoke-WebRequest -UseBasicParsing -Uri $sums).RawContentStream.ToArray()) }
            catch { throw "[x] Could not download the checksums from $sums. Nothing was installed. $($_.Exception.Message)" }
            $want = @($list -split '\r?\n' | Where-Object { $_ -match '^\S+\s+\*?carify\.ps1\s*$' } | ForEach-Object { ($_ -split '\s+')[0] })
            $got = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace('-', '')
            if ($want.Count -ne 1 -or $want[0] -ne $got) {
                throw "[x] The download does not match its SHA-256 in $sums. Nothing was installed."
            }
            Write-Host '[ok] SHA-256 matches the release'
        }
        else { Write-Host "[!] This download has no checksum to check: $url" }
    }
    if ([Text.Encoding]::UTF8.GetString($bytes) -notmatch $marker) {
        throw "[x] Could not identify Carify in $from"
    }
    $stage = Join-Path $bin ('.carify-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllBytes($stage, $bytes)
        if ([IO.File]::Exists($dest)) {
            [IO.File]::Replace($stage, $dest, [NullString]::Value)
        }
        else { [IO.File]::Move($stage, $dest) }
    }
    catch { throw "[x] Could not install $dest. $($_.Exception.GetBaseException().Message)" }
    finally { if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) } }
    Write-Host "[ok] Installed $dest"

    if ($isWin -and $env:CARIFY_NO_PATH -ne '1') {
        $userPath = Read-UserPath
        # The folder may be there already through a variable or in quotes.
        $filledIn = [Environment]::ExpandEnvironmentVariables($userPath).Replace('"', '')
        if ((Get-PathWithout $filledIn $bin) -ceq $filledIn) {
            Write-UserPath $(if ($userPath) { "$userPath;$bin" } else { $bin })
            Write-Host "[ok] Added $bin to your user PATH for new terminals."
        }
        if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$env:Path;$bin" }
    }
    if ($isWin) { Show-ScriptPolicy }

    if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue) -or
        -not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
        Write-Host '[!] Install FFmpeg with ffprobe before converting a video.'
        if ($isWin) { Write-Host '    winget install Gyan.FFmpeg' }
    }
    $example = if (($env:PATH -split [IO.Path]::PathSeparator) -contains $bin) { 'carify.ps1' }
               else { "& '$($dest.Replace("'", "''"))'" }
    Write-Host "[i] Preview a file with $example movie.mkv -DryRun"
} -Uninstall:$Uninstall
