#!/usr/bin/env python3
"""Sprachansagen zum Abschuss: freier Sprachgenerator Flite (in ffmpeg), zur tiefen Maschinenstimme verfremdet.

Aufruf: python tools/stimme.py .        Braucht ffmpeg mit libflite und librubberband.
"""
import subprocess
import sys

# Dateiname -> gesprochener Text
LINES = {
    "double_kill": "double kill", "multi_kill": "multi kill", "mega_kill": "mega kill", "monster_kill": "monster kill",
    "ludicrous_kill": "ludicrous kill", "killing_spree": "killing spree", "rampage": "rampage", "unstoppable": "unstoppable",
    "godlike": "god like", "humiliation": "humiliation", "first_blood": "first blood", "impressive": "impressive",
    "headshot": "head shot",
}

# Drei Schichten: verständliche tiefe Hauptstimme, eine Oktave darunter und ein schnarrender Maschinenanteil.
# Danach Metallschimmer, Bässe, Kompression und ein kurzer Hallraum.
CHAIN = (
    "[0]aresample=48000,asplit=3[a][b][c];"
    "[a]rubberband=pitch=0.66:tempo=0.9[m];"
    "[b]rubberband=pitch=0.40:tempo=0.9,lowpass=f=900,volume=0.75[s];"
    "[c]rubberband=pitch=0.72:tempo=0.9,tremolo=f=62:d=0.85,highpass=f=250,volume=0.5[r];"
    "[m][s][r]amix=inputs=3:normalize=0,"
    "flanger=delay=2:depth=2:speed=0.25:regen=35,"
    "bass=g=6:f=130,treble=g=5:f=2600,"
    "acompressor=threshold=0.08:ratio=5:attack=4:release=120:makeup=4,"
    "apad=pad_dur=0.35,aecho=0.85:0.75:38|83:0.28|0.16,"
    "loudnorm=I=-13:TP=-1.5:LRA=7,aresample=44100"
)


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    for name, text in LINES.items():
        out = f"{root}/assets/sfx/say_{name}.ogg"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"flite=text='{text}':voice=rms",
                        "-filter_complex", CHAIN, "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", out], check=True)
        length = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out],
                                capture_output=True, text=True).stdout.strip()
        print(f"{name:16} {float(length):.2f} s")


if __name__ == "__main__":
    main()
