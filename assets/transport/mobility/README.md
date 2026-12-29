# District shuttle and estate

Original negrWinter meshes by the project contributors, pinned to [PR92](https://github.com/cocococecece0-stack/negrWinter/tree/d41a5850714825d03b82502f1ef1884379f2a01f/assets/morozov_props). Repository terms apply. The designs, glazing and three hand-built tiers come from tools/morozov_v4/fleet.py and estate.py. No external car design or new third-party redistribution grant. The enamel uses Rob Tuytel’s [Blue Metal Plate](https://polyhaven.com/a/blue_metal_plate), Poly Haven CC0. See the [van and sound credits](../README.md) for the unchanged Cesium and qubodup derivatives.

Run PR46 cloud.sh run with tools/transport/mobility.py and absolute checkout and output directories after --. Export each blend with cloud.sh export and its corresponding profile, --ratio 1.0. Preserve the original 36° split normals and metre UVs. The second stream stores surface ID and rigid wheel membership in X, twelve-ray ambient visibility in Y. Its coordinates are data, unsuitable for a lightmap unwrap. Passenger glass shares the existing windscreen. One opaque material per moving vehicle. Tyres at ground level, +Z forward. The coach is a service vehicle without a player boarding prompt.

SHA-256 of the source files, relative to the checkout

```
cfca79aa3f3e7e5b095dbaf5e503e6d09a994d761f20e59a0c83c2b04afb7663  assets/morozov_props/mobile/coach.obj
7078fbce136578a00c609afe3ffa0664e1ab00a98e9fd3a4461d66974b5736df  assets/morozov_props/mobile/estate.obj
9cb9d0dc062cc2df4e396c38740b43d77e920a4050de8624aa0df8556e5022d8  assets/morozov_props/mobile_far/coach.obj
753e8d327ae0757177c60d0b952ba051045bf8bbe4cc638f3d81afe40f58ebd1  assets/morozov_props/mobile_far/estate.obj
906fb7a77972efebdee022c78e2710a0a8e711fc146fd21280f62640da37720e  assets/morozov_props/pc/coach.obj
e3d09d9f927bb2a4d58f21aa9ef732c93de439e1bb96c2cb5e95af32ccc48c9a  assets/morozov_props/pc/estate.obj
7709bf8cb11ed2519f5cc51d92f2c6087d7f28a802e47c20e90ba635f311975a  assets/morozov_props/mobile/windscreen.obj
7709bf8cb11ed2519f5cc51d92f2c6087d7f28a802e47c20e90ba635f311975a  assets/morozov_props/pc/windscreen.obj
a0162bffce47d4a35613a12af22571b28c18412dc5805cbb69eac343554ef750  assets/blue_metal_plate_diff_1k.jpg
970f0273c9e2e3b4fc8338bfd58a28c413b70ac4d1734d9dc8a136724bde56e6  assets/blue_metal_plate_nor_gl_1k.jpg
9321b539fe9cf0136ea04c3405b95ae82383f31c258b9c0e37ff8a1e577b637f  assets/architecture/blue_metal_plate_arm_1k.jpg
```
