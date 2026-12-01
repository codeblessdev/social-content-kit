# Recorded voice (talking head, phone footage)

Use it when the voice is a real person recorded with a phone (a founder talking to camera, an interview, a selfie video),
not a generated voice-over. Phone takes recorded at arm's length or outdoors are quiet and full of room noise
(street, wind, reverb). Raising the volume or adding EQ on the raw take raises the noise with it, and the voice still sounds thin.

**Order matters: clean first, then shape.** Remove the noise with a speech-enhancement model, then EQ and compress the clean voice.

## 1. Clean with DeepFilterNet (local, free)

[DeepFilterNet3](https://github.com/Rikorose/DeepFilterNet) is an open-source (MIT / Apache-2.0) neural noise suppressor.
It runs locally on the CPU (about 0.02× real time), the audio never leaves the machine, and commercial use is allowed.
The model downloads once to `~/.cache/DeepFilterNet`.

It needs Python 3.10 and an old torch (newer torchaudio versions break it). `uvx` installs it in an isolated environment.
Ask the person before the first run, because it downloads packages:

```bash
ffmpeg -i take.MOV -vn -ac 1 -ar 48000 raw.wav
uvx --python 3.10 --index https://download.pytorch.org/whl/cpu --index-strategy unsafe-best-match \
  --with torch==2.0.1 --with torchaudio==2.0.2 --with "numpy<2" \
  --from deepfilternet deepFilter raw.wav -o df/
# → df/raw_DeepFilterNet3.wav
```

Process the **whole** take and trim afterwards, so the model sees the noise before the first word.
Unlike ffmpeg's `afftdn` (which reached only ~25 dB of speech-to-noise in our tests and dulled the highs), it drops the
noise floor in the pauses to near silence and keeps the full band of the voice.
If the result sounds too dry or "studio", mix back a little of the original (e.g. `amix` with the raw take at −20 dB).

## 2. Shape: EQ, compression, loudness

```bash
ffmpeg -i df/raw_DeepFilterNet3.wav -af "highpass=f=80,\
equalizer=f=170:t=q:w=0.9:g=3.5,\
equalizer=f=420:t=q:w=1.2:g=-2.5,\
equalizer=f=3000:t=q:w=0.9:g=3.5,\
equalizer=f=7000:t=q:w=1.5:g=-2,\
acompressor=threshold=-26dB:ratio=4:attack=5:release=90:makeup=6:knee=4,\
loudnorm=I=-13:TP=-1.2:LRA=6,alimiter=limit=0.89" -ar 48000 voice-full.wav
ffmpeg -ss <trim_start> -to <trim_end> -i voice-full.wav -ac 2 assets/voice/voice.wav
```

- **+170 Hz**: body. Distance recordings lose it, which is why they sound thin.
- **−420 Hz**: removes the boxy, roomy tone.
- **+3 kHz**: presence and intelligibility on phone speakers.
- **−7 kHz**: softens sibilance.
- **Compressor 4:1**: keeps every word at the same level (the "announcer" feel). `loudnorm` to −13 LUFS for the voice
  puts the final mix around −12 LUFS, which is the usual level on Reels / TikTok.

Or run [clean-voice.sh](clean-voice.sh): `clean-voice.sh take.MOV out.wav [trim_start] [trim_end]`.

## 3. Check before rendering

- Speech-to-noise: compare `volumedetect` on a speech stretch and on a pause. Under ~15 dB, the noise will be audible.
- `showspectrumpic` of a few seconds: the pauses should be dark and the speech harmonics intact up to the top.
- Music under a recorded voice: keep it low (~0.07 gain in the volume automation) and raise it only on the end card.
- You can't listen: tell the person to check it with headphones and with the phone speaker, and keep the previous take as a fallback.

## Related footage tips

- iPhone video is usually HDR (HLG, `color_transfer=arib-std-b67`). Tonemap it to SDR before using it, or it looks washed out/purple:
  `-vf "zscale=t=linear:npl=203,format=gbrpf32le,zscale=p=bt709,tonemap=mobius:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p"`
  (`mobius` keeps skin tones natural; `hable` comes out darker). Encode with `-g 30` so HyperFrames can seek it.
- Captions for a recorded voice: transcribe the real audio (e.g. Parakeet via `onnx-asr`) and use the word timestamps,
  don't caption from the script.
