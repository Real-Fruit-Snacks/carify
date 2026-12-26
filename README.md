# carify

Prepare MP4 videos for Uconnect USB playback

<picture>
  <source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: light)" srcset="docs/assets/cover-light-still.png">
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/assets/cover-dark-still.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/cover-light.svg">
  <img src="docs/assets/cover-dark.svg" alt="Carify. A steel blue coupe follows a lakeside road at sunset." width="100%">
</picture>

[Compare four conversions](https://real-fruit-snacks.github.io/carify/#runs) · [Build a command](https://real-fruit-snacks.github.io/carify/#use) · [Downloads](https://github.com/Real-Fruit-Snacks/carify/releases/latest)

## Get started

Install [FFmpeg and ffprobe](https://ffmpeg.org/download.html). Download the [offline ZIP](https://github.com/Real-Fruit-Snacks/carify/releases/download/v1.5.1/carify-1.5.1-offline.zip), check its [SHA-256](https://github.com/Real-Fruit-Snacks/carify/releases/download/v1.5.1/SHA256SUMS.txt) and extract it.

Open a terminal in the extracted folder. Replace `movie.mkv` with your video’s path.

**Windows** — PowerShell 5.1 or 7

```powershell
.\carify.ps1 -In 'movie.mkv' -DryRun -NoUsb
```

**macOS or Linux** — Bash 3.2 or later

```bash
bash ./carify --dry-run --no-usb -- 'movie.mkv'
```

Remove `-DryRun` or `--dry-run` when you’re ready to save `movie-car.mp4` next to the source.

## What Carify does

- Copies compatible tracks and converts the rest to H.264 video and AAC audio.
- Fits the picture within 1280 × 720 by default, preserving its proportions.
- Keeps the first audio track. Subtitles and extra tracks are left out.
- Runs locally with no uploads, account or telemetry.

To copy the result to a drive named `MOVIES`, also remove `-NoUsb` or `--no-usb`. An existing file with the same output name on the drive will be replaced.

Test a short clip while parked. USB video support varies by head unit.

## Documentation

[Install and upgrade](docs/USAGE.md) · [Conversion rules](docs/DESIGN.md) · [Contributing](CONTRIBUTING.md) · [Issues](https://github.com/Real-Fruit-Snacks/carify/issues)

## License

[MIT](LICENSE)
