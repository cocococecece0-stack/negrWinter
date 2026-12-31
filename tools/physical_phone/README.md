# Physical handset contract

The production class lives in native/interface/phone/physical_handset.gd. Instantiate it once per active phone presentation and parent it to the active Camera3D (camera-local -Z points out). The class has no InputEvent, network, save or player-control dependency. The caller owns camera selection, app UI and input capture, and may reparent it when switching camera viewpoints.

* set_screen_texture(Texture2D) uses the actual PhoneOS SubViewportTexture directly. There is no readback and no image of a pre-rendered application.
* set_presented(open, immediate=false) raises/lowers model and hand together. Closing rejects UV input immediately; visibility ends when the animation finishes.
* set_focus_mode(active, immediate=false) smoothly changes from the world-facing right side towards the centre and slightly enlarges the phone for reading. Both modes preserve the physical display pick plane.
* get_screen_mesh() returns the real local XY rounded panel at Z=0 (front +Z, UV 0,0 top-left, 1,1 bottom-right).
* screen_uv(camera, viewport_pixel) projects the ray directly onto that mesh and returns normalized UV or Vector2(-1,-1) on a bezel, rear, hidden/closed handset or rounded corner. Forward touches to the live SubViewport using actual UV. The caller decides how to handle drags off the screen.
* set_snow_amount(0..1) optionally changes sparse rim/cloth snow; flakes never cover the display. set_view_aspect(aspect) is optional for separate viewports; normal default follows the camera viewport.
* The complete case envelope is fitted to the actual camera viewport with safe margins; its open pose is cached until lens/size/focus changes. The arm may naturally leave the lower edge. No global camera, render scale, renderer, settings or player edits.

The rounded body, bezel, bumpers, screen plane, buttons, earpiece and cover glass are original procedural geometry. The gloved hand reuses the existing mobile Courier right-hand mesh (MakeHuman CC0) from assets/characters/hero_v4/mobile/hands.glb. The existing Poly Haven Rob Tuytel denim trim/normal/ORM maps provide fabric texture and seams on the fitted parka/cuff and gloved hand. See assets/characters/hero_v4/NOTICE.md, assets/human_v3/provenance.json and assets/human_v3/trim.json for attribution. No external model, reference image or fake UI texture has been packaged.

## QA (Godot 4.7.2)

From an imported project:

    godot --headless --fixed-fps 60 --script tools/physical_phone/model.gd -- --phone-model-test

For visual evidence use a real render surface and set NW_PHONE_MODEL_MEDIA to an existing empty directory:

    godot --rendering-method mobile --fixed-fps 60 --resolution 1218x562 --script tools/physical_phone/model.gd -- --phone-model-test

The fixture uses actual production meshes/shaders and a live test SubViewport (not the final PhoneOS UI), real camera raycasts, six camera lens/aspect combinations, two presentation modes, geometry reuse and open/close transitions. Its CPU check samples vertices and triangle interiors of the actual posed Courier glove against the screen plane. This is a standalone model test; production integration and physical iPhone validation are separate.
