#!/usr/bin/env python3
"""Build docs/screenshots/store/trailer-streamore.mp4 from the Store
screenshots: intro/outro cards, slow zoom, crossfades, Spanish
captions. H.264 yuv420p + faststart so every player accepts it
(yuv444 does not play in most browsers/phones).

Usage: python3 tool/generate_store_trailer.py [screenshots-dir]
Requires ffmpeg on PATH.
"""
import os
import subprocess
import sys

SHOTS = [
    ("01-directo-epg.png", "Programa actual en cada canal"),
    ("02-reproductor-lista-canales.png", "Zapea sin salir del reproductor"),
    ("03-peliculas-tendencias.png", "Películas y tendencias"),
    ("04-ficha-pelicula.png", "Ficha completa de cada título"),
    ("05-series.png", "Series con tus episodios"),
    ("06-mi-lista.png", "Mi lista, siempre a mano"),
]
PLATFORMS = "Windows y Android · Ventana flotante PiP en Android"
FPS = 30
SHOT_S = 3.2
CARD_S = 2.2
XFADE_S = 0.5

FONTS = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
]


def font() -> str:
    for candidate in FONTS:
        if os.path.exists(candidate):
            return candidate.replace(":", "\\:")
    raise SystemExit("No bold sans font found; install fonts-dejavu-core")


def esc(text: str) -> str:
    return text.replace("\\", "\\\\").replace(":", "\\:").replace("'", "\\'")


def main() -> None:
    shots_dir = sys.argv[1] if len(sys.argv) > 1 else "docs/screenshots/store"
    out = os.path.join(shots_dir, "trailer-streamore.mp4")
    icon = "assets/brand/icon-1024.png"
    f = font()

    inputs = []
    # 0: intro card background, 1: icon, 2..7: screenshots, 8: outro bg
    inputs += ["-f", "lavfi", "-t", str(CARD_S),
               "-i", "color=c=0x050B1A:s=1920x1080:r=%d" % FPS]
    inputs += ["-loop", "1", "-t", str(CARD_S), "-i", icon]
    for name, _ in SHOTS:
        inputs += ["-loop", "1", "-t", str(SHOT_S),
                   "-i", os.path.join(shots_dir, name)]
    inputs += ["-f", "lavfi", "-t", str(CARD_S),
               "-i", "color=c=0x050B1A:s=1920x1080:r=%d" % FPS]

    def card(bg: int, title_y: int) -> str:
        return (
            f"[{bg}:v][1:v]overlay=(W-w)/2:180[card{bg}];"
            f"[card{bg}]drawtext=fontfile={f}:text='Streamore':"
            f"fontsize=110:fontcolor=white:x=(w-text_w)/2:y={title_y},"
            f"drawtext=fontfile={f}:text='Tu servidor. Tu reproductor.':"
            f"fontsize=48:fontcolor=0x9FB6CC:x=(w-text_w)/2:y={title_y + 150},"
            f"drawtext=fontfile={f}:text='{esc(PLATFORMS)}':"
            f"fontsize=44:fontcolor=0x3DD6F5:x=(w-text_w)/2:y={title_y + 230}"
            f"[seg{bg}]"
        )

    filters = [
        "[1:v]scale=340:340[1v]",
    ]
    # Icon input is reused by both cards; split it first.
    filters = ["[1:v]scale=340:340,split=2[iconA][iconB]"]
    filters.append(card(0, 580).replace("[1:v]", "[iconA]"))
    filters.append(card(8, 580).replace("[1:v]", "[iconB]"))

    frames = int(SHOT_S * FPS)
    for i, (_, caption) in enumerate(SHOTS):
        src = i + 2
        filters.append(
            f"[{src}:v]scale=2112:1188,"
            f"zoompan=z='1+0.04*on/{frames}':x='iw/2-(iw/zoom/2)':"
            f"y='ih/2-(ih/zoom/2)':d={frames}:s=1920x1080:fps={FPS},"
            f"drawtext=fontfile={f}:text='{esc(caption)}':fontsize=54:"
            f"fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=24:"
            f"x=(w-text_w)/2:y=h-150[seg{src}]"
        )

    # Crossfade chain: intro, shots..., outro.
    order = [0] + [i + 2 for i in range(len(SHOTS))] + [8]
    durations = [CARD_S] + [SHOT_S] * len(SHOTS) + [CARD_S]
    label = f"seg{order[0]}"
    offset = durations[0] - XFADE_S
    for step in range(1, len(order)):
        nxt = f"xf{step}"
        filters.append(
            f"[{label}][seg{order[step]}]xfade=transition=fade:"
            f"duration={XFADE_S}:offset={offset:.2f}[{nxt}]"
        )
        label = nxt
        offset += durations[step] - XFADE_S

    cmd = [
        "ffmpeg", "-y", "-v", "error", *inputs,
        "-filter_complex", ";".join(filters),
        "-map", f"[{label}]",
        "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-crf", "23", "-preset", "slow", "-movflags", "+faststart",
        "-an", out,
    ]
    subprocess.run(cmd, check=True)
    print(out)


if __name__ == "__main__":
    main()
