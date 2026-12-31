# Make AI dialogue clips with Qwen3-TTS on this Mac. Called by `node voices.mjs`.
# Each voice in voice-cast.json is designed once from its description (VoiceDesign)
# and saved to voice-refs/<id>.wav; every line is then cloned from that reference
# (Base model) so a character sounds the same on every line.
# Input: a JSON file of jobs [{key, voice, spoken}]. Output: voice-cache/<key>.m4a.
import json, os, re, subprocess, sys, tempfile
import numpy as np, soundfile as sf, mlx.core as mx

here = os.path.dirname(os.path.abspath(__file__))
cast = json.load(open(os.path.join(here, 'voice-cast.json')))
SR = 24000
_models = {}


def model(name):
    if name not in _models:
        from mlx_audio.tts.utils import load_model
        _models[name] = load_model(cast['models'][name])
    return _models[name]


def audio(results):
    return np.concatenate([np.array(r.audio) for r in results]).astype(np.float32)


def reference(vid):
    v = cast['voices'][vid]
    path = os.path.join(here, 'voice-refs', vid + '.wav')
    if not os.path.exists(path):
        mx.random.seed(v['seed'])
        a = audio(model('design').generate_voice_design(text=v['ref_text'], instruct=v['instruct'], language='Korean'))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        sf.write(path, a, SR)
        print('designed', vid, round(len(a) / SR, 2), 's', flush=True)
    return path, v['ref_text']


def quality(a, spoken):
    # Silence, clipping and length checks on the raw clip; lower is better.
    env = np.sqrt(np.convolve(a * a, np.ones(240) / 240, 'same'))
    loud = np.where(env > 10 ** (-45 / 20))[0]
    if not len(loud):
        return ['silent']
    problems, quiet, run = [], env[loud[0]:loud[-1]] < 10 ** (-45 / 20), 0
    for q in quiet:
        run = run + 1 if q else 0
        if run == int(1.3 * SR):
            problems.append('gap')
    per_char = (loud[-1] - loud[0]) / SR / max(1, len(spoken.replace(' ', '')))
    if per_char > 0.32 or per_char < 0.07:
        problems.append('length %.2fs/char' % per_char)
    if (np.abs(a) >= 0.999).sum() > 20:
        problems.append('clipped')
    return problems


def norm(s):
    return re.sub(r'[^가-힣0-9]', '', s)


def cer(a, b):
    d = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        p, d[0] = d[0], i
        for j, y in enumerate(b, 1):
            p, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, p + (x != y))
    return d[-1] / max(1, len(b))


def heard(a):
    try:
        import mlx_whisper
    except ImportError:
        return None
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        sf.write(tmp.name, a, SR)
        return mlx_whisper.transcribe(tmp.name, path_or_hf_repo=cast['models']['asr'], language='ko')['text'].strip()


def encode(a, path):
    # Loudness to -18 LUFS, trim the tail, mono AAC for iPhone Safari.
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        sf.write(tmp.name, a, SR)
        out = subprocess.run(['ffmpeg', '-nostats', '-i', tmp.name, '-af', 'ebur128', '-f', 'null', '-'], capture_output=True, text=True).stderr
        lufs = float(re.search(r'I:\s+(-?[\d.]+)', out[out.rfind('Summary'):]).group(1))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', tmp.name, '-af',
                        f'areverse,silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.1,areverse,'
                        f'volume={-18 - lufs:.2f}dB,alimiter=limit=0.84:level=false,apad=pad_dur=0.12',
                        '-ac', '1', '-ar', str(SR), '-c:a', 'aac', '-b:a', cast['bitrate'], '-movflags', '+faststart', path], check=True)


def main(jobs_path):
    jobs = json.load(open(jobs_path))
    os.makedirs(os.path.join(here, 'voice-cache'), exist_ok=True)
    report = []
    for n, job in enumerate(jobs, 1):
        out = os.path.join(here, 'voice-cache', job['key'] + '.m4a')
        if os.path.exists(out):
            continue
        ref, ref_text = reference(job['voice'])
        best = None
        for seed in range(cast['attempts']):
            mx.random.seed(seed)
            a = audio(model('clone').generate(text=job['spoken'], ref_audio=ref, ref_text=ref_text, lang_code='korean'))
            problems = quality(a, job['spoken'])
            text = heard(a)
            error = cer(norm(text), norm(job['spoken'])) if text is not None else 0
            if error > cast['max_cer']:
                problems.append('heard %.0f%%' % (error * 100))
            score = (len(problems), error)
            if best is None or score < best[0]:
                best = (score, a, problems, text, seed)
            if not problems:
                break
        _, a, problems, text, seed = best
        encode(a, out)
        row = dict(key=job['key'], voice=job['voice'], spoken=job['spoken'], heard=text, seed=seed, problems=problems)
        report.append(row)
        print(f'[{n}/{len(jobs)}]', job['voice'], 'seed', seed, problems or 'ok', job['spoken'][:30], flush=True)
    json.dump(report, open(jobs_path + '.report.json', 'w'), ensure_ascii=False, indent=1)


if __name__ == '__main__':
    if sys.argv[1] == '--refs':
        for vid in sys.argv[2].split(','):
            reference(vid)
    else:
        main(sys.argv[1])
