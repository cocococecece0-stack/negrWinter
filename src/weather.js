// Independent wet night, with gradual drying when weather changes.
let weatherLock = false;
Sb.push("drizzle");
_m.drizzle = {
  ..._m.night,
  day: 0.14,
  clouds: 0.78,
  rain: 0.71,
  wind: 4.3,
  vis: 920,
  wet: 0.94,
  hemi: 1.61,
  direct: 1.2,
  env: 0.63,
  duration: 118,
};
bb.drizzle = ["#091b38", "#29476a", "#a36669", "#4a4f69", "#4d4953", "#63738c", "#a5cfff"];
for (const season of Object.values(So)) season.order.push("drizzle");
