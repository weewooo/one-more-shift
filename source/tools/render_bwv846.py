"""Render bars 1–19 of J.S. Bach, BWV 846, Prelude.
Franz Kroll, Bach-Gesellschaft Ausgabe XIV (Breitkopf & Härtel, 1866), p.3.
https://s9.imslp.org/files/imglnks/usimg/9/96/IMSLP02206-BWV0846.pdf
Adaptation for a slow, soft electric keyboard. No samples or recordings.
Run from the project root using Python 3, NumPy and FFmpeg.
"""
import subprocess
import numpy as np

# Each half bar plays the bass, held tenor, then the three upper notes twice.
bars = [
    (60,64,67,72,76), (60,62,69,74,77), (59,62,67,74,77), (60,64,67,72,76),
    (60,64,69,76,81), (60,62,66,69,74), (59,62,67,74,79), (59,60,64,67,72),
    (57,60,64,67,72), (50,57,62,66,72), (55,59,62,67,71), (55,58,64,67,73),
    (53,57,62,69,74), (53,56,62,65,71), (52,55,60,67,72), (52,53,57,60,65),
    (50,53,57,60,65), (43,50,55,59,65), (48,52,55,60,64),
]
rate = 44100
step = 60 / 46 / 4
length = int(rate * (len(bars) * 16 * step + 8))
mix = np.zeros((length, 2), dtype=np.float32)
for bar, notes in enumerate(bars):
    for beat, voice in enumerate((0,1,2,3,4,2,3,4) * 2):
        start = int(rate * (0.25 + (bar * 16 + beat) * step))
        pitch = notes[voice]
        hold = (8,7,2,2,2)[voice] * step
        t = np.arange(int(rate * (hold + 4))) / rate
        phase = 2*np.pi*440*(2**((pitch-69)/12))*t
        env = (1-np.exp(-t/0.042))*np.exp(-t/1.6 - np.maximum(0,t-hold)/0.55)
        tone = env*(np.sin(phase)+0.19*np.sin(2.001*phase)*np.exp(-t*1.6)+0.038*np.sin(3.003*phase))
        tone *= (0.83,0.64,0.45,0.42,0.39)[voice]
        pan = (pitch-62)*0.004
        mix[start:start+len(t),:] += tone[:,None] * np.array([1-pan,1+pan])
# Short, diffuse tails. Keep the centre image stable for positional game sounds.
for delay, gain in [(0.081,0.19),(0.139,0.13),(0.231,0.09),(0.319,0.06)]:
    n = round(delay * rate)
    mix[n:] += mix[:-n,::-1] * gain
mix *= 0.53 / np.max(np.abs(mix))
mix[-rate:] *= np.linspace(1,0,rate)[:,None]
assert np.isfinite(mix).all() and abs(mix[-1]).max() == 0
subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(rate),"-ac","2","-i","pipe:0","-c:a","libvorbis","-q:a","5","assets/audio/score/bwv846.ogg"],input=mix.tobytes(),check=True)
