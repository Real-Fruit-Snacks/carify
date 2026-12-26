# Using Carify

Carify runs locally in PowerShell or Bash. The [command builder](https://real-fruit-snacks.github.io/carify/#use) formats an example for your shell. It doesn’t open your file or start a conversion.

## Build a command

Choose a [conversion example](https://real-fruit-snacks.github.io/carify/#runs) and select **Use example** to load its file name. The samples are illustrations of test runs. Substitute your own file before running the command.

Select **Windows** or **macOS / Linux** and enter a file name or full path without surrounding quotes. The builder quotes it for the selected shell. Leave **Dry run** on for a preview. **Copy command** copies a single line. If the browser selects the text instead, use your usual copy shortcut.

## Prepare your computer

1. Install [FFmpeg](https://ffmpeg.org/download.html) with `ffprobe`, the libx264 video encoder and the AAC audio encoder. Put both programs on your PATH. On Windows you can install `Gyan.FFmpeg` with WinGet. On macOS use `brew install ffmpeg`. On Debian or Ubuntu use `sudo apt install ffmpeg`.
2. Download `carify-1.5.1-offline.zip` and `SHA256SUMS.txt` from the [release](https://github.com/Real-Fruit-Snacks/carify/releases/tag/v1.5.1). The ZIP contains the scripts, both installers and this guide. Install FFmpeg separately before going offline.
3. Compare the ZIP’s SHA-256 with the matching line in the checksum file. Extract it into a new folder and open a terminal there.

**Windows PowerShell 5.1 or PowerShell 7**

```powershell
Get-FileHash -Algorithm SHA256 .\carify-1.5.1-offline.zip
```

**macOS or Linux**

```bash
shasum -a 256 carify-1.5.1-offline.zip
```

If your Linux system supplies `sha256sum` instead, use `sha256sum carify-1.5.1-offline.zip`. Stop if the digest differs.

## Preview and save

Start with a dry run. The first command in each pair reads the input and prints the plan. The second writes a new MP4 without copying it to USB.

```powershell
.\carify.ps1 -In 'D:\Videos\Road trip.mkv' -DryRun -NoUsb
.\carify.ps1 -In 'D:\Videos\Road trip.mkv' -NoUsb
```

```bash
bash ./carify --dry-run --no-usb -- "$HOME/Videos/Road trip.mkv"
bash ./carify --no-usb -- "$HOME/Videos/Road trip.mkv"
```

Carify saves `Road trip-car.mp4` next to the source. To choose another destination, provide a second path. The output folder must already exist. Carify always writes MP4 data, so use the `.mp4` extension.

```powershell
.\carify.ps1 -In 'movie.mkv' -Out 'short-trip.mp4' -MaxHeight 480 -NoUsb
```

```bash
bash ./carify --max-height 480 --no-usb -- 'movie.mkv' 'short-trip.mp4'
```

## Options

| Bash | PowerShell | Effect |
| --- | --- | --- |
| `--dry-run` | `-DryRun` | Read the file, show the plan and print FFmpeg arguments. Write nothing. |
| `--no-usb` | `-NoUsb` | Skip automatic drive discovery and copying. |
| `--max-height 720` | `-MaxHeight 720` | Limit the height. The width limit follows a 16∶9 frame. |
| `--force` or `-f` | `-Force` | Allow replacement of an existing local output. The input remains protected. |
| `--help` or `-h` | `-Help` | Show examples and options. |
| `--version` or `-V` | `-Version` | Print the installed version. |

Use `--` before a Bash file name that starts with a dash. In PowerShell, use `-In` and the literal path. Enclose paths containing spaces in quotes.

Height accepts whole numbers from 144 to 4320. Odd values round down to an even number. The default fits a 1280 × 720 frame without stretching. Video too fast for H.264 level 4.1 at its size loses every second or third frame, so 120 fps becomes 60. Frames larger than level 4.1 allows get a higher level and a warning, because many head units can’t play them. See the [conversion rules](https://github.com/Real-Fruit-Snacks/carify/blob/main/docs/DESIGN.md).

## Copy to a USB drive

Leave out `--no-usb` or `-NoUsb` to let Carify look for a drive labeled `MOVIES` after it saves the local file. If it finds one, **a file with the same output name there will be replaced**, even without `--force`. Keep a backup of anything you need. If the output is already there, Carify skips the extra copy.

Carify writes a temporary copy next to the destination, compares its byte count with the local MP4, then renames it. Leave enough free space for both files during replacement. If copying fails, keep the local MP4 and check the drive’s free space and file system. FAT32 requires a file smaller than 4 GiB.

The USB step is optional. If no drive is found, the saved local MP4 is still a successful result. Eject the drive using your operating system before unplugging it.

## Optional installation and upgrades

The scripts work in the extracted folder. To run Carify from other folders, review the installer and run `.\install.ps1` on Windows or `sh ./install.sh` on macOS or Linux. When run beside the matching script, each installer uses that file without a network connection unless you set `CARIFY_REF` or `CARIFY_URL`.

Without a matching script beside it, the installer downloads the latest release and compares the script with that release’s `SHA256SUMS.txt`. If they differ, or the list can’t be downloaded, it installs nothing.

- PowerShell installs `carify.ps1` in `$HOME\bin`. It adds that folder to your user PATH on Windows unless `CARIFY_NO_PATH=1`. It leaves execution policy unchanged. If policy blocks unsigned scripts, check with your administrator.
- Bash installs `carify` in `~/.local/bin`. Add that folder to PATH if needed. The installer can print the command for your shell profile.
- To upgrade, verify the next ZIP, extract it into a fresh folder and run the same installer with the same `CARIFY_BIN`. The installer replaces the installed script. It leaves existing videos alone. Reopen the terminal and check the version.
- To remove Carify, run `.\install.ps1 -Uninstall` or `sh ./install.sh --uninstall`, with the same `CARIFY_BIN` if you set one. This deletes just the installed script. On Windows it also removes the folder from your user PATH if nothing else is in it. Your other PATH entries stay as they are. On macOS and Linux, remove the PATH line from your shell profile yourself if other tools don’t use it.

## Environment variables

| Name | Purpose |
| --- | --- |
| `CARIFY_USB_DIR` | Copy into this existing folder instead of searching for MOVIES. Under WSL, use the mounted path such as `/mnt/e`. |
| `CARIFY_THEME` | Use `light` or `dayshift` for a light terminal and `dark` or `nightshift` for a dark one. |
| `NO_COLOR` | Set to `1` for plain status output. Redirected status output is always plain. |
| `CARIFY_BIN` | Change the installation folder. |
| `CARIFY_NO_PATH` | Set to `1` to leave Windows PATH untouched when installing or removing Carify. |
| `CARIFY_REF` | Install this release, such as `v1.5.1`, instead of the latest one. Releases before v1.2.0 have no checksum list and can’t be installed this way. A branch such as `main` installs unreleased code without a checksum. |
| `CARIFY_URL` | Download the script from a mirror you trust, without a checksum. This takes precedence over `CARIFY_REF`. |

## Output and automation

Carify writes decisions to standard error. `[i]` describes the plan, `[ok]` marks a track that can be copied or a completed write, `[!]` flags a limitation and `[x]` explains a failure.

With dry run enabled, standard output starts with `ffmpeg` followed by one argument per line, including the temporary output name. These are separate arguments, not a shell command to paste back into a terminal. Remove the dry-run option to convert.

Carify exits with `0` on success, `1` for a runtime error and `2` for a usage error it detects. PowerShell can reject invalid parameter names before Carify runs. A failed USB transfer returns `1` even if the local file is ready.

## Troubleshooting

- **No picture or sound.** Check the first video and audio tracks. Cover art doesn’t count as video. Choose a different audio track in FFmpeg first if the one you need is later in the file.
- **Washed-out colors.** Use an SDR source. Carify warns about HDR but does not tone-map it.
- **Head unit refuses the MP4.** Check the vehicle manual for USB video support and supported drive formats. Try a short 480p clip while parked. Compatibility varies by model.
- **A file is in use.** Close the player or select a different output name. A failed replacement leaves the previous file in place.
