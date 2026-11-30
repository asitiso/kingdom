import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const folder = fileURLToPath(new URL('../assets/audio', import.meta.url));
const rate = 24000;
const tau = 2 * Math.PI;
const frequency = (midi) => 440 * Math.pow(2, (midi - 69) / 12);
const sampleCount = (seconds) => Math.round(seconds * rate);

await mkdir(folder, { recursive: true });

async function render(name, buffer) {
  const wav = Buffer.alloc(44 + buffer.length * 2);
  wav.write('RIFF', 0);
  wav.writeUInt32LE(wav.length - 8, 4);
  wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(rate, 24);
  wav.writeUInt32LE(rate * 2, 28);
  wav.writeUInt16LE(2, 32);
  wav.writeUInt16LE(16, 34);
  wav.write('data', 36);
  wav.writeUInt32LE(buffer.length * 2, 40);
  for (let i = 0; i < buffer.length; i++) {
    const amplitude = Math.max(-1, Math.min(1, buffer[i]));
    wav.writeInt16LE(Math.round(amplitude * 32767), 44 + i * 2);
  }
  await writeFile(`${folder}/${name}.wav`, wav);
}

function note(buffer, start, duration, pitch, volume, tone) {
  const offset = sampleCount(start);
  const length = sampleCount(duration);
  const hz = frequency(pitch);
  for (let frame = 0; frame < length; frame++) {
    const time = frame / rate;
    const point = (frame + offset) % buffer.length;
    if (tone === 'strings') {
      const envelope = Math.min(1, time * 4, (duration - time) * 3.3);
      const vibrato = 0.10 * Math.sin(time * tau * 4.2);
      const phase = hz * time * tau + vibrato;
      buffer[point] += volume * envelope *
        (Math.sin(phase) * 0.66 + Math.sin(phase * 2) * 0.23 + Math.sin(phase * 3) * 0.11);
    } else {
      const envelope = Math.min(1, time * 110, (duration - time) * 8) * Math.exp(-time * 3.6);
      const phase = hz * time * tau;
      buffer[point] += volume * envelope *
        (Math.sin(phase) * 0.84 + Math.sin(phase * 2.01) * 0.13 + Math.sin(phase * 3.01) * 0.06);
    }
  }
}

const chords = [[50, 57, 62, 65], [46, 53, 58, 62], [53, 60, 65, 69], [48, 55, 60, 64],
  [43, 50, 58, 62], [46, 53, 58, 65], [45, 52, 57, 61], [50, 57, 62, 65]];
const melody = [[74, 77, 76, 72], [74, 70, 69, 72], [69, 72, 77, 79], [76, 74, 72, 67],
  [70, 74, 77, 81], [77, 74, 70, 69], [73, 76, 79, 76], [74, 69, 65, 62]];

function score(secondsPerBeat, energetic, low) {
  const buffer = new Float32Array(sampleCount(secondsPerBeat * 32));
  for (let bar = 0; bar < chords.length; bar++) {
    const start = bar * 4 * secondsPerBeat;
    const chord = chords[bar];
    for (const pitch of chord) {
      note(buffer, start, secondsPerBeat * 4.2, pitch - low, 0.037, 'strings');
    }
    for (let i = 0; i < 8; i++) {
      const pitch = chord[[0, 2, 1, 3, 1, 2, 3, 2][i]] + 12 - low;
      note(buffer, start + i * secondsPerBeat * 0.5, secondsPerBeat * 1.55, pitch, 0.075, 'harp');
      if (energetic && i % 2 === 0) {
        note(buffer, start + i * secondsPerBeat * 0.5, secondsPerBeat * 0.64, chord[0] - 12 - low, 0.11, 'harp');
      }
    }
    for (let i = 0; i < 4; i++) {
      const at = start + i * secondsPerBeat;
      note(buffer, at, secondsPerBeat * 1.65, melody[bar][i] - low, 0.15, energetic ? 'harp' : 'strings');
      note(buffer, at + 0.22, secondsPerBeat * 1.35, melody[bar][i] - low, 0.025, 'harp');
    }
  }
  return buffer;
}

