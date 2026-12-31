The original Polestar vector and PNGs are project artwork for negrWinter.
Rebuild with Inkscape from tools/perf/boot_and_stream_v4/compass.svg at 512 and 768 px.
Launch Screen.storyboard is a validation fixture adapted from the Godot Engine template
[misc/dist/apple_embedded_xcode](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/misc/dist/apple_embedded_xcode/godot_apple_embedded/Launch%20Screen.storyboard).
It substitutes only the two template parameters. The exporter owns the live storyboard.
Godot Engine, MIT, see [full notice](GODOT_LICENSE.txt) and https://godotengine.org/license/.
Keep the engine and third-party notices in distribution. In the credits screen show
Engine.get_license_text(), Engine.get_copyright_info() and Engine.get_license_info()
alongside the existing game asset credits. Do not remove game NOTICE files.

Winter Harbor Signs is a 10-character subset of Noto Sans CJK SC 2.004, Adobe and Google, SIL OFL 1.1.
The unchanged copyright and redistribution terms are in [OFL.txt](OFL.txt).
Source [Debian fonts-noto-cjk 1:20240730+repack1-1](https://packages.debian.org/trixie/fonts-noto-cjk),
/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc, face 2, SHA-256
b76b0433203017ca80401b2ee0dd69350349871c4b19d504c34dbdd80541690a.
Run tools/perf/boot_and_stream_v4/font_subset.py to rename and subset with FontTools.
The optional adapter native/core/boot/credits.gd exposes the license texts and font.
