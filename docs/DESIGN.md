# How Carify prepares an MP4

Carify uses the same conversion rules in `carify` and `carify.ps1`. Each invocation reads one local file and produces at most one local MP4 and one USB copy.

## Select the tracks

FFprobe examines `V:0`, the first video stream excluding attached cover art, and `a:0`, the first audio stream. A missing video stream stops the run. A missing audio stream produces a silent MP4 and a warning.

| Track | When Carify copies it | Otherwise |
| --- | --- | --- |
| Video | H.264, 8-bit `yuv420p`, Constrained Baseline, Baseline, Main or High, level 4.1 or below, within both frame limits and the level’s frame rate | Encode with libx264 High, level 4.1, CRF 20, veryfast preset, limited range and 8-bit 4:2:0 |
| Audio | AAC with one or two channels, up to 48 kHz | Encode AAC stereo at 160 kb/s, up to 48 kHz |

Both decisions are independent. FFmpeg packages the selected tracks in an MP4, copies input metadata and moves the index to the front with `+faststart`. Additional audio, subtitles, attachments and data streams stay out of the result.

HDR content marked PQ or HLG triggers a warning. Carify doesn’t tone-map the picture.

## Fit the frame

The height limit rounds down to an even number. Carify multiplies by 16/9, drops the fractional part and rounds an odd width up to the next even value. FFmpeg scales down within those bounds and preserves the display aspect ratio. A stream that fits already keeps its dimensions.

| Example input | Default result | Work |
| --- | --- | --- |
| 1920 × 1080 HEVC, 10-bit, AC-3 5.1 | 1280 × 720 H.264, AAC stereo | Convert both tracks |
| 1280 × 720 H.264, AC-3 5.1 | 1280 × 720 H.264, AAC stereo | Convert audio |
| 1080 × 1920 H.264, AAC stereo | 406 × 720 H.264, AAC stereo | Resize video |
| 1280 × 720 H.264, AAC stereo | 1280 × 720 H.264, AAC stereo | Copy both tracks |

The [interactive comparison](https://real-fruit-snacks.github.io/carify/#runs) uses these four synthetic clips. The landscape shows the output proportions in a fixed preview frame. Replay highlights each decision in turn. With reduced motion enabled, use Next step to advance at your own pace. The replay timing is independent of encoding speed.

## Stay within the level

An H.264 level promises a decoder that the picture size, frame rate and data rate stay under fixed limits. A file can carry the label 4.1 and still exceed them, so Carify works out the limits from the output frame.

- **Frame rate.** Level 4.1 allows 68 frames per second at 1280 × 720 and 30 at 1920 × 1080. A faster video keeps every second or third frame, so 120 fps becomes 60. If that would leave fewer than 23.976 fps, Carify uses the highest whole number the level allows.
- **Data rate.** FFmpeg keeps a level 4.1 encode under 62.5 Mb/s. Ordinary video at CRF 20 stays far below that.
- **Larger frames.** With a raised height limit, a frame can be too large for level 4.1. Carify then uses the first level that fits and warns that many head units stop at 4.1. For example, 3840 × 2160 at 30 fps needs level 5.1.

The limits come from table A-1 of the H.264 standard (ITU-T H.264).

## Protect each file

1. Reject a missing input, an output folder that doesn’t exist or an output path pointing back to the input. Bash and Unix PowerShell compare file identities with `-ef`. On Windows, PowerShell compares volume and file IDs using read-only handles.
2. Reserve a temporary sibling of the requested output. Encode there, then move the result into place. Without the force option, a competing output stops the run.
3. If USB copying is enabled, look in `CARIFY_USB_DIR` first. Otherwise PowerShell on Windows queries logical disks labeled `MOVIES`. Bash and PowerShell on Unix look for `MOVIES` under `/run/media/$USER`, `/media/$USER`, `/media` and `/Volumes`.
4. Protect the input again before copying. Skip a target that is the local output. For another target, stage a copy on that drive, check its byte count and replace the older file only after the copy succeeds. Matching lengths detect truncated writes, not every form of corruption.

A normal interruption cleans up the current run’s temporary file. Power loss or forced termination can leave a hidden `.part` or `.carify-…` file. Check that no conversion is active before removing a leftover.

## Privacy and playback

Conversions do not contact a server. Commands and diagnostics include file paths. Input metadata can contain identifying information. Review it before sharing a video or posting a log. See the [usage guide](USAGE.md) for setup, flags and troubleshooting.
