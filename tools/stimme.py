#!/usr/bin/env python3
"""Schneidet die gesprochenen Ansagen aus "Old-school arena FPS announcer voice lines" von jkerman
(https://freesound.org/people/jkerman/sounds/718360/, CC BY 4.0). Die Quelldatei liegt nicht im Repo.

Aufruf: python tools/stimme.py QUELLDATEI [PROJEKTORDNER]        Braucht ffmpeg.
"""
import subprocess
import sys

# Dateiname -> (Anfang, Ende) in Sekunden
CUTS = {
    "get_ready": (0.0, 1.26), "victory": (13.48, 15.07), "defeat": (16.13, 17.42),
    "killstreak": (26.19, 27.70), "rampage": (32.67, 35.17), "godlike": (39.37, 41.58), "unstoppable": (42.43, 44.36),
    "revenge": (45.10, 47.05), "humiliated": (49.93, 52.06), "epic": (52.98, 54.38), "first_blood": (58.32, 60.18),
    "double_kill": (61.31, 62.79), "triple_kill": (63.82, 65.68), "quad_kill": (66.12, 68.19),
    "penta_crush": (68.82, 71.26), "obliterated": (71.75, 73.80), "flawless": (86.24, 88.04),
}


def main():
    source = sys.argv[1]
    root = sys.argv[2] if len(sys.argv) > 2 else "."
    for name, (start, end) in CUTS.items():
        length = end - start + 0.18
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start - 0.02 if start else 0), "-t", str(length), "-i", source,
                        "-af", f"afade=t=in:d=0.01,afade=t=out:st={length - 0.15:.2f}:d=0.15,loudnorm=I=-13:TP=-1.5:LRA=7,aresample=44100",
                        "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", f"{root}/assets/sfx/say_{name}.ogg"], check=True)
        print(f"{name:14} {length:.2f} s")


if __name__ == "__main__":
    main()
