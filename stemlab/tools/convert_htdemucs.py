#!/usr/bin/env python3
"""
Converte HTDemucs (Meta, licenza MIT) in Core ML per StemLab e ne verifica la correttezza.

    pip install torch==2.7.0 coremltools==8.3.0 demucs==4.0.1 einops julius openunmix soundfile
    python3 tools/convert_htdemucs.py --out StemLab/Models/htdemucs.mlpackage [--random] [--check-coreml]

--random usa pesi casuali (per provare la conversione senza scaricare il modello).
Verifiche:
  1. il percorso "core + STFT/ISTFT esterne" (lo stesso dell'app) coincide con HTDemucs.forward;
  2. con --check-coreml (solo su macOS) l'uscita Core ML coincide con PyTorch.
"""
import argparse
import os
import sys

import numpy as np
import torch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from htdemucs_core import HTDemucsCore, cac, ispec, spec, uncac  # noqa: E402

SEG = 343980


def load(random_weights):
    if random_weights:
        from demucs.htdemucs import HTDemucs
        torch.manual_seed(0)
        m = HTDemucs(sources=["drums", "bass", "other", "vocals"], segment=7.8)
    else:
        from demucs.pretrained import get_model
        bag = get_model("htdemucs")
        m = bag.models[0]
    m.eval()
    return m


def test_signal(seconds=SEG / 44100):
    t = np.arange(int(seconds * 44100)) / 44100
    rng = np.random.default_rng(1)
    v = sum(np.sin(2 * np.pi * 330 * k * t + 0.1 * np.sin(2 * np.pi * 5 * t)) / k for k in range(1, 8)) * 0.2
    b = 0.3 * np.sin(2 * np.pi * 55 * t)
    d = np.zeros_like(t)
    for s in range(0, len(t), 22050):
        n = min(3000, len(t) - s)
        d[s:s + n] += rng.standard_normal(n) * np.exp(-np.arange(n) / 500) * 0.4
    g = 0.1 * np.sin(2 * np.pi * 196 * t) + 0.1 * np.sin(2 * np.pi * 247 * t)
    L = v + b + d + 1.2 * g
    R = v + b + d + 0.4 * g
    return np.stack([L, R]).astype(np.float32)


def pipeline(core_fn, mix):
    """Percorso dell'app: STFT numpy → core → ISTFT numpy + ramo temporale."""
    z = spec(mix.astype(np.float64))
    mag = cac(z).astype(np.float32)[None]
    spec_out, wave_out = core_fn(mix[None], mag)
    zs = uncac(spec_out[0].astype(np.float64))
    return ispec(zs, mix.shape[-1]) + wave_out[0]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="htdemucs.mlpackage")
    ap.add_argument("--random", action="store_true")
    ap.add_argument("--check-coreml", action="store_true")
    ap.add_argument("--skip-convert", action="store_true")
    # 16 bit va in overflow (SNR negativo): si resta a 32 bit.
    ap.add_argument("--fp16", dest="fp16", action="store_true", help="sperimentale: va in overflow")
    a = ap.parse_args()

    model = load(a.random)
    core = HTDemucsCore(model).eval()
    mix = test_signal()

    with torch.no_grad():
        ref = model(torch.from_numpy(mix)[None])[0].numpy()

        def torch_core(m, g):
            s, w = core(torch.from_numpy(m), torch.from_numpy(g))
            return s.numpy(), w.numpy()

        got = pipeline(torch_core, mix)
    err = np.abs(got - ref).max() / (np.abs(ref).max() + 1e-9)
    print(f"[1] core + STFT esterne vs HTDemucs.forward: errore relativo max {err:.2e}")
    assert err < 1e-3, "il percorso dell'app non coincide con HTDemucs"

    if a.skip_convert:
        return
    import coremltools as ct
    # Il "fast path" dell'attenzione usa un operatore che Core ML non conosce: va disattivato prima del tracing.
    if hasattr(torch.backends, "mha"):
        torch.backends.mha.set_fastpath_enabled(False)
    ex_mix = torch.from_numpy(mix)[None]
    ex_mag = torch.from_numpy(cac(spec(mix.astype(np.float64))).astype(np.float32))[None]
    # Tracing con i gradienti attivi: nn.MultiheadAttention non usa il "fast path" (non convertibile).
    for p_ in core.parameters():
        p_.requires_grad_(True)
    with torch.enable_grad():
        traced = torch.jit.trace(core, (ex_mix, ex_mag), check_trace=False)
    ml = ct.convert(
        traced,
        inputs=[ct.TensorType(name="mix", shape=tuple(ex_mix.shape)), ct.TensorType(name="mag", shape=tuple(ex_mag.shape))],
        outputs=[ct.TensorType(name="spec_out"), ct.TensorType(name="wave_out")],
        convert_to="mlprogram",
        compute_precision=ct.precision.FLOAT16 if a.fp16 else ct.precision.FLOAT32,
        minimum_deployment_target=ct.target.iOS15,
    )
    ml.short_description = "HTDemucs (Meta, MIT) per StemLab: drums, bass, other, vocals"
    ml.save(a.out)
    print("[2] salvato", a.out)

    if a.check_coreml:
        for units in [ct.ComputeUnit.CPU_ONLY, ct.ComputeUnit.CPU_AND_GPU]:
            try:
                m2 = ct.models.MLModel(a.out, compute_units=units)
            except Exception as e:  # la GPU delle macchine virtuali può mancare
                print(f"[3] {units}: non disponibile qui ({e})")
                continue

            def coreml_core(m, g):
                o = m2.predict({"mix": m, "mag": g})
                return o["spec_out"], o["wave_out"]

            got2 = pipeline(coreml_core, mix)
            err2 = np.abs(got2 - ref).max() / (np.abs(ref).max() + 1e-9)
            snr = 10 * np.log10(np.sum(ref ** 2) / (np.sum((got2 - ref) ** 2) + 1e-20))
            print(f"[3] Core ML {units}: errore relativo max {err2:.2e}, SNR {snr:.1f} dB")
            limit = 35 if a.fp16 else 60
            assert snr > limit, "Core ML si discosta troppo da PyTorch"


if __name__ == "__main__":
    main()
