"""Render the README covers, social artwork and phone still from RFS sources."""
import importlib.util
import os
from pathlib import Path
import tempfile
import tomllib
import xml.etree.ElementTree as ET

REPO = Path(__file__).resolve().parents[1]
BRAND = Path(os.environ.get("RFS_BRAND_DIR", REPO.parent / "rfs-brand"))
ASSETS = REPO / "docs" / "assets"


def phone_still(cover):
    """Frame the sun and its reflection without cutting off the flock."""
    source = BRAND / "docs" / "assets" / "afterglow-light.svg"
    sky = ET.parse(source).getroot()
    flock = sky.find(".//{*}g[@class='birds']")
    if flock is None or len(flock.findall("{*}path")) != 5:
        raise SystemExit("[x] Use the five-bird Afterglow artwork from rfs-brand v3.3.2.")
    width = 800 * 406 / 720
    sky.attrib.update(width="406", height="720", viewBox=f"{870 - width / 2} 0 {width} 800")
    flock.set("transform", "translate(-176 -72)")
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    cover.render_png(ET.tostring(sky, encoding="unicode"), str(ASSETS / "phone-still.png"))
    print("[ok] Wrote phone-still.png")


def main():
    source = BRAND / "tools" / "make-cover.py"
    if not source.is_file():
        raise SystemExit("[x] Set RFS_BRAND_DIR to a checkout of Real-Fruit-Snacks/rfs-brand.")
    spec = importlib.util.spec_from_file_location("rfs_cover", source)
    cover = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cover)
    cfg = tomllib.loads((ASSETS / "cover.toml").read_text(encoding="utf-8"))

    phone_still(cover)
    cover.TRACK_DISPLAY = 0.055
    scene = (ASSETS / "road.svg").read_text(encoding="utf-8")
    foreground = scene.split("</title>", 1)[1].rsplit("</svg>", 1)[0]
    with tempfile.TemporaryDirectory() as directory:
        for mode, suffix in (("dark", ""), ("light", "-light")):
            landscape = BRAND / "docs" / "assets" / f"cover-art{suffix}.svg"
            panel = Path(directory) / f"landscape-{mode}.svg"
            # Leave air around the flock at the narrower 2:1 social crop.
            sky = landscape.read_text(encoding="utf-8").rstrip()
            sky = sky.replace('<g class="birds"', '<g class="birds" transform="translate(-52 -4)"', 1)
            panel.write_text(sky + "\n" + foreground, encoding="utf-8", newline="\n")
            output = ASSETS / f"cover-{mode}.svg"
            svg = cover.compose(cfg, mode, directory)
            clean = "\n".join(line.rstrip() for line in svg.splitlines()) + "\n"
            output.write_text(clean, encoding="utf-8", newline="\n")
            still = ASSETS / f"cover-{mode}-still.png"
            cover.render_png(clean, str(still))
            print(f"[ok] Wrote {output.name} and {still.name}")
        cover.render_png(cover.compose(cfg, "dark", directory, social=True), str(ASSETS / "social-dark.png"))
        print("[ok] Wrote social-dark.png")


if __name__ == "__main__":
    main()
