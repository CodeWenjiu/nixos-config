import os
from pathlib import Path
import subprocess
import sys


def paste(mime):
    return subprocess.check_output(
        ["wl-paste", "-n", "-t", mime], stderr=subprocess.DEVNULL, timeout=5
    )


def main():
    if os.environ.get("CLIPBOARD_STATE") != "data":
        return
    selection = sys.stdin.buffer.read()
    uris = selection.splitlines()
    root = (Path.home() / "xwechat_files").as_uri().encode() + b"/"
    if len(uris) != 1 or not uris[0].startswith(root):
        return
    parts = uris[0][len(root):].split(b"/")
    if parts[1:3] != [b"temp", b"RWTemp"]:
        return

    # WeChat can advertise PNG but send BMP. Never open the supplied file URI.
    image = paste("image/png")
    if not image.startswith(b"BM"):
        return
    png = subprocess.check_output(
        ["ffmpeg", "-v", "error", "-f", "image2pipe", "-c:v", "bmp", "-i", "pipe:0",
         "-frames:v", "1", "-c:v", "png", "-f", "image2pipe", "pipe:1"],
        input=image, timeout=10,
    )
    # A new copy may have arrived while the image was being encoded.
    if png and paste("text/uri-list") == selection:
        subprocess.run(["wl-copy", "-t", "image/png"], input=png, check=True, timeout=5)


if __name__ == "__main__":
    try:
        main()
    except subprocess.SubprocessError:
        # Missing offers and interrupted transfers are normal on selection changes.
        pass
