"""Compares each frame of a built file with the app's own picture (#831).

  check.py RECORDINGS FILE.figcraft

Prints, worst first, the share of the picture that is visibly different
(blurred a little, since two programs never draw a letter's edge alike), and
writes both side by side with the difference to FILE.figcraft.check/.
"""

import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageFilter

CLI = "/Applications/FigCraft.app/Contents/MacOS/figcraft-cli"


def main(rec, file):
    folder = file + ".check"

    def one(entry):
        node, shot = entry
        png = f"{folder}/{shot}.png"
        got = subprocess.run([CLI, "export", file, "--node", str(node), "--out", png], capture_output=True, text=True)
        if got.returncode:
            return 100, shot, got.stderr[-200:]
        mine = Image.open(png).convert("RGB")
        app = Image.open(f"{rec}/{shot}.png").convert("RGB")
        size = mine.size == app.size
        mine = mine.crop((0, 0, *app.size))
        soft = [np.asarray(i.filter(ImageFilter.GaussianBlur(1.5)), dtype=int) for i in (app, mine)]
        off = np.abs(soft[0] - soft[1]).max(axis=2)
        both = Image.new("RGB", (app.width * 3, app.height))
        both.paste(app, (0, 0))
        both.paste(mine, (app.width, 0))
        both.paste(Image.fromarray(np.clip(off * 4, 0, 255).astype("uint8")), (app.width * 2, 0))
        both.save(png)
        return round(float((off > 24).mean() * 100), 2), shot, "" if size else "size differs"

    with ThreadPoolExecutor(3) as pool:
        for off, shot, note in sorted(pool.map(one, json.load(open(f"{folder}/frames.json"))), reverse=True):
            print(f"{off:6.2f}%  {shot}  {note}")


if __name__ == "__main__":
    main(*sys.argv[1:3])
