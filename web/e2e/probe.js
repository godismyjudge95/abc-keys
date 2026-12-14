(async () => {
  const names = performance.getEntriesByType("resource").map(e => e.name).filter(n => n.endsWith(".wav"));
  const ctx = new AudioContext();
  const byLen = {};
  for (const url of names) {
    const buf = await ctx.decodeAudioData(await (await fetch(url)).arrayBuffer());
    const key = buf.duration.toFixed(5);
    (byLen[key] = byLen[key] || []).push(url.split("/").pop().replace(".wav", ""));
  }
  window.__clipNames = byLen;
  window.__played = [];
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...a) {
    window.__played.push({ t: Math.round(performance.now()), clip: (byLen[this.buffer.duration.toFixed(5)] || ["?"]).join("|") });
    return start.apply(this, a);
  };
  const dupes = Object.values(byLen).filter(v => v.length > 1);
  return { lengths: Object.keys(byLen).length, dupes };
})()
