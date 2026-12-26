# Contributing to Carify

For playback reports, include the head unit, model year, USB file system and whether the same clip played before conversion. Remove private paths, identifying metadata and personal videos. Use [private reporting](SECURITY.md) for vulnerabilities.

## Script changes

Keep the Bash and PowerShell options, stream decisions and failure behavior aligned. Support macOS Bash 3.2 and Windows PowerShell 5.1. Keep PowerShell source in ASCII and Bash scripts in LF. Preserve the dry-run output format.

Use a test folder for USB behavior. Set `CARIFY_USB_DIR` to a disposable directory or pass `--no-usb` or `-NoUsb` when testing by hand.

## Run the checks

Install FFmpeg and ffprobe with libx264, libx265, AAC and AC-3 support, Python 3 and ShellCheck. Run the shell suites from Bash or Git Bash. Substitute `pwsh` for Bash to test PowerShell 7 and `powershell` on Windows to test 5.1.

```bash
shellcheck carify install.sh tests/run.sh tests/dry-run.sh
bash tests/run.sh bash
bash tests/dry-run.sh bash
bash tests/run.sh pwsh
bash tests/dry-run.sh pwsh
```

With PSScriptAnalyzer installed, run the PowerShell checks.

```powershell
'carify.ps1', 'install.ps1' | ForEach-Object {
    Invoke-ScriptAnalyzer -Path $_ -Severity Warning,Error -ExcludeRule PSAvoidUsingWriteHost
}
```

The [Windows developer kit](https://github.com/Real-Fruit-Snacks/carify/releases/latest) includes the source, PSScriptAnalyzer, Python wheels and license notices. Install the tools listed in `offline\README.md` first. Verify the kit’s SHA-256 before unpacking. Review `offline\setup.ps1` before running it, since it unblocks files inside the kit. It checks prerequisites, builds the local environment and prints commands for the tests. See `tools/versions.env` for the pinned versions.

## Website and artwork

Use Python 3.13 in a virtual environment. From the repository root, run the following commands.

```bash
python -m pip install -r tools/requirements.txt
python tools/preview.py --check
python -m http.server 8000 --bind 127.0.0.1 --directory docs
```

Visit the loopback address printed by the server. Check both themes on a phone and a desktop, then repeat at 200% text size.

- Step through all four examples with the arrow keys. Try Replay, Stop and the reduced-motion steps. The frame, controls and following section should stay in place.
- Check both shells, all three sizes, dry runs and USB copies. Try empty and long paths, spaces and apostrophes. Compare the text copied or selected for manual copying with the preview.

### Regenerate website assets

- `python tools/preview.py` validates the stored examples, fonts, SVGs and PNG dimensions offline. The `--check` option compares the examples with new FFmpeg runs in a temporary folder. After an intentional behavior change, regenerate `docs/runs.js` with `--record`.
- For a cover or icon change, place [rfs-brand](https://github.com/Real-Fruit-Snacks/rfs-brand) v3.3.2 alongside this repository or set `RFS_BRAND_DIR` to its checkout. Use the renderer dependencies listed in that project.
- Run `python tools/cover.py` after editing `docs/assets/cover.toml` or `docs/assets/road.svg`. Compare the SVGs and reduced-motion PNGs at 400 px. Verify that the covers, the social image and the portrait preview all show five birds.
- Run `python ../rfs-brand/tools/make-app-icon.py --svg docs/icon.svg --out docs --favicon-pngs` after changing the master icon. Adjust the path if your checkout is elsewhere.

## Release checks

Match the version in both scripts, the changelog, the download URLs and the website. The changelog heading carries the date too: `## v1.6.0 — 2027-01-31`. The release workflow prepares a candidate after the offline checks pass. Verify the exact commit, compare all six SHA-256 digests and test the extracted ZIP before tagging and publishing from the owner account. Publishing is separate from packaging.

After publishing, run the **attest release** workflow with the new tag. It checks the published files against `SHA256SUMS.txt` and attests them. Confirm with `gh attestation verify carify-X.Y.Z-offline.zip --repo Real-Fruit-Snacks/carify`.
