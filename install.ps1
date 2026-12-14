# Installs carify.ps1 to $HOME\bin and puts that folder on your user PATH.
#   irm https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/main/install.ps1 | iex
# Offline, in the folder unzipped from a release's carify-<version>-offline.zip:
#   .\install.ps1
#   (run as a file next to carify.ps1, it installs that copy instead of downloading)
# $env:CARIFY_BIN = '<dir>'   install somewhere else
# $env:CARIFY_NO_PATH = '1'  keep the user PATH as it is
# $env:CARIFY_REF = 'v1.4.0'  install a tagged version instead of main
# $env:CARIFY_URL = '<url>'   download the script from a mirror
& {
    $ErrorActionPreference = 'Stop'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $ref = if ($env:CARIFY_REF) { $env:CARIFY_REF } else { 'main' }
    $bin = if ($env:CARIFY_BIN) { $env:CARIFY_BIN } else { Join-Path $HOME 'bin' }
    $bin = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($bin)
    $url = if ($env:CARIFY_URL) { $env:CARIFY_URL } else { "https://raw.githubusercontent.com/Real-Fruit-Snacks/carify/$ref/carify.ps1" }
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
    # Report the policy of future shells without changing any scope.
    function Show-ScriptPolicy {
        $policy = Get-SavedExecutionPolicy
        if ($policy -in 'AllSigned', 'Restricted', 'Undefined') {
            Write-Host "[!] Execution policy $policy may block unsigned scripts. Check with your administrator."
        }
    }

    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    $dest = Join-Path $bin 'carify.ps1'
    if ($local -and [IO.File]::Exists($local)) {
        $from = $local
        Write-Host "[i] Installing the local script from $local"
        $body = [IO.File]::ReadAllText($local)
    }
    else {
        $from = $url
        Write-Host "[i] Downloading Carify ($ref)"
        $body = (Invoke-WebRequest -UseBasicParsing -Uri $url).Content
        if ($body -is [byte[]]) { $body = [Text.Encoding]::UTF8.GetString($body) }
    }
    if ($body -notmatch '(?m)^\$CarifyVersion = ''[0-9]+\.[0-9]+\.[0-9]+''\r?$') {
        throw "[x] Could not identify Carify in $from"
    }
    $stage = Join-Path $bin ('.carify-' + [Guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllText($stage, $body)
        if ([IO.File]::Exists($dest)) {
            [IO.File]::Replace($stage, $dest, [NullString]::Value)
        }
        else { [IO.File]::Move($stage, $dest) }
    }
    catch { throw "[x] Could not install $dest. $($_.Exception.GetBaseException().Message)" }
    finally { if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) } }
    Write-Host "[ok] Installed $dest"

    if ($isWin -and $env:CARIFY_NO_PATH -ne '1') {
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $parts = @($userPath -split ';' | Where-Object { $_ })
        if ($parts -notcontains $bin) {
            [Environment]::SetEnvironmentVariable('Path', (($parts + $bin) -join ';'), 'User')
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
}
