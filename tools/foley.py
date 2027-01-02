"""Builds every sound effect from real recordings: python3 tools/foley.py KIT KENNEY
KIT: unpacked npm package @fastmotion/sfx (SFX Kit by Wyzowl, CC0). KENNEY: folder holding the unpacked Kenney packs (CC0).
Writes assets/audio/effects.ogg with src/shared/SoundMap.luau, and the punches as files of their own."""
import glob, os, subprocess, sys, tempfile, numpy as np
from scipy.io import wavfile
R = 44100; KIT, KEN = sys.argv[1:3]
def load(name, rate=1.0):
    p = (glob.glob(f'{KIT}/sounds/*/{name}.flac') + glob.glob(f'{KEN}/*/Audio/{name}.ogg'))[0]
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '2', '-ar', str(int(R / rate)), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float); x /= np.abs(x).max() + 1e-9
    return x[max(0, int(np.argmax(np.abs(x).max(1) > .02)) - 60):] # starts on the sound, so hits land on their frame
def mix(*layers, cap=3.2): # (name, start, gain, speed)
    L = [(load(n, s), int(a * R), g) for n, a, g, s in layers]; o = np.zeros((max(a + len(x) for x, a, g in L), 2))
    for x, a, g in L: o[a:a + len(x)] += x * g
    o = o[:int(cap * R)]; o *= .92 / np.abs(o).max(); k = np.nonzero(np.abs(o).max(1) > .003)[0][-1] + 1; o = o[:k]; f = min(1800, k); o[-f:] *= np.linspace(1, 0, f)[:, None]; return o
S = {}
for i, (a, b) in enumerate([(0, 1), (1, 3), (2, 0), (4, 2)], 1): S[f'hit{i}'] = mix((f'impactPunch_heavy_00{a}', 0, 1, 1), (f'impactPunch_medium_00{b}', .004, .5, 1.1), ('impact-medium-firm', 0, .3, 1.15))
for i, a in enumerate([0, 2, 3], 1): S[f'thud{i}'] = mix((f'impactSoft_heavy_00{a}', 0, 1, .9), (f'impactPunch_heavy_00{a}', 0, .6, .8), ('impact-heavy-firm', 0, .5, .95))
for i, a in enumerate(['whoosh-fast-medium', 'whoosh-fast-hard', 'swish-medium'], 1): S[f'swing{i}'] = mix((a, 0, 1, 1))
S['ko1'] = mix(('impactPunch_heavy_000', 0, 1, .82), ('impactPunch_heavy_003', .006, .8, .95), ('cinematic-slam-big', 0, .7, 1), ('boom-hit-strong', 0, .6, 1), cap=2.4)
S['ko2'] = mix(('impactPunch_heavy_004', 0, 1, .78), ('impactPunch_heavy_001', .008, .8, .9), ('cinematic-drum-big', 0, .7, 1), ('impact-deep-hard', 0, .7, 1), cap=2.4)
SOLO = list(S)
S.update(click=mix(('click-tap-medium', 0, 1, 1)), pop=mix(('pop-medium-bubble', 0, 1, 1)), ping=mix(('tone-ding-mid', 0, 1, 1)), tick=mix(('click-rocker-medium', 0, 1, 1.15)),
    lock=mix(('mechanical-latch-heavy', 0, 1, 1.1), ('impact-light-firm', 0, .6, 1), ('tone-ding-low', .01, .5, 1)), bass=mix(('boom-drop-strong', 0, 1, 1)), lunge=mix(('whoosh-medium-hard', 0, 1, 1.05), ('whoosh-fast-hard', .03, .6, .9)),
    win=mix(('sting-bold-short', 0, 1, 1), ('celebration-popper', 0, .6, 1), ('celebration-confetti', .05, .45, 1)), riser=mix(('riser-1s-strong', 0, 1, 1)), crack=mix(('impactPlank_medium_002', 0, 1, 1.25), ('impactMining_001', .012, .7, 1.3), ('foley-wood-touch', .05, .6, 1.2)),
    hatch=mix(('cinematic-slam-big', 0, .9, 1.05), ('appear-burst', 0, .8, 1), ('celebration-popper', .04, .8, 1), ('shimmer-medium-sparkle', .08, .7, 1)), coin=mix(('money-coin-drop', 0, 1, 1)), cash=mix(('money-register', 0, 1, 1), ('money-coins-pour', .12, .6, 1)),
    level=mix(('notification-success-fanfare', 0, 1, 1), ('shimmer-short-sparkle', .1, .4, 1)), error=mix(('notification-error-soft', 0, 1, 1)), bell=mix(*[('impactBell_heavy_001', i * .26, 1, 1.25) for i in range(3)]), gate=mix(('mechanical-shutter-heavy', 0, 1, .8), ('cinematic-metal-big', .5, .5, 1)),
    roar=mix(('bass-rumble-short', 0, 1, 1.1), ('cinematic-thunder-big', 0, .5, 1.1), cap=2), shine=mix(('shimmer-short-sparkle', 0, 1, 1)), night=mix(('bass-sub-drop-medium', 0, 1, 1), ('shimmer-long-soft', .1, .4, .8)),
    windup=mix(('reverse-whoosh-medium-strong', 0, 1, 1)), heart=mix(('impact-deep-soft', 0, 1, .8), ('impact-deep-soft', .2, .65, .72)), slam=mix(('cinematic-drum-massive', 0, 1, 1), ('cinematic-slam-massive', 0, .7, 1)), tunnel=mix(('riser-1s-strong', 0, .8, 1.25), ('whoosh-slow-hard', .1, .8, 1)),
    boxed=mix(('impactWood_heavy_001', 0, 1, .85), ('impactSoft_heavy_001', 0, .9, .8), ('impact-heavy-hard', 0, .6, .9)), cheer=mix(('celebration-applause-big', 0, 1, 1), cap=3.2), zip=mix(('zip-in-medium', 0, 1, 1)), step=mix(('footstep_grass_001', 0, 1, 1)), type=mix(('click-hover-firm', 0, 1, 1)))
