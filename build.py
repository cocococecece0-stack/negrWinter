"""Assemble one portable WebGL document from local sources, no network."""

from pathlib import Path
import json, base64

src = Path(__file__).resolve().parent / "src"
assets = src.parent / "assets"


def bundle():
    code = (src / "engine.js").read_text()
    for module in [
        "flight",
        "weather",
        "arsenal",
        "combat",
        "suit",
        "eclipse",
        "realm",
        "arcana",
    ]:
        marker = "/*@" + module + "*/"
        assert code.count(marker) == 1, marker
        code = code.replace(
            marker,
            (src / (module + (".glsl" if module == "eclipse" else ".js"))).read_text(),
        )
    return code


def build():
    images = {}
    for path in sorted(assets.glob("*_diff_1k.jpg")):
        key = path.name.removesuffix("_diff_1k.jpg")
        images[key] = {
            slot: base64.b64encode(
                (assets / (key + "_" + typ + "_1k.jpg")).read_bytes()
            ).decode()
            for slot, typ in [("map", "diff"), ("normalMap", "nor_gl")]
        }
    page = (
        (src / "shell.html")
        .read_text()
        .replace("/*@style*/", (src / "storm.css").read_text())
        .replace("@credits", (assets / "CREDITS.txt").read_text())
    )
    code = (
        bundle()
        .replace("__MODELS__", (assets / "models.json").read_text())
        .replace("__TEXTURES__", json.dumps(images))
    )
    (src.parent / "index.html").write_text(page.replace("/*@game*/", code))


if __name__ == "__main__":
    build()
