"""Escucha cada canción de la biblioteca de Cosmiral y guarda cómo suena.

Por canción: la huella de sonido (Discogs-EffNet, 1280 números), sus estilos de Discogs, el ánimo, si tiene voz y en
qué idioma se canta, y el pulso del inicio y del final (tiempo, compases y dónde cambia de sección) para mezclar en
el cambio de frase. Guarda todo en /salida/sonido.sqlite y retoma donde se quedó; una canción cambiada se analiza otra
vez. --exportar hace el mapa (48 dimensiones) que lee el servidor.

Uso:
  analizar.py --muestra 20         unas canciones al azar, con su tiempo
  analizar.py --horas 7            sigue con la biblioteca hasta que pasen esas horas
  analizar.py --exportar           escribe /salida/music-sound.json
"""
import argparse, base64, json, os, random, sqlite3, sys, time, traceback

import numpy as np

BASE = "/cosmiral/jellyfin.db"
SALIDA = "/salida/sonido.sqlite"
MODELOS = "/modelos"
DIMENSIONES = 48

def canciones():
    db = sqlite3.connect(f"file:{BASE}?mode=ro&immutable=1", uri=True)
    rows = db.execute(
        "select Id, Path, DateModified from BaseItems where Type='MediaBrowser.Controller.Entities.Audio.Audio' "
        "and Path is not null and IsVirtualItem = 0").fetchall()
    db.close()
    return [(i.replace("-", "").lower(), p, str(m or "")) for i, p, m in rows]

def salida():
    db = sqlite3.connect(SALIDA)
    db.execute("create table if not exists sonido (id text primary key, stamp text, at text, segundos real, "
               "huella blob, datos text, error text)")
    db.commit()
    return db

class Oido:
    def __init__(self):
        import essentia
        essentia.log.infoActive = False
        essentia.log.warningActive = False
        import essentia.standard as es
        self.es = es
        self.huella = es.TensorflowPredictEffnetDiscogs(
            graphFilename=f"{MODELOS}/discogs-effnet-bs64-1.pb", output="PartitionedCall:1")
        self.estilos = es.TensorflowPredict2D(
            graphFilename=f"{MODELOS}/genre_discogs400-discogs-effnet-1.pb",
            input="serving_default_model_Placeholder", output="PartitionedCall:0")
        self.nombres_estilos = json.load(open(f"{MODELOS}/genre_discogs400-discogs-effnet-1.json"))["classes"]
        self.cabezas = {}
        for nombre in ("voice_instrumental", "mood_happy", "mood_sad", "mood_relaxed", "mood_aggressive", "mood_party", "danceability"):
            meta = json.load(open(f"{MODELOS}/{nombre}-discogs-effnet-1.json"))
            modelo = es.TensorflowPredict2D(graphFilename=f"{MODELOS}/{nombre}-discogs-effnet-1.pb", output="model/Softmax")
            self.cabezas[nombre] = (modelo, meta["classes"])
        self.ritmo = es.RhythmExtractor2013(method="degara")
        self.a16 = es.Resample(inputSampleRate=44100, outputSampleRate=16000)
        from faster_whisper import WhisperModel
        self.whisper = WhisperModel("tiny", device="cpu", compute_type="int8", download_root=f"{MODELOS}/whisper", cpu_threads=2)

    def escuchar(self, ruta):
        es = self.es
        audio = es.MonoLoader(filename=ruta, sampleRate=44100)()
        sr = 44100
        dur = len(audio) / sr
        if dur < 20:
            raise ValueError(f"muy corta ({dur:.0f} s)")

        # Tres tramos de 30 s (al 25, 50 y 75 %): la huella de toda la canción sin escucharla entera
        trozos = []
        for at in (0.25, 0.5, 0.75):
            ini = int(max(0, at * dur - 15) * sr)
            trozos.append(audio[ini:ini + 30 * sr])
        audio16 = self.a16(np.concatenate(trozos).astype(np.float32))
        frames = self.huella(audio16)
        huella = frames.mean(axis=0)

        estilos = self.estilos(frames).mean(axis=0)
        top = np.argsort(estilos)[::-1][:5]
        datos = {
            "Segundos": round(dur, 1),
            "Estilos": [[self.nombres_estilos[i], round(float(estilos[i]), 3)] for i in top],
        }
        for nombre, (modelo, clases) in self.cabezas.items():
            p = modelo(frames).mean(axis=0)
            datos[nombre] = {c: round(float(v), 3) for c, v in zip(clases, p)}

        voz = datos["voice_instrumental"].get("voice", 0)
        if voz >= 0.5:
            # El idioma: 30 s desde el 40 % (lejos de la intro), sin transcribir nada
            ini = int(0.4 * dur * sr)
            seg = self.a16(audio[ini:ini + 30 * sr].astype(np.float32))
            _, info = self.whisper.transcribe(seg, beam_size=1, vad_filter=False, without_timestamps=True)
            datos["Idioma"] = info.language
            datos["IdiomaSeguridad"] = round(float(info.language_probability), 3)

        datos["Inicio"] = self.pulso(audio[: 60 * sr], 0.0)
        fin = max(0, len(audio) - 60 * sr)
        datos["Final"] = self.pulso(audio[fin:], fin / sr)
        return huella.astype(np.float16), datos

    def pulso(self, audio, desde):
        """Tiempo, compases y el cambio de sección más marcado de un tramo (tiempos absolutos en la canción)."""
        sr = 44100
        if len(audio) < 10 * sr:
            return None
        bpm, beats, confianza, _, _ = self.ritmo(audio.astype(np.float32))
        if len(beats) < 16:
            return {"Bpm": round(float(bpm), 1), "Confianza": round(float(confianza), 2)}
        # Fuerza de cada pulso: los graves de los 120 ms que siguen (el bombo marca el primer tiempo del compás)
        fuerza = []
        for b in beats:
            ini = int(b * sr)
            trozo = audio[ini:ini + int(0.12 * sr)]
            espectro = np.abs(np.fft.rfft(trozo, n=8192)) if len(trozo) else np.zeros(4097)
            fuerza.append(float(espectro[:int(150 / (sr / 8192))].sum()))
        fuerza = np.array(fuerza)
        fase = int(np.argmax([fuerza[k::4].mean() for k in range(4)]))
        compases = beats[fase::4]
        # El cambio de sección: el compás con más diferencia de volumen entre los 4 compases de antes y los 4 de después
        energia = []
        for i in range(len(compases) - 1):
            ini, fin = int(compases[i] * sr), int(compases[i + 1] * sr)
            energia.append(float(np.sqrt(np.mean(audio[ini:fin] ** 2))) if fin > ini else 0.0)
        cambio, mayor = None, 0.0
        for i in range(4, len(energia) - 4):
            antes, despues = np.mean(energia[i - 4:i]), np.mean(energia[i:i + 4])
            salto = abs(np.log((despues + 1e-6) / (antes + 1e-6)))
            if salto > mayor:
                cambio, mayor = float(compases[i]), salto
        return {
            "Bpm": round(float(bpm), 1),
            "Confianza": round(float(confianza), 2),
            "Compases": [round(float(c) + desde, 2) for c in compases],
            "Seccion": round(cambio + desde, 2) if cambio is not None else None,
            "SeccionFuerza": round(mayor, 2),
        }

