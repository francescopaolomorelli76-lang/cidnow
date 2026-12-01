"""
HTDemucs senza STFT/ISTFT, per la conversione in Core ML.

L'app calcola in Swift lo spettrogramma esattamente come HTDemucs._spec e la ISTFT come HTDemucs._ispec;
il modello Core ML riceve:
  mix  [1, 2, L]            forma d'onda del segmento (L = 343980 campioni a 44,1 kHz)
  spec [1, 4, 2048, T]      spettrogramma "complex as channels" (L/R × reale/immaginario), T = 336
e restituisce:
  spec_out [1, S, 4, 2048, T]  spettrogramma stimato di ogni sorgente (denormalizzato)
  wave_out [1, S, 2, L]        ramo temporale di ogni sorgente (denormalizzato)
Lo stem finale è ISTFT(spec_out) + wave_out.
"""
import math

import torch
import torch.nn as nn


class HTDemucsCore(nn.Module):
    def __init__(self, model):
        super().__init__()
        self.m = model

    def forward(self, mix, mag):
        m = self.m
        length = mix.shape[-1]
        x = mag
        B, C, Fq, T = x.shape
        mean = x.mean(dim=(1, 2, 3), keepdim=True)
        std = x.std(dim=(1, 2, 3), keepdim=True)
        x = (x - mean) / (1e-5 + std)
        xt = mix
        meant = xt.mean(dim=(1, 2), keepdim=True)
        stdt = xt.std(dim=(1, 2), keepdim=True)
        xt = (xt - meant) / (1e-5 + stdt)

        saved, saved_t, lengths, lengths_t = [], [], [], []
        for idx, encode in enumerate(m.encoder):
            lengths.append(x.shape[-1])
            inject = None
            if idx < len(m.tencoder):
                lengths_t.append(xt.shape[-1])
                tenc = m.tencoder[idx]
                xt = tenc(xt)
                if not tenc.empty:
                    saved_t.append(xt)
                else:
                    inject = xt
            x = encode(x, inject)
            if idx == 0 and m.freq_emb is not None:
                frs = torch.arange(x.shape[-2], device=x.device)
                emb = m.freq_emb(frs).t()[None, :, :, None].expand_as(x)
                x = x + m.freq_emb_scale * emb
            saved.append(x)

        if m.crosstransformer:
            if m.bottom_channels:
                b, c, f, t = x.shape
                x = x.reshape(b, c, f * t)
                x = m.channel_upsampler(x)
                x = x.reshape(b, -1, f, t)
                xt = m.channel_upsampler_t(xt)
            x, xt = m.crosstransformer(x, xt)
            if m.bottom_channels:
                b, c, f, t = x.shape
                x = x.reshape(b, c, f * t)
                x = m.channel_downsampler(x)
                x = x.reshape(b, -1, f, t)
                xt = m.channel_downsampler_t(xt)

        for idx, decode in enumerate(m.decoder):
            skip = saved.pop(-1)
            x, pre = decode(x, skip, lengths.pop(-1))
            offset = m.depth - len(m.tdecoder)
            if idx >= offset:
                tdec = m.tdecoder[idx - offset]
                length_t = lengths_t.pop(-1)
                if tdec.empty:
                    pre = pre[:, :, 0]
                    xt, _ = tdec(pre, None, length_t)
                else:
                    skip = saved_t.pop(-1)
                    xt, _ = tdec(xt, skip, length_t)

        S = len(m.sources)
        x = x.view(B, S, -1, Fq, T)
        x = x * std[:, None] + mean[:, None]
        xt = xt.view(B, S, -1, length)
        xt = xt * stdt[:, None] + meant[:, None]
        return x, xt


# --- Riferimento numpy di STFT/ISTFT (lo stesso algoritmo implementato in Swift) ---
import numpy as np

NFFT, HOP = 4096, 1024
WIN = (0.5 - 0.5 * np.cos(2 * np.pi * np.arange(NFFT) / NFFT))


def reflect(x, left, right):
    # come F.pad(mode="reflect") sull'ultimo asse (bordo escluso)
    l = x[..., 1:left + 1][..., ::-1]
    r = x[..., -right - 1:-1][..., ::-1]
    return np.concatenate([l, x, r], axis=-1)


def spec(mix):
    """mix [C, L] -> complesso [C, 2048, T] come HTDemucs._spec."""
    L = mix.shape[-1]
    le = int(math.ceil(L / HOP))
    pad = HOP // 2 * 3
    x = reflect(mix, pad, pad + le * HOP - L)
    x = reflect(x, NFFT // 2, NFFT // 2)  # center=True
    frames = 1 + (x.shape[-1] - NFFT) // HOP
    idx = np.arange(NFFT)[None, :] + HOP * np.arange(frames)[:, None]
    fr = x[..., idx] * WIN  # [C, F, N]
    z = np.fft.rfft(fr, axis=-1) / np.sqrt(NFFT)  # normalized=True
    z = np.moveaxis(z, -1, -2)[..., :-1, :]  # [C, 2048, F]
    return z[..., 2:2 + le]


def ispec(z, L):
    """z [..., 2048, T] complesso -> [..., L] come HTDemucs._ispec."""
    pad = HOP // 2 * 3
    le_out = HOP * int(math.ceil(L / HOP)) + 2 * pad
    z = np.concatenate([z, np.zeros_like(z[..., :1, :])], axis=-2)
    z = np.pad(z, [(0, 0)] * (z.ndim - 1) + [(2, 2)])
    F = z.shape[-1]
    fr = np.fft.irfft(np.moveaxis(z, -2, -1) * np.sqrt(NFFT), n=NFFT, axis=-1) * WIN  # [..., F, N]
    total = NFFT + HOP * (F - 1)
    y = np.zeros(z.shape[:-2] + (total,))
    env = np.zeros(total)
    for f in range(F):
        y[..., f * HOP:f * HOP + NFFT] += fr[..., f, :]
        env[f * HOP:f * HOP + NFFT] += WIN ** 2
    y = y[..., NFFT // 2:NFFT // 2 + le_out] / np.maximum(env[NFFT // 2:NFFT // 2 + le_out], 1e-11)
    return y[..., pad:pad + L]


def cac(z):
    """complesso [C, Fr, T] -> reale [C*2, Fr, T] (L re, L im, R re, R im)."""
    return np.stack([z.real, z.imag], axis=1).reshape(-1, z.shape[-2], z.shape[-1])


def uncac(m):
    """reale [S, C*2, Fr, T] -> complesso [S, C, Fr, T]."""
    S, C2, Fr, T = m.shape
    m = m.reshape(S, C2 // 2, 2, Fr, T)
    return m[:, :, 0] + 1j * m[:, :, 1]
