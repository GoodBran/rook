#!/usr/bin/env python3
"""Turn captures of the app into web images and the looping fire clips.

    python3 site/art.py

Reads site/.work, which stays out of git. site/README.md lists what goes in it.
"""
import subprocess
from pathlib import Path

here = Path(__file__).parent
work, images = here / ".work", here / "public/images"
jobs = []

for name in ("play", "stats", "analysis", "streaks"):
    for look in ("", "-dark"):
        jobs.append(["cwebp", "-quiet", "-q", "84", "-m", "6", "-resize", "760", "0", work / f"{name}{look}.png", "-o", images / f"{name}{look}.webp"])

# The board and its flames, without the title above. The end fades into the start, so the loop has no seam.
crop = "fps=30,crop=1206:1290:0:545,scale=900:-2"
fade = 0.5
for streak in (1, 10, 25, 50):
    source, clip = work / f"clips/fire{streak}.mov", images / f"fire-{streak}.mp4"
    chain = (f"[0:v]{crop},split[a][b];[a]trim=0.3:3.0,setpts=PTS-STARTPTS,fps=30[head];[b]trim=0.3:0.8,setpts=PTS-STARTPTS,fps=30[start];"
             f"[head][start]xfade=transition=fade:duration={fade}:offset=2.2,trim={fade},setpts=PTS-STARTPTS,format=yuv420p")
    jobs.append(["ffmpeg", "-loglevel", "error", "-y", "-i", source, "-filter_complex", chain, "-an", "-c:v", "libx264", "-preset", "slow",
                 "-crf", "25", "-tune", "animation", "-movflags", "+faststart", clip])

running = [subprocess.Popen([str(part) for part in job]) for job in jobs]
if any([process.wait() for process in running]):
    raise SystemExit("Some art failed")
for streak in (1, 10, 25, 50):
    frame = work / f"fire-{streak}.png"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", images / f"fire-{streak}.mp4", "-frames:v", "1", frame], check=True)
    subprocess.run(["cwebp", "-quiet", "-q", "82", frame, "-o", images / f"fire-{streak}.webp"], check=True)