def analizar(lista, horas=None, mostrar=False):
    db = salida()
    # Una canción que tumbó al programa (Essentia puede caerse sin aviso con un archivo raro) quedó marcada "en curso":
    # se da por fallida y no se vuelve a intentar, para no caer en ella cada día
    db.execute("update sonido set error = 'Se cayó el programa al leerla' where error = 'en curso'")
    db.commit()
    hechas = {i: s for i, s in db.execute("select id, stamp from sonido where error is null or error = 'Se cayó el programa al leerla'")}
    pendientes = [c for c in lista if hechas.get(c[0]) != c[2]]
    print(f"{len(lista)} canciones, {len(lista) - len(pendientes)} ya analizadas, {len(pendientes)} pendientes", flush=True)
    oido = Oido()
    inicio = time.time()
    tiempos = []
    for n, (cid, ruta, stamp) in enumerate(pendientes):
        if horas and time.time() - inicio > horas * 3600:
            print("se acabó el tiempo de hoy", flush=True)
            break
        t = time.time()
        db.execute("insert or replace into sonido values (?,?,?,0,null,null,'en curso')", (cid, stamp, time.strftime("%Y-%m-%dT%H:%M:%S")))
        db.commit()
        try:
            huella, datos = oido.escuchar(ruta)
            db.execute("insert or replace into sonido values (?,?,?,?,?,?,null)",
                       (cid, stamp, time.strftime("%Y-%m-%dT%H:%M:%S"), round(time.time() - t, 2), huella.tobytes(), json.dumps(datos, ensure_ascii=False)))
        except Exception as e:  # una canción rota no detiene las demás
            db.execute("insert or replace into sonido values (?,?,?,?,null,null,?)",
                       (cid, stamp, time.strftime("%Y-%m-%dT%H:%M:%S"), round(time.time() - t, 2), f"{type(e).__name__}: {e}"[:300]))
            if mostrar:
                traceback.print_exc()
        tiempos.append(time.time() - t)
        db.commit()
        if mostrar:
            print(f"{tiempos[-1]:5.1f} s  {os.path.basename(ruta)[:60]}", flush=True)
        elif n % 200 == 0:
            print(f"{time.strftime('%H:%M')} {n}/{len(pendientes)}, {np.mean(tiempos[-200:]):.1f} s por canción", flush=True)
    db.commit()
    if tiempos:
        print(f"media {np.mean(tiempos):.1f} s por canción ({len(tiempos)} canciones)", flush=True)

