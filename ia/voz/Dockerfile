# Natural voice of the DJ: Chatterbox Multilingual for Latin American Spanish, on CPU, with an OpenAI-style
# /v1/audio/speech. The model downloads on the first start into the "modelos" volume (about 3 GB).
FROM python:3.11-slim
RUN apt-get update && apt-get install -y --no-install-recommends git curl libsndfile1 ffmpeg && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir torch==2.8.0 torchaudio==2.8.0 --index-url https://download.pytorch.org/whl/cpu
RUN pip install --no-cache-dir numpy==1.26.0 resampy==0.4.3 librosa==0.10.0 s3tokenizer transformers==4.46.3 \
    diffusers==0.29.0 omegaconf==2.3.0 resemble-perth==1.0.1 silero-vad==5.1.2 conformer==0.3.2 safetensors \
    huggingface_hub fastapi uvicorn
WORKDIR /app
# Inference code of Resemble's es-MX Space (MIT)
RUN git clone --depth 1 https://huggingface.co/spaces/ResembleAI/Chatterbox-Multilingual-TTS-es-mx-latam space && rm -rf space/.git
# A reference voice: a sample of Resemble's own demos (Mexican woman); add yours to the voces folder
RUN mkdir -p /voces-incluidas && curl -fsSL -o /voces-incluidas/mx_mujer.wav \
    https://storage.googleapis.com/chatterbox-demo-samples/mtl-v3-single-language-prompts/es-latam/es_mx_f1.wav
COPY server.py /app/space/server.py
WORKDIR /app/space
ENV HF_HOME=/modelos
# The voices of the folder, and the one that comes with it when the folder is empty
CMD ["sh", "-c", "mkdir -p /voces && [ -n \"$(ls -A /voces 2>/dev/null)\" ] || cp /voces-incluidas/* /voces/; exec uvicorn server:app --host 0.0.0.0 --port 8880"]
