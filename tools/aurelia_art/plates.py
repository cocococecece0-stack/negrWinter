"""Typeset five fictional Aurelia plates in a shared 512 px opaque atlas.
Run using Python 3 and Inkscape with DejaVu Sans Condensed installed.
The dark left and right margins are part of the wide fastback bracket.
"""
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

out = Path(__file__).resolve().parents[2] / "assets/aurelia_art/tags.png"
data = ['<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">',
        '<rect width="512" height="512" fill="#22292d"/>']
for i, tag in enumerate(["KJL 317", "RX 7826", "15C 049", "VNE 241", "TQ 8629"]):
    ink = ["#14344d", "#dec58e", "#573829", "#204442", "#142e52"][i]
    base = ["#eeeae1", "#213548", "#eeb34e", "#d9e6dc", "#e5e4e1"][i]
    data.append(f'''<g transform="translate(0 {100*i+9})" font-family="DejaVu Sans Condensed" font-weight="bold" fill="{ink}" text-anchor="middle">
    <rect x="139" width="234" height="90" rx="9" fill="{base}" />
    <rect x="143" y="3" width="226" height="84" rx="6" fill="none" stroke="{ink}" stroke-width="1.4"/>
    <text x="256" y="19" font-size="16" letter-spacing="4">AURELIA</text>
    <text x="256" y="66" font-size="48" letter-spacing="1">{tag}</text>
    <path d="M163 74H349V78H163Z" fill="{ink}"/>
    <path d="M211 74H301V78H211Z" fill="#bd5138"/>
    <circle cx="177" cy="13" r="3.8" fill="#77716d"/>
    <circle cx="335" cy="13" r="3.8" fill="#77716d"/>
    </g>''')
data.append("</svg>")
with TemporaryDirectory() as temp:
    svg = Path(temp) / "tags.svg"
    svg.write_text("\n".join(data))
    subprocess.run(["inkscape", str(svg), "-o", str(out)], check=True)
