// Start on a user gesture. The music switch is independent of wind and engine FX.
const score = (() => {
  let track,
    enabled = true;
  const key = "nw10.music",
    label = document.getElementById("music10");
  try {
    enabled = localStorage.getItem(key) !== "0";
  } catch {}
  function show() {
    label.textContent = enabled ? "Вкл." : "Выкл.";
  }
  function start() {
    if (!enabled) return;
    if (!track) {
      const data = "__SCORE__";
      if (data.startsWith("__")) return;
      track = new Audio("data:audio/mpeg;base64," + data);
      track.loop = true;
      track.volume = 0.22;
    }
    if (!document.hidden && track.paused) track.play().catch(() => {});
  }
  function toggle() {
    enabled = !enabled;
    show();
    try {
      localStorage.setItem(key, enabled ? "1" : "0");
    } catch {}
    if (enabled) start();
    else track?.pause();
  }
  function update(play, dt) {
    if (!track || !enabled) return;
    if (d === "title") {
      track.pause();
      return;
    }
    const gain = play ? (realm.flying ? 0.83 : realm.active ? 0.61 : 0.38) : 0.12;
    track.volume += (gain - track.volume) * (1 - Math.exp(-dt * 2.4));
  }
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) track?.pause();
    else if (d === "play") start();
  });
  show();
  return { start, toggle, update };
})();
