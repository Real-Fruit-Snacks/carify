window.carifyRuns = [
  {
    "name": "road-trip.mkv",
    "output": "road-trip-car.mp4",
    "before": {
      "width": 1920,
      "height": 1080,
      "video": "hevc",
      "depth": 10,
      "audio": "ac3",
      "channels": 6
    },
    "after": {
      "width": 1280,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "plan": [
      "[i] Video    Encode H.264 High, 8-bit, up to 1280x720",
      "[i] Audio    Encode AAC stereo at 160 kb/s"
    ]
  },
  {
    "name": "cartoons.mkv",
    "output": "cartoons-car.mp4",
    "before": {
      "width": 1280,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "ac3",
      "channels": 6
    },
    "after": {
      "width": 1280,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "plan": [
      "[ok] Video   Copy H.264 without re-encoding",
      "[i] Audio    Encode AAC stereo at 160 kb/s"
    ]
  },
  {
    "name": "phone-video.mp4",
    "output": "phone-video-car.mp4",
    "before": {
      "width": 1080,
      "height": 1920,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "after": {
      "width": 406,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "plan": [
      "[i] Video    Encode H.264 High, 8-bit, up to 1280x720",
      "[ok] Audio   Copy AAC without re-encoding"
    ]
  },
  {
    "name": "dashcam.mp4",
    "output": "dashcam-car.mp4",
    "before": {
      "width": 1280,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "after": {
      "width": 1280,
      "height": 720,
      "video": "h264",
      "depth": 8,
      "audio": "aac",
      "channels": 2
    },
    "plan": [
      "[ok] Video   Copy H.264 without re-encoding",
      "[ok] Audio   Copy AAC without re-encoding"
    ]
  }
];
