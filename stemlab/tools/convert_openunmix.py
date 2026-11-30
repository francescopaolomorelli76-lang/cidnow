#!/usr/bin/env python3
"""
Converte i modelli Open-Unmix (umxhq, licenza MIT) in Core ML per StemLab.

    python3 -m venv venv && source venv/bin/activate
    pip install "openunmix>=1.2" "coremltools>=7" torch torchaudio
    python3 tools/convert_openunmix.py            # crea umx_vocals/drums/bass/other.mlpackage

Poi in StemLab: Impostazioni › Modelli neurali › Importa modelli Core ML… (anche via AirDrop/File),
oppure trascina i quattro .mlpackage nella cartella StemLab/ del progetto Xcode per includerli nell'app.

Contratto atteso dall'app (vedi NeuralMaskEstimator.swift):
  input  "spec": magnitudo STFT [1, 2, 2049, T] (nfft 4096, hop 1024, finestra Hann)
  output "est" : magnitudo stimata dello stem, stessa forma.
"""
import argparse

import coremltools as ct
import openunmix
import torch


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default="umxhq", help="umxhq (MIT) oppure umxl (licenza non commerciale)")
    ap.add_argument("--frames", type=int, default=1024, help="numero massimo di frame per previsione")
    args = ap.parse_args()

    separator = getattr(openunmix, args.model)(device="cpu", pretrained=True)
    for name, model in separator.target_models.items():
        model.eval()
        example = torch.rand(1, 2, 2049, 256)
        traced = torch.jit.trace(model, example)
        frames = ct.RangeDim(lower_bound=8, upper_bound=args.frames, default=256)
        mlmodel = ct.convert(
            traced,
            inputs=[ct.TensorType(name="spec", shape=(1, 2, 2049, frames))],
            outputs=[ct.TensorType(name="est")],
            convert_to="mlprogram",
            compute_precision=ct.precision.FLOAT32,
            minimum_deployment_target=ct.target.iOS17,
        )
        mlmodel.short_description = f"Open-Unmix ({args.model}) – {name}"
        out = f"umx_{name}.mlpackage"
        mlmodel.save(out)
        print("salvato", out)


if __name__ == "__main__":
    main()
