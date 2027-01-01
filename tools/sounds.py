"""Composes every sound and all the music from scratch: python3 tools/sounds.py
Writes assets/audio/effects.ogg (every effect in one file, because Roblox limits audio uploads), three looping
music tracks, and src/shared/SoundMap.luau with the start and end of each effect."""
import os, subprocess, tempfile, numpy as np, scipy.signal as sg
from scipy.io import wavfile
R = 44100; rng = np.random.default_rng(3); TAU = 2 * np.pi
T = lambda d: np.arange(int(d * R)) / R
mid = lambda n: 440 * 2 ** ((n - 69) / 12)
def env(t, a, d, s=0.0, r=0.0, hold=0.0): # attack, exponential decay toward s, release at the end
    e = np.minimum(t / max(a, 1e-4), 1) * (s + (1 - s) * np.exp(-np.maximum(t - a - hold, 0) / max(d, 1e-4)))
    return e * (np.clip((t[-1] - t) / r, 0, 1) if r else 1)
def filt(x, kind, f, q=2): return sg.sosfilt(sg.butter(q, np.clip(np.array(f) / (R / 2), 1e-4, .99), kind, output='sos'), x, axis=0)
noise = lambda n: rng.normal(0, 1, n)
def sweep(f): return np.sin(TAU * np.cumsum(f) / R)
def saw(f, t, n=5, spread=.006): return sum(sg.sawtooth(TAU * f * (1 + spread * (k - n // 2) / max(n // 2, 1)) * t + rng.uniform(0, 6)) for k in range(n)) / n ** .6
def pad_to(x, n): return np.pad(x, [(0, max(0, n - len(x)))] + [(0, 0)] * (x.ndim - 1))[:n]
def mix(*parts): # (signal, start seconds, gain)
    n = max(int(s * R) + len(x) for x, s, g in parts); o = np.zeros(n)
    for x, s, g in parts: i = int(s * R); o[i:i + len(x)] += x * g
    return o
def room(x, size=.5, wet=.25, dark=5000):
    t = T(size * 2.2); out = []
    for c in range(2): ir = np.random.default_rng(20 + c).normal(0, 1, len(t)) * np.exp(-t / size * 3.2); ir = filt(filt(ir, 'low', dark), 'high', 250); ir /= np.sqrt((ir ** 2).sum()); s = x if x.ndim == 1 else x[:, c]; out.append(pad_to(s, len(s) + len(ir)) * (1 - wet * .4) + sg.fftconvolve(pad_to(s, len(s) + len(ir)), ir)[:len(s) + len(ir)] * wet)
    return np.stack(out, 1)
loud = lambda x, d=1.6: np.tanh(x * d) / np.tanh(d)

# ---- effects
def boom(d=1.1, top=150, low=34, grit=.25):
    t = T(d); return loud(sweep(low + (top - low) * np.exp(-t / .045)) * env(t, .002, d / 3.6) + filt(noise(len(t)), 'low', 420) * env(t, .001, .07) * grit, 2)
def smack(bright=1.0, d=.28):
    t = T(d); leather = filt(noise(len(t)), 'band', [500, 2600]) * env(t, .0006, .022) * 2.2; snap = filt(noise(len(t)), 'high', 2800) * env(t, .0004, .008) * 1.5 * bright; body = sweep(74 + 210 * np.exp(-t / .016)) * env(t, .001, .075) * 1.5
    return loud(leather + snap + body, 1.8)
def bell(f, d=1.4, hard=1.0):
    t = T(d); return sum(np.sin(TAU * f * m * t) * a * np.exp(-t / (d * k)) for m, a, k in ((1, 1, .34), (2.0, .5, .22), (2.99, .32 * hard, .13), (4.2, .22 * hard, .08), (5.43, .14 * hard, .05))) * np.minimum(t / .0015, 1)
def pluck(f, d=.5, bright=.5):
    t = T(d); return (np.sin(TAU * f * t) + bright * np.sin(TAU * f * 2 * t) * np.exp(-t / .07) + bright * .6 * np.sin(TAU * f * 4 * t) * np.exp(-t / .03)) * env(t, .002, d / 3.4)
def whoosh(d=.34, lo=350, hi=3200):
    t = T(d); u = t / d; c = lo + (hi - lo) * np.sin(np.pi * u) ** 1.6; n = noise(len(t)); o = np.zeros(len(t)); a = b = 0.
    f = 2 * np.sin(np.pi * np.minimum(c, 9000) / R)
    for i in range(len(t)): h = n[i] - a - .55 * b; b += f[i] * h; a += f[i] * b; o[i] = b
    return o * np.sin(np.pi * u) ** 1.3 * .8
chord = lambda ns, f=pluck, gap=.0, d=1.2: mix(*[(f(mid(n), d), i * gap, 1 / len(ns) ** .6) for i, n in enumerate(ns)])
def shatter(d=.8, n=46):
    return mix(*[(bell(rng.uniform(1900, 7600), .22, 1.6) * .5, abs(rng.normal(0, .12)), rng.uniform(.1, .5)) for _ in range(n)], (filt(noise(int(.18 * R)), 'high', 2200) * env(T(.18), .0005, .03), 0, 1.4))
def riser(d=1.1):
    t = T(d); u = t / d; f = 110 * 2 ** (u * 3); x = sg.sawtooth(TAU * np.cumsum(f) / R) * .35 + sg.sawtooth(TAU * np.cumsum(f * 1.008) / R) * .35 + filt(noise(len(t)), 'high', 1800) * .35 * u; return filt(x, 'low', 5200) * u ** 1.6
def roar(d=1.5):
    t = T(d); u = t / d; f = 82 * (1 + .35 * np.exp(-t / .25)) * (1 + .05 * np.sin(TAU * 27 * t) + .03 * filt(noise(len(t)), 'low', 30)); g = sg.sawtooth(TAU * np.cumsum(f) / R) + .7 * sg.sawtooth(TAU * np.cumsum(f * .502) / R) + noise(len(t)) * .5
    g *= 1 + .6 * np.sin(TAU * 34 * t); v = sum(filt(g, 'band', [c * .8, c * 1.25]) * a for c, a in ((430, 1.3), (900, .9), (2300, .35))); return loud(v * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** .6 * np.minimum(t / .05, 1), 2.6)
def gate(d=1.0): # slats rattling down, then a slam
    return mix(*[(filt(noise(int(.05 * R)), 'band', [900, 4200]) * env(T(.05), .0005, .012) + bell(310 + 24 * (i % 3), .05, 2)[:int(.05 * R)] * .5, i * d / 15, .5 + i * .03) for i in range(15)], (boom(.8, 180, 46, .9), d, 1.2), (bell(210, .6, 2.4), d, .35))
ring = mix(*[(bell(1046, 1.5, 1.5) + bell(1318 * .998, 1.5, 1.4) * .6, i * .24, 1) for i in range(3)]) # a boxing ring's ding ding ding
t4 = T(.05); click = mix((filt(noise(len(t4)), 'band', [3800, 8600]) * env(t4, .0004, .006), 0, 1.2), (pluck(1318, .09, .8), 0, .8), (pluck(1976, .1, .6), .028, .6))
ogre = lambda: mix((smack(1.1, .4), 0, 1.1), (boom(1.3, 170, 32, .5), 0, 1.3), (filt(noise(int(.5 * R)), 'band', [90, 900]) * env(T(.5), .004, .12), .01, .7))
SFX = dict(
    hit=(smack(), .10), thud=(boom(.55, 120, 46, .7), .12), ping=(bell(523.25, .9) * .8 + pad_to(pluck(1046.5, .5), int(.9 * R)) * .4, .22), click=(click, .06), swing=(whoosh(), .10), lunge=(whoosh(.5, 180, 5200), .18), bass=(boom(1.7, 130, 31, .2), .25),
    win=(mix((boom(1.2, 160, 33, .4), 0, .8), (chord([65, 69, 72, 77, 81, 84], pluck, .045, 1.7), 0, 1.1), (chord([53, 60, 65, 69], lambda f, d: filt(saw(f, T(d)), 'low', 2600) * env(T(d), .01, .5), 0, 1.5), 0, .7), (shatter(.8, 20), .28, .25)), .4),
    tick=(mix((pluck(587.33, .07, 1), 0, 1), (filt(noise(int(.02 * R)), 'high', 4200) * env(T(.02), .0003, .003), 0, .7)), .04), lock=(mix((boom(.5, 200, 52, .5), 0, 1), (bell(587.33, .7, .8), 0, .7), (smack(.6, .15), 0, .5)), .16),
    ko=(ogre(), .3), riser=(riser(), .15), crack=(mix((filt(noise(int(.06 * R)), 'high', 1500) * env(T(.06), .0003, .008), 0, 1.3), (filt(noise(int(.05 * R)), 'band', [700, 3500]) * env(T(.05), .0003, .01), .035, .9), (filt(noise(int(.05 * R)), 'high', 2500) * env(T(.05), .0003, .007), .075, .8), (boom(.25, 210, 80, .2), 0, .7)), .14),
    hatch=(mix((ogre(), 0, .8), (shatter(1.0, 60), .0, .7), (chord([65, 72, 77, 81, 84, 89], pluck, .05, 1.6), .1, 1)), .45), coin=(mix((bell(1568, .28, .7), 0, .7), (bell(2093, .5, .7), .065, .9)), .12), pop=(sweep(330 + 620 * T(.11) / .11) * env(T(.11), .003, .035), .08),
    level=(chord([65, 69, 72, 77, 81], pluck, .07, .9), .3), error=(mix((filt(saw(174, T(.13), 2), 'low', 1500) * env(T(.13), .003, .06), 0, 1), (filt(saw(138, T(.2), 2), 'low', 1300) * env(T(.2), .003, .08), .11, 1)), .08),
    bell=(ring, .4), gate=(gate(), .25), roar=(roar(), .45), shine=(mix(*[(bell(mid(n), .8, .5), i * .05, .6) for i, n in enumerate([89, 93, 96, 101, 105])]), .4), night=(chord([50, 57, 62, 65], lambda f, d: filt(saw(f, T(d), 5), 'low', 900) * env(T(d), .25, 1.1, 0, .5), .12, 2.4), .6))

def effects():
    at, rows, out = 0., [], []
    for name, (x, wet) in SFX.items():
        x = filt(np.asarray(x, float), 'high', 24); y = room(x, .35 + wet, wet * .8); peak = np.abs(y).max(); y = loud(y / peak * .95, 1.15) * .9
        k = np.nonzero(np.abs(y).max(1) > .004)[0][-1] + 1; y = y[:k]; f = min(400, k); y[-f:] *= np.linspace(1, 0, f)[:, None]
        rows.append((name, at, at + len(y) / R)); gap = np.zeros((int(.15 * R), 2)); out += [y, gap]; at += len(y) / R + .15
    with open('src/shared/SoundMap.luau', 'w') as f: f.write('-- Where each effect starts and ends inside assets/audio/effects.ogg. Written by tools/sounds.py.\nreturn {\n' + ''.join(f'\t{n} = {{ {a:.3f}, {b:.3f} }},\n' for n, a, b in rows) + '}\n')
    return np.concatenate(out)

# ---- music
def song(bpm, bars, build):
    beat = 60 / bpm; n = int(bars * 4 * beat * R); tail = int(3 * R); buses = {}
    def put(bus, x, b, gain=1., pan=0.): # b: position in beats
        o = buses.setdefault(bus, np.zeros((n + tail, 2))); i = int(b * beat * R); x = np.asarray(x); m = min(len(x), n + tail - i)
        if m > 0: o[i:i + m] += (np.stack([x[:m] * np.cos((pan + 1) * np.pi / 4), x[:m] * np.sin((pan + 1) * np.pi / 4)], 1) * 1.414 if x.ndim == 1 else x[:m]) * gain
    level = build(put, beat); duck = np.ones(n + tail)
    for b in level.pop('_kicks', []): i = int(b * beat * R); m = min(int(.26 * R), n + tail - i); duck[i:i + m] = np.minimum(duck[i:i + m], .42 + .58 * np.linspace(0, 1, m) ** .7)
    total = np.zeros((n + tail, 2))
    for bus, (gain, wet, ducked) in level.items():
        x = buses[bus]; x = room(x, .9, wet)[:n + tail] if wet else x; total += x * gain * (duck[:, None] if ducked else 1)
    total[:tail] += total[n:n + tail]; total = total[:n] # the tail rings over the start, so the loop has no seam
    total = filt(np.concatenate([total[-R:], total]), 'high', 28)[R:]; total = total - .45 * filt(total, 'low', 110) + .55 * filt(total, 'high', 900) + .8 * filt(total, 'high', 3200); total /= np.sqrt((total ** 2).mean()) * 6.2; return np.tanh(total * 1.05) * .93

def kick(d=.34, p=150): t = T(d); return loud(sweep(46 + p * np.exp(-t / .022)) * env(t, .001, .11) + filt(noise(len(t)), 'high', 3000) * env(t, .0004, .003) * .25, 1.7)
def snare(d=.24, tone=196): t = T(d); return loud((sweep(tone + 70 * np.exp(-t / .01)) * env(t, .001, .05) * .8 + filt(noise(len(t)), 'band', [1300, 8500]) * env(t, .001, .07)), 1.5)
def clap(d=.26): t = T(d); e = sum(env(np.maximum(t - o, 0) + 1e-6, .0005, .008) * (t >= o) for o in (0, .011, .021)) + env(np.maximum(t - .03, 0) + 1e-6, .001, .07) * (t >= .03); return filt(noise(len(t)), 'band', [900, 5200]) * e
def hat(d=.05): t = T(d); return filt(noise(len(t)), 'high', 7200) * env(t, .0005, d / 4)
def shaker(d=.08): t = T(d); return filt(noise(len(t)), 'band', [4500, 9500]) * np.sin(np.pi * t / d) ** 2
def keys(f, d): t = T(d); m = np.sin(TAU * f * 14 * t) * np.exp(-t / .05) * .35 + np.sin(TAU * f * t) * np.exp(-t / .5) * .9; return (np.sin(TAU * f * t + m) + .3 * np.sin(TAU * 2 * f * t) * np.exp(-t / .2)) * env(t, .004, .75, 0, .05) # electric piano
def marimba(f, d=.55): t = T(d); return (np.sin(TAU * f * t) * np.exp(-t / .16) + .35 * np.sin(TAU * f * 3.93 * t) * np.exp(-t / .035) + .12 * np.sin(TAU * f * 9.2 * t) * np.exp(-t / .012)) * np.minimum(t / .001, 1)
def sub(f, d): t = T(d); return loud(np.sin(TAU * f * t) + .28 * np.sin(TAU * 2 * f * t) + .1 * np.sin(TAU * 3 * f * t), 1.2) * env(t, .006, .9, .5, .04)
def strings(f, d, cut=2400): t = T(d); return filt(np.stack([saw(f, t, 7, .009), saw(f, t, 7, .009)], 1), 'low', cut) * (np.minimum(t / .35, 1) * np.clip((d - t) / .35, 0, 1))[:, None]
def brass(f, d, cut=3000): t = T(d); x = saw(f, t, 3, .004); a = filt(x, 'low', 900); b = filt(x, 'low', cut); w = np.exp(-t / .16); return (a * (1 - w) + b * w) * env(t, .012, .5, .55, .04)
def lead(f, d): t = T(d); vib = 1 + .006 * np.sin(TAU * 5.6 * t) * np.clip((t - .15) / .2, 0, 1); p = TAU * np.cumsum(f * vib) / R; x = sg.square(p, .32) * .5 + sg.sawtooth(p * 1.003) * .4; return filt(x, 'low', 3800) * env(t, .006, .5, .6, .04)

def hub(put, beat): # "Snowy Meadow": warm, bouncy and easy to leave on. F major, 102 bpm
    prog = [(41, [60, 64, 67, 69]), (38, [60, 62, 65, 69]), (46, [58, 62, 65, 69]), (36, [58, 60, 64, 67])] # Fmaj9 Dm7 Bbmaj7 C7
    bridge = [(46, [58, 62, 65, 69]), (45, [57, 60, 64, 67]), (43, [58, 62, 65, 67]), (48, [58, 60, 65, 67])]
    A = [(0, 77, .75), (.75, 74, .5), (1.5, 72, .75), (2.5, 69, .5), (3, 72, 1), (4, 74, .75), (4.75, 77, .5), (5.5, 74, .5), (6, 72, 1.5), (8, 70, .5), (8.5, 74, .5), (9, 77, .75), (10, 79, .5), (10.5, 77, .5), (11, 74, 1), (12, 72, .5), (12.5, 74, .5), (13, 76, .75), (14, 79, .75), (15, 76, .75)]
    B = [(0, 81, 1), (1.5, 79, .5), (2, 77, 1), (3, 74, 1), (4, 79, 1), (5.5, 77, .5), (6, 76, 1), (7, 72, 1), (8, 77, .75), (9, 74, .5), (9.5, 70, .5), (10, 74, 1), (11, 77, 1), (12, 79, 1.5), (14, 81, .5), (14.5, 79, .5), (15, 76, 1)]
    kicks = []
    for bar in range(32):
        part = bar // 8; b = bar * 4; root, ch = (bridge if part == 2 else prog)[bar % 4]
        for s, g in ((0, 1), (1.5, .55), (2.5, .8)): [put('keys', keys(mid(n), 1.0), b + s + i * .012, .16 * g, (-.5, -.15, .2, .5)[i]) for i, n in enumerate(ch)]
        if part != 0: [put('pad', strings(mid(n - 12), 4 * beat + .3, 1500), b, .05) for n in ch]
        for s, d, o in ((0, .9, 0), (1.5, .4, 0), (2, .8, 0), (3, .4, 12), (3.5, .45, 7)): put('bass', sub(mid(root + o - (12 if root + o > 52 else 0)), d * beat), b + s, .55)
        if bar >= 2:
            for s in ((0, 2.5) if bar % 2 else (0, 1.75, 2.5)): put('drum', kick(), b + s, .8); kicks.append(b + s)
            for s in (1, 3): put('snap', clap(), b + s, .4); put('snap', snare(.16, 240), b + s, .18)
            for k in range(8): sw = .07 if k % 2 else 0; put('top', hat(.035 if k % 4 != 2 else .09), b + k / 2 + sw, (.16, .09, .2, .1)[k % 4], .25); put('top', shaker(), b + k / 2 + .25 + sw / 2, .07, -.35)
            if bar % 8 == 7: [put('drum', snare(.12, 220 + 25 * k), b + 3 + k / 4, .16 + .06 * k) for k in range(4)]
    for start, tune, voice in ((0, A, 0), (16, A, 0), (32, A, 1), (48, A, 1), (64, B, 1), (80, B, 1), (96, A, 2), (112, A, 2)):
        for s, n, d in tune:
            put('tune', marimba(mid(n), .7), start + s, .34, -.12)
            if voice: put('bells', bell(mid(n + 12), .9, .4), start + s, .07, .35)
            if voice == 2: put('tune', marimba(mid(n - 5 if (n - 5) % 12 in (0, 2, 4, 5, 7, 9, 10) else n - 4), .6), start + s, .16, .3)
    return dict(keys=(1, .22, True), pad=(1, .3, True), bass=(.8, 0, True), drum=(.95, .03, False), snap=(.8, .16, False), top=(1, .05, False), tune=(1, .26, False), bells=(1, .45, False), _kicks=kicks)

def punch(put, beat): # "Step In The Ring": a walk-out anthem. D minor, 134 bpm
    prog = [(38, [62, 65, 69]), (34, [62, 65, 70]), (41, [60, 65, 69]), (36, [60, 64, 67])]; kicks = []
    riff = [(0, 74, .5), (.5, 74, .25), (1, 77, .5), (1.5, 74, .25), (2, 72, .5), (2.75, 69, .5), (3.5, 72, .5), (4, 74, .5), (4.5, 74, .25), (5, 77, .5), (5.5, 79, .5), (6, 81, 1), (7, 79, .5), (7.5, 77, .5), (8, 79, .5), (8.5, 77, .25), (9, 74, .5), (9.5, 77, .5), (10, 72, 1), (11, 69, .5), (11.5, 72, .5), (12, 76, .5), (12.5, 74, .25), (13, 76, .5), (13.5, 79, .5), (14, 81, 1), (15, 84, .9)]
    for bar in range(32):
        part = bar // 8; b = bar * 4; root, ch = prog[bar % 4]; calm = part == 2 and bar % 8 < 4
        for k in range(8):
            if not calm or k % 2 == 0: f = mid(root + (12 if k in (3, 6) else 0)); t = T(.4 * beat); put('bass', filt(saw(f, t, 3, .004), 'low', 700 + 500 * (k % 2)) * env(t, .004, .14) * .6 + np.sin(TAU * f * t) * env(t, .004, .2) * .7, b + k / 2, .5)
        if not calm:
            for s in range(4): put('drum', kick(.3, 170), b + s, .95); kicks.append(b + s)
            for s in (1, 3): put('snap', clap(), b + s, .5); put('snap', snare(), b + s, .38)
            for k in range(4): put('top', hat(.1), b + k + .5, .28, .15)
            for k in range(16): put('top', hat(.03), b + k / 4, (.12, .05, .08, .06)[k % 4], -.2)
        else: put('drum', kick(.5, 120), b, .9); kicks.append(b); put('snap', clap(), b + 3, .5)
        for s, d in ((0, .4), (.75, .3), (1.5, .4), (2.75, .3), (3.5, .35)) if part != 2 else ((0, 3.4),): [put('brass', brass(mid(n), d * beat * 1.5), b + s, .12, p) for n, p in zip(ch + [ch[0] - 12], (-.4, .1, .45, 0))]
        if part >= 1: [put('pad', strings(mid(n), 4 * beat + .3, 2100), b, .045) for n in ch]
        for k in range(16): put('arp', pluck(mid((ch + [ch[0] + 12])[(k * 3) % 4] + 12), .2, .9), b + k / 4, .055 if part else .03, .5 if k % 2 else -.5)
        if bar % 8 == 7: [put('drum', snare(.14, 180 + 12 * k), b + 2 + k / 4, .1 + .055 * k) for k in range(8)]; put('top', riser(4 * beat), b, .16)
        if bar % 8 == 0: t = T(2.2); put('top', filt(noise(len(t)), 'high', 3600) * env(t, .002, .5), b, .2); put('drum', boom(1.4, 120, 36, .2), b, .6)
    for start in (32, 48, 96, 112): [put('lead', lead(mid(n), d * beat * 1.05), start + s, .14, .05) for s, n, d in riff]
    for start in (80,): [put('lead', lead(mid(n - 12), d * beat), start + s, .11) for s, n, d in riff]
    return dict(bass=(1, 0, True), drum=(1, .03, False), snap=(.85, .16, False), top=(1, .07, False), brass=(1, .2, True), pad=(1, .3, True), arp=(1, .35, True), lead=(1, .3, False), _kicks=kicks)

def boss(put, beat): # "Frostmaw": half drums, half blizzard. D minor with a flat second, 148 bpm
    prog = [(38, [62, 65, 69]), (39, [63, 67, 70]), (38, [62, 65, 69]), (36, [60, 63, 67])]; kicks = []
    for bar in range(32):
        part = bar // 8; b = bar * 4; root, ch = prog[bar // 2 % 4]
        for k in range(16):
            if k % 16 in (0, 1, 2, 4, 6, 7, 8, 10, 12, 13, 14): f = mid(root + (12 if k in (6, 14) else 0)); t = T(.24 * beat); put('bass', loud(filt(saw(f, t, 3, .006), 'low', 1300), 2.2) * env(t, .003, .09), b + k / 4, .5)
        for s in (0, .75, 2, 2.5) if bar % 2 == 0 else (0, 1.5, 2, 2.75): put('drum', kick(.32, 190), b + s, 1); kicks.append(b + s)
        for s in (1, 3): put('snap', snare(.3, 170), b + s, .62); put('snap', clap(), b + s, .3)
        for k in range(8): put('top', hat(.06), b + k / 2, .2 if k % 2 else .12, .2)
        for s in (0, 1.5, 3) if part % 2 else (0, 3.25): put('tom', boom(.5, 190 - 30 * (s > 1), 62, .3), b + s, .5, -.3 if s else .3)
        if part: [put('choir', filt(strings(mid(n + 12), 4 * beat + .2, 3200), 'high', 350), b, .05) for n in ch]
        for k in range(8): put('bells', bell(mid(ch[(k * 2) % 3] + 24), .5, .7), b + k / 2, .045, .6 if k % 2 else -.6)
        if part in (1, 3): [put('brass', brass(mid(n), d * beat, 2400), b + s, .2) for s, n, d in (((0, root + 24, 1.4), (1.5, root + 27, .5), (2, root + 31, 1.8)) if bar % 2 == 0 else ((0, root + 29, 1.4), (1.5, root + 27, .5), (2, root + 25, 1.8)))]
        if bar % 8 == 7: [put('tom', boom(.3, 240 - 14 * k, 70, .4), b + 2 + k / 4, .3 + .05 * k, (k % 4 - 1.5) / 3) for k in range(8)]
        if bar % 8 == 0: t = T(2.4); put('top', filt(noise(len(t)), 'high', 3000) * env(t, .002, .6), b, .22)
    return dict(bass=(.9, 0, True), drum=(1, .03, False), snap=(.85, .18, False), top=(1, .06, False), tom=(1, .2, False), choir=(1, .45, True), bells=(1, .5, False), brass=(1, .28, True), _kicks=kicks)

def save(name, x, q):
    with tempfile.NamedTemporaryFile(suffix='.wav') as f: wavfile.write(f.name, R, (np.clip(x, -1, 1) * 32767).astype(np.int16)); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f.name, '-c:a', 'libvorbis', '-q:a', str(q), f'assets/audio/{name}.ogg'], check=True)
    print(name, '%.1fs' % (len(x) / R), os.path.getsize(f'assets/audio/{name}.ogg') // 1024, 'KB', 'peak %.2f rms %.3f' % (np.abs(x).max(), np.sqrt((x ** 2).mean())))
if __name__ == '__main__':
    os.makedirs('assets/audio', exist_ok=True); save('effects', effects(), 6)
    save('music_hub', song(102, 32, hub), 5); save('music_punch', song(134, 32, punch), 5); save('music_boss', song(148, 32, boss), 5)