await render('title', score(0.73, false, 0));
await render('forest', score(0.55, true, 0));
await render('boss', score(0.44, true, 5));
await render('city', score(0.82, false, 3));
await render('tower', score(0.51, true, 7));
await render('fortress', score(0.65, true, 2));

const chapelBeat = 0.61;
const chapel = new Float32Array(sampleCount(chapelBeat * 36));
const verses = [
  [50, [69, 72, 74]], [46, [77, 74, 72]], [53, [69, 72, 77]],
  [48, [76, 74, 72]], [43, [70, 74, 79]], [46, [77, 74, 70]],
  [45, [69, 73, 76]], [50, [77, 76, 74]], [50, [72, 69, 65]]
];
verses.forEach(([bass, phrase], bar) => {
  const start = bar * chapelBeat * 4;
  note(chapel, start, chapelBeat * 4.5, bass, 0.10, 'strings');
  note(chapel, start + chapelBeat, chapelBeat * 3.3, bass + 7, 0.033, 'strings');
  phrase.forEach((pitch, beat) => {
    const at = start + chapelBeat * (beat * 1.25);
    note(chapel, at, chapelBeat * 2.35, pitch, 0.12, 'harp');
    note(chapel, at + 0.19, chapelBeat * 1.6, pitch, 0.024, 'harp');
  });
});
await render('chapel', chapel);

const starBeat = 0.58;
const observatory = new Float32Array(sampleCount(starBeat * 32));
const starChords = [[45, 52, 57, 60], [41, 48, 52, 57], [48, 55, 59, 64], [43, 50, 55, 62],
  [45, 52, 57, 64], [38, 45, 50, 57], [41, 48, 53, 60], [40, 47, 52, 56]];
starChords.forEach((chord, bar) => {
  const start = bar * starBeat * 4;
  note(observatory, start, starBeat * 4.3, chord[0], 0.084, 'strings');
  note(observatory, start + starBeat, starBeat * 3.4, chord[2], 0.037, 'strings');
  [1, 2, 3, 2, 1, 3, 1, 2].forEach((degree, beat) => {
    const at = start + starBeat * beat * 0.5;
    note(observatory, at, starBeat * 1.65, chord[degree] + 12, 0.108, 'harp');
    if (beat % 3 === 0) note(observatory, at + 0.17, starBeat * 1.4, chord[degree] + 24, 0.038, 'harp');
  });
});
await render('observatory', observatory);

const archiveBeat = 0.71;
const archive = new Float32Array(sampleCount(archiveBeat * 32));
const archivePhrases = [[43, 62, 65, 60], [46, 65, 63, 57], [41, 60, 63, 65], [45, 64, 61, 57],
  [43, 62, 67, 65], [44, 63, 60, 56], [38, 62, 65, 69], [43, 67, 62, 58]];
archivePhrases.forEach(([bass, ...phrase], bar) => {
  const start = bar * archiveBeat * 4;
  note(archive, start, archiveBeat * 4.3, bass, 0.10, 'strings');
  note(archive, start + 0.12, archiveBeat * 3.7, bass + 7, 0.046, 'strings');
  phrase.forEach((pitch, beat) => {
    const at = start + archiveBeat * 1.25 * beat;
    note(archive, at, archiveBeat * 2.4, pitch, 0.087, 'strings');
    note(archive, at + 0.15, archiveBeat * 1.6, pitch + 12, 0.021, 'harp');
  });
});
await render('archive', archive);

const reunionBeat = 0.67;
const reunion = new Float32Array(sampleCount(reunionBeat * 32));
const reunionPhrases = [[50, 69, 72, 74], [46, 74, 70, 69], [53, 72, 77, 81], [48, 76, 74, 72],
  [43, 67, 70, 74], [46, 77, 74, 70], [45, 69, 73, 76], [50, 77, 74, 69]];
