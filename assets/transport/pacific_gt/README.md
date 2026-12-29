# Pacific GT — external licensed visual model

Source: [Khronos Group glTF Sample Assets / CarConcept](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/44b6f9bdb08a5b16e92b91857ec3c87de9401dfa/Models/CarConcept), Eric Chadwick / Darmstadt Graphics Group GmbH (2024), CC BY 4.0; based on Unity Fan's Free Concept Car 004 (CC0). License text: CC-BY-4.0.txt. Original source GLB SHA-256: c272098089d78c5cd9fd9f24ff50ee8acf8d932c55f2d55fc10adb6c8998966b.

Adaptation: remove Khronos branding, preserve authored interior, normal/roughness/AO detail, separate the four wheels, doors, steering, pedals and wipers, align to the existing Pacific GT physics envelope, add distance LODs and speedometer binding. Blender 4.3.2 local export produced 24,542 mobile, 85,893 PC, and 4,531 far polygons (triangulated); Godot runtime acceptance is separate. Existing city textures and vehicle systems are not replaced. Asset build script tools/transport/pacific_gt_build.py; source file is pinned by SHA. 