def exportar():
    db = salida()
    ids, huellas, datos = [], [], {}
    for cid, h, d in db.execute("select id, huella, datos from sonido where error is null and huella is not null"):
        ids.append(cid)
        huellas.append(np.frombuffer(h, dtype=np.float16).astype(np.float32))
        datos[cid] = json.loads(d)
    if not ids:
        print("nada que exportar")
        return
    x = np.stack(huellas)
    media = x.mean(axis=0)
    muestra = x[np.random.default_rng(7).choice(len(x), min(len(x), 20000), replace=False)] - media
    _, s, vt = np.linalg.svd(muestra, full_matrices=False)
    k = min(DIMENSIONES, vt.shape[0])
    explicada = float((s[:k] ** 2).sum() / (s ** 2).sum())
    mapa = (x - media) @ vt[:k].T
    mapa /= np.linalg.norm(mapa, axis=1, keepdims=True) + 1e-9
    # Lo que el servidor necesita, en poco: el mapa en 48 bytes (base64), estilos, voz, idioma, ánimo y los puntos de mezcla
    canciones_ = {}
    for i, cid in enumerate(ids):
        d = datos[cid]
        voz = d["voice_instrumental"].get("voice", 0)
        idioma = d.get("Idioma") if voz >= 0.6 and d.get("IdiomaSeguridad", 0) >= 0.6 else None
        cancion = {
            "M": base64.b64encode(np.clip(np.round(mapa[i] * 127), -127, 127).astype(np.int8).tobytes()).decode(),
            "S": [e[0] for e in d["Estilos"][:3]],
            "V": round(voz, 2),
            "L": idioma,
            "P": round(d["mood_party"].get("party", 0), 2),
            "R": round(d["mood_relaxed"].get("relaxed", 0), 2),
            "H": round(d["mood_happy"].get("happy", 0), 2),
            "D": round(d["mood_sad"].get("sad", 0), 2),
            "A": round(d["mood_aggressive"].get("aggressive", 0), 2),
        }
        dur = d["Segundos"]
        ini, fin = d.get("Inicio") or {}, d.get("Final") or {}
        # Donde entra el cuerpo de la canción: un cambio de sección marcado en los primeros 45 s
        if ini.get("Seccion") and ini.get("SeccionFuerza", 0) >= 0.3 and 4 <= ini["Seccion"] <= 45:
            cancion["I"] = ini["Seccion"]
        # Donde empieza a terminar: un cambio de sección marcado en la última parte (de la mitad a 8 s del final)
        if fin.get("Seccion") and fin.get("SeccionFuerza", 0) >= 0.3 and dur * 0.5 <= fin["Seccion"] <= dur - 8:
            cancion["O"] = fin["Seccion"]
        # La rejilla de compases del final (primer compás y cuánto dura uno), para caer en compás al mezclar
        compases = fin.get("Compases") or []
        pasos = np.diff(compases) if len(compases) >= 4 else np.array([])
        # Solo si los compases son parejos (música en vivo o con cambios de tiempo no tiene una rejilla fija)
        if len(pasos) >= 3 and np.std(pasos) / np.median(pasos) < 0.04:
            cancion["G"] = [compases[0], round(float(np.median(pasos)), 3)]
        canciones_[cid] = cancion
    tmp = "/salida/music-sound.json.tmp"
    with open(tmp, "w") as f:
        json.dump({"Version": 1, "Dims": k, "Explained": round(explicada, 3), "Songs": canciones_}, f, ensure_ascii=False, separators=(",", ":"))
    os.replace(tmp, "/salida/music-sound.json")
    print(f"exportadas {len(ids)} canciones, {k} dimensiones ({explicada:.0%} de la variación), {os.path.getsize('/salida/music-sound.json') // 1024} KB")

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--muestra", type=int)
    ap.add_argument("--horas", type=float)
    ap.add_argument("--exportar", action="store_true")
    a = ap.parse_args()
    if a.exportar:
        exportar()
    elif a.muestra:
        todas = canciones()
        analizar(random.Random(1).sample(todas, a.muestra), mostrar=True)
    else:
        todas = canciones()
        random.Random(3).shuffle(todas)  # de toda la biblioteca a la vez: el mapa sirve desde la primera noche
        analizar(todas, horas=a.horas)
