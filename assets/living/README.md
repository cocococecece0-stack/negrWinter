# Street assets

* The signal assemblies, workwear, winter coat, guild apron, office suit, rig and custom pose layers are project work. Blender 5.3.1 sources live in `tools/living`. Run each builder through PR46 cloud.sh run with absolute scratch .blend and profile (mobile, mobile_far or pc), then cloud.sh export with that profile. Keep source assets and .blend outside the game.
* Face and hand topology use [MakeHuman base.obj and default_weights.mhw](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data) under CC0, Data Collection AB, Joel Palmius and Jonas Hauquier. Place 3dobjs/base.obj as makehuman-base.obj and rigs/default_weights.mhw next to the output .blend. The script checks the source digest and weights license. No likeness or identifying scan. The four outfits share a base face.
* Motion uses the existing [Quaternius Universal Animation Library](../animations/LICENSE.txt) (CC0, Quaternius with Gonzalo Furnier). Courier tracks drive the 13-joint rig in place. Gaze, counter work, sitting and turn follow-through are authored pose layers.
* [Denim Fabric](https://polyhaven.com/a/denim_fabric) by Rob Tuytel, Poly Haven, [CC0](https://polyhaven.com/license). denim_arm.jpg is the 1K ARM map paired with the existing diffuse and OpenGL normal. ARM and normals are sampled as data.
* [Blue Metal Plate](https://polyhaven.com/a/blue_metal_plate) by Rob Tuytel, Poly Haven CC0, supplies the existing photographic finish on the signal and stop GLBs. UV.x identifies a finish. The shader derives its 2.5 m projection in local space. The district route boards, pressed canopies, bent seat arms, and glass backing are project work.
* [Sixteen room views and their sources](../xinhai_facades/LICENSE.md) come from the existing CC0 panorama array. The room intersection code and physical projecting bays are original. Noctis uses its existing oak behind leaded panes. Traffic and the Pacific GT reuse the project's own fastback, wheel and coupe surfaces.

## In game

In the expedition use X or ВИД. A sphere sweep shortens the camera offset and returns to the normal eye view in tight spaces. Interactions use the existing eye ray. In the main campaign enter the Pacific GT with E or В машину. Use C or Камера for the driver view, the movement stick or WASD to drive, Space or Тормоз to stop and E to leave. C remains the checkpoint key in the expedition.

The face and wardrobe are shared within each role. The gloves use the hand mesh and thumb weights from the same CC0 source. Finger curl is a vertex deformation. The procedural sleeve and wrist instrument remain. The first-person camera selects mobile or PC gloves. The far glove export is for asset inspection, never loaded into the viewmodel.

## Reproduction

Run from the game checkout with Godot 4.7.2 after import. Use an isolated XDG_DATA_HOME for gameplay tests.

```sh
godot --headless --script tools/living/check.gd
for test in check cities drive shoulder_test; do
  godot --headless --fixed-fps 60 --script "tools/living/$test.gd" -- --touch
done
godot --rendering-method mobile --audio-driver Dummy --disable-vsync --fixed-fps 60 --resolution 640x360 --script tools/living/budget.gd -- --touch
```

The last command collects counters only. To compare an earlier checkout run it there with the absolute path of the same budget.gd. It uses seven warm-up frames and the median of seven further frame intervals. Static memory is Godot's allocator reading and video memory is the renderer estimate. Neither is process RSS or a physical iPhone measurement.

### Mobile counters

Godot 4.7.2, Vulkan llvmpipe, 640×360 with --touch. PR81 bc768ea → 162ba8f, before the furniture layer correction and extra test assertions. City order and camera positions are fixed in budget.gd. The desktop process selects the mobile art profile and retains the desktop traffic count. Each point is a sample, not a whole-city maximum.

| City | Draws | Visible primitives | Static MiB | Video MiB | Median interval in ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Aurelia | 38 → 41 | 76,980 → 72,412 | 97.0 → 100.3 | 487.4 → 496.6 | 756.2 → 844.1 |
| Xinhai | 71 → 71 | 120,962 → 121,724 | 96.8 → 100.7 | 555.0 → 563.9 | 157.4 → 133.2 |
| Noctis | 12 → 12 | 27,988 → 26,868 | 93.0 → 95.8 | 534.8 → 543.5 | 144.3 → 151.8 |
| Morozov | 99 → 100 | 111,445 → 111,733 | 93.6 → 96.5 | 572.8 → 581.4 | 154.8 → 239.7 |

Intervals got worse at three points, especially Morozov. Shader compilation, other CPU tests and cache state can affect this short software run. The extra renderer memory at all four points is also a regression. The physical phone, sustained performance, thermal behaviour and visual quality in motion have not been assessed.
