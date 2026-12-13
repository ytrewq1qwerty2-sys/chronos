let context: AudioContext | undefined, volume: GainNode, pan: PannerNode;
export function unlock() {
  if (!window.AudioContext) return;
  if (!context) {
    const c = (context = new AudioContext());
    volume = c.createGain();
    volume.gain.value = 0;
    volume.connect(c.destination);
    pan = c.createPanner();
    pan.refDistance = 5;
    pan.setPosition(3, 1, -4);
    pan.connect(volume);
    const buffer = c.createBuffer(1, c.sampleRate * 8, c.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < data.length; i++)
      data[i] =
        (Math.random() * 2 - 1) *
        (0.5 - 0.24 * Math.cos((i / data.length) * 2 * Math.PI));
    for (const [hz, level] of [
      [420, 0.22],
      [1800, 0.058],
    ]) {
      const wind = c.createBufferSource(),
        filter = c.createBiquadFilter(),
        gain = c.createGain();
      wind.buffer = buffer;
      wind.loop = true;
      filter.type = "lowpass";
      filter.frequency.value = hz;
      gain.gain.value = level;
      wind
        .connect(filter)
        .connect(gain)
        .connect(hz === 420 ? volume : pan);
      wind.start();
    }
  }
  void context.resume();
}
export function listen(x: number, z: number, yaw: number) {
  const l = context?.listener;
  l?.setPosition(x, 1.65, z);
  l?.setOrientation(-Math.sin(yaw), 0, -Math.cos(yaw), 0, 1, 0);
}
export function ambient(level: number) {
  if (context) volume.gain.setTargetAtTime(level, context.currentTime, 0.12);
}
const clips = new Map<number, Promise<AudioBuffer>>();
function clip(c: AudioContext, i: number) {
  const cached = clips.get(i);
  if (cached) return cached;
  const loading = fetch("./audio/" + i + ".mp3")
    .then((r) => r.arrayBuffer())
    .then((b) => c.decodeAudioData(b));
  clips.set(i, loading);
  loading.catch(() => clips.delete(i));
  return loading;
}
export function speak(
  i: number,
  offset: number,
  speed: number,
  level: number,
  failed: () => void,
  count: number,
) {
  const c = context;
  if (!c || !level) return;
  let active = true;
  const source = c.createBufferSource(),
    gain = c.createGain();
  gain.gain.value = level;
  source.playbackRate.value = speed;
  source.connect(gain).connect(c.destination);
  const at = c.currentTime;
  const current = clip(c, i);
  if (i + 1 < count) void clip(c, i + 1);
  current
    .then((buffer) => {
      if (!active) return;
      // Preserve the start of a phrase even when a frame is late.
      const position = offset < 1.2 ? 0 : offset + (c.currentTime - at) * speed;
      if (position < buffer.duration) {
        source.buffer = buffer;
        source.start(0, position);
      }
    })
    .catch(() => {
      clips.delete(i);
      if (active) failed();
    });
  return () => {
    active = false;
    if (source.buffer) source.stop();
    gain.disconnect();
  };
}
