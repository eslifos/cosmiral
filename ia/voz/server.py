"""OpenAI-compatible /v1/audio/speech over Chatterbox Multilingual es-MX (LatAm), on CPU."""
import io, os, re, threading, wave
import numpy as np
import torch
from fastapi import FastAPI, HTTPException
from fastapi.responses import Response
from pydantic import BaseModel
from chatterbox.src.chatterbox.tts import ChatterboxTTS

torch.set_num_threads(int(os.getenv("TTS_THREADS", "8")))
VOICES_DIR = "/voces"
MAX_CHUNK = int(os.getenv("TTS_MAX_CHUNK", "220"))
MODEL = ChatterboxTTS.from_pretrained("cpu")
LOCK = threading.Lock()
app = FastAPI()


class Speech(BaseModel):
    input: str
    voice: str = "mx_mujer"
    model: str | None = None
    response_format: str | None = "wav"
    speed: float | None = None


def voice_path(name: str) -> str:
    for ext in (".wav", ".flac", ".mp3"):
        p = os.path.join(VOICES_DIR, os.path.basename(name) + ext)
        if os.path.exists(p):
            return p
    raise HTTPException(400, f"unknown voice {name}")


def chunks(text: str):
    """Sentences joined up to MAX_CHUNK characters (the model is trained on short pieces)."""
    out, cur = [], ""
    for s in re.split(r"(?<=[.!?…;])\s+", text.strip()):
        while len(s) > MAX_CHUNK:
            cut = s.rfind(",", 0, MAX_CHUNK)
            cut = cut if cut > 40 else s.rfind(" ", 0, MAX_CHUNK)
            out.append(s[:cut + 1].strip()); s = s[cut + 1:].strip()
        if cur and len(cur) + 1 + len(s) > MAX_CHUNK:
            out.append(cur); cur = s
        else:
            cur = f"{cur} {s}".strip()
    if cur:
        out.append(cur)
    return [c for c in out if c]


@app.get("/health")
def health():
    return {"ok": True, "voices": sorted(os.path.splitext(f)[0] for f in os.listdir(VOICES_DIR))}


@app.post("/v1/audio/speech")
def speech(req: Speech):
    text = (req.input or "").strip()
    if not text:
        raise HTTPException(400, "empty input")
    prompt = voice_path(req.voice)
    pieces = []
    with LOCK:
        for c in chunks(text):
            wav = MODEL.generate(c, language_id="es", audio_prompt_path=prompt,
                                 exaggeration=float(os.getenv("TTS_EXAGGERATION", "0.5")),
                                 cfg_weight=float(os.getenv("TTS_CFG", "0.5")),
                                 temperature=float(os.getenv("TTS_TEMPERATURE", "0.8")))
            pieces.append(wav.squeeze(0).cpu().numpy())
            pieces.append(np.zeros(int(MODEL.sr * 0.15), dtype=np.float32))
    audio = np.concatenate(pieces)
    pcm = (np.clip(audio, -1, 1) * 32767).astype(np.int16)
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(MODEL.sr); w.writeframes(pcm.tobytes())
    return Response(buf.getvalue(), media_type="audio/wav")