reunionPhrases.forEach(([bass, ...phrase], bar) => {
  const start = bar * reunionBeat * 4;
  note(reunion, start, reunionBeat * 4.25, bass, 0.075, 'strings');
  note(reunion, start + reunionBeat * 0.45, reunionBeat * 3.7, bass + 7, 0.044, 'strings');
  phrase.forEach((pitch, beat) => {
    const at = start + reunionBeat * (beat * 1.25);
    note(reunion, at, reunionBeat * 2.05, pitch, 0.116, 'harp');
    note(reunion, at + 0.18, reunionBeat * 1.7, pitch - 12, 0.053, 'strings');
  });
});
await render('reunion', reunion);
await render('finale', score(0.47, true, 4));
await render('ending', score(0.84, false, 0));

function bellTone(buffer, start, hz, volume) {
  const offset = sampleCount(start);
  const partials = [[0.50, 0.14, 1.75], [1, 0.46, 2.0], [2.01, 0.22, 3.2],
    [2.46, 0.13, 4.9], [3.05, 0.08, 7.1], [4.16, 0.035, 10.2]];
  for (let frame = offset; frame < buffer.length; frame++) {
    const time = (frame - offset) / rate;
    const envelope = Math.min(1, time * 180, (buffer.length - frame) / rate * 9);
    for (const [ratio, amplitude, decay] of partials) {
      buffer[frame] += envelope * volume * amplitude * Math.exp(-time * decay) *
        Math.sin(tau * hz * ratio * time);
    }
  }
}

const charge = new Float32Array(sampleCount(1.21));
bellTone(charge, 0.0, 317, 0.28);
bellTone(charge, 0.19, 425, 0.27);
await render('bell_charge', charge);
const toll = new Float32Array(sampleCount(2.45));
bellTone(toll, 0.0, 174, 0.72);
await render('bell_toll', toll);
const interrupted = new Float32Array(sampleCount(0.76));
bellTone(interrupted, 0.0, 436, 0.32);
bellTone(interrupted, 0.06, 304, 0.28);
await render('bell_break', interrupted);

for (const [name, duration, pitch, volume] of [['tap', 0.17, 156, 0.21], ['heavy', 0.43, 68, 0.48],
  ['war_impact', 0.66, 48, 0.69]]) {
  const samples = new Float32Array(sampleCount(duration));
  let random = 147071;
  for (let index = 0; index < samples.length; index++) {
    const time = index / rate;
    random = (Math.imul(random, 1664525) + 1013904223) >>> 0;
    const grit = random / 2147483648 - 1;
    const thump = Math.sin(tau * pitch * time * (1 - time));
    const envelope = Math.min(1, time * 900, (duration - time) * 50) * Math.exp(-time * 17);
    samples[index] = (grit * 0.50 + thump * 0.55) * envelope * volume;
  }
  await render(name, samples);
}

for (const [name, pitches] of [['magic', [74, 81, 86]], ['combo', [62, 69, 74, 77, 86]],
  ['hymn', [65, 69, 72, 81]], ['silence_wave', [61, 54, 49]],
  ['star_align', [81, 88, 93]], ['interrupt', [69, 57, 36]], ['reunion_call', [62, 67, 69, 74, 81]]]) {
  const sound = new Float32Array(sampleCount(1.1));
  pitches.forEach((pitch, i) => {
    const start = i * 0.055;
    note(sound, start, 0.83, pitch, 0.16, 'harp');
    note(sound, start + 0.11, 0.65, pitch, 0.038, 'harp');
  });
  await render(name, sound);
}

const finalCombo = new Float32Array(sampleCount(1.55));
[50, 57, 62, 69, 74, 77, 81, 86].forEach((pitch, index) => {
  const start = index * 0.063;
  note(finalCombo, start, 1.08, pitch, 0.13, 'harp');
  note(finalCombo, start + 0.20, 0.90, pitch, 0.033, 'strings');
});
await render('final_combo', finalCombo);