# Every effect is brought to a similar loudness, so nothing jumps out.
def level(x, want=.16):
    w = int(.05 * R); e = np.sqrt(np.convolve((x ** 2).mean(1), np.ones(w) / w, 'same')); g = want / (np.percentile(e[e > e.max() * .1], 90) + 1e-9); return np.tanh(x * min(g, 2.2)) * .95
def save(x, path):
    with tempfile.NamedTemporaryFile(suffix='.wav') as t: wavfile.write(t.name, R, (np.clip(x, -1, 1) * 32767).astype(np.int16)); subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t.name, '-c:a', 'libvorbis', '-q:a', '6', path], check=True)
for p in glob.glob('assets/audio/fx_*.ogg'): os.remove(p)
at, rows, out = 0., [], []
for n, x in S.items():
    x = level(x, .24 if n in SOLO else .16)
    if n in SOLO: save(x, f'assets/audio/fx_{n}.ogg'); rows.append((n, 0, len(x) / R)); continue
    rows.append((n, at, at + len(x) / R)); out += [x, np.zeros((int(.2 * R), 2))]; at += len(x) / R + .2
save(np.concatenate(out), 'assets/audio/effects.ogg')
open('src/shared/SoundMap.luau', 'w').write('-- Where each effect starts and ends inside assets/audio/effects.ogg. Names that end in a number are takes of one sound, each in its own file.\n-- Written by tools/foley.py from public domain (CC0) recordings: SFX Kit by Wyzowl, and Kenney (kenney.nl).\nreturn {\n' + ''.join(f'\t{n} = {{ {a:.3f}, {b:.3f} }},\n' for n, a, b in rows) + '}\n')
for n, a, b in rows: print(n, round(b - a, 2), end='  ')
