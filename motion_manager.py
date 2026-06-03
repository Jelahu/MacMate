#!/usr/bin/env python3
import miniaudio
import math
import sys
import threading
import time
import os

from macimu import IMU

AUDIO_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio")

THRESHOLD_DELTA = 0.18
CALM_DELTA = 0.08
CALM_SAMPLES_REQUIRED = 10

_playing = threading.Event()


def clip(x, lower, upper):
    return max(min(x, upper), lower)


def play_audio(intensity: int):
    path = os.path.join(AUDIO_DIR, f"response_{intensity}.mp3")
    stream = miniaudio.stream_file(path)
    with miniaudio.PlaybackDevice() as device:
        device.start(stream)
        time.sleep(miniaudio.get_file_info(path).duration)


def get_intensity(delta: float) -> int:
    MIN_SLAP = 0.1
    MAX_SLAP = 0.5
    normalised = (delta - MIN_SLAP) / (MAX_SLAP - MIN_SLAP)
    normalised = max(0.0, min(1.0, normalised))
    return round(1 + normalised * 3)


def play_audio_async(intensity: int):
    if _playing.is_set():
        return
    _playing.set()

    def _run():
        try:
            play_audio(intensity)
        finally:
            _playing.clear()

    threading.Thread(target=_run, daemon=True).start()


def main():
    if not IMU.available():
        sys.exit("no accelerometer found (need Apple Silicon, run with sudo)")

    prev = None
    calm_count = 0

    with IMU(gyro=False) as imu:
        for s in imu.stream_accel():
            if _playing.is_set():
                prev = (s.x, s.y, s.z)
                continue

            if prev is None:
                prev = (s.x, s.y, s.z)
                continue

            delta = math.sqrt(
                (s.x - prev[0]) ** 2 +
                (s.y - prev[1]) ** 2 +
                (s.z - prev[2]) ** 2
            )
            prev = (s.x, s.y, s.z)

            armed = calm_count >= CALM_SAMPLES_REQUIRED

            if armed and delta > THRESHOLD_DELTA:
                intensity = get_intensity(delta)
                play_audio_async(intensity)
                calm_count = 0
            elif delta < CALM_DELTA:
                calm_count = min(calm_count + 1, CALM_SAMPLES_REQUIRED)
            else:
                calm_count = 0


if __name__ == "__main__":
    main()
