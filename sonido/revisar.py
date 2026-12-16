"""Muestra lo que el análisis dijo de las canciones ya escuchadas, con su nombre y artista."""
import json, sqlite3, sys

db = sqlite3.connect("/home/esli/docker/cosmiral-sonido/salida/sonido.sqlite")
cosm = sqlite3.connect("file:/home/esli/cosmiral-ssd/data/jellyfin.db?mode=ro&immutable=1", uri=True)
print("errores:", db.execute("select count(*) from sonido where error is not null").fetchone()[0])
for row in db.execute("select id, error from sonido where error is not null limit 5"):
    print("  ", row)
limite = int(sys.argv[1]) if len(sys.argv) > 1 else 30
for cid, d in db.execute("select id, datos from sonido where error is null limit ?", (limite,)):
    guid = "-".join([cid[0:8], cid[8:12], cid[12:16], cid[16:20], cid[20:]])
    item = cosm.execute("select Name, Artists from BaseItems where lower(Id)=?", (guid,)).fetchone()
    nombre, artista = (item[0] or "", item[1] or "") if item else (cid, "")
    d = json.loads(d)
    voz = d["voice_instrumental"].get("voice", 0)
    ini, fin = d.get("Inicio") or {}, d.get("Final") or {}
    estilos = ", ".join(e[0].split("---")[-1] for e in d["Estilos"][:2])
    party = d["mood_party"].get("party", 0)
    relax = d["mood_relaxed"].get("relaxed", 0)
    print(f"{nombre[:26]:26} | {artista[:16]:16} | {estilos[:34]:34} | voz {voz:.2f} {d.get('Idioma', '-'):2} "
          f"| fiesta {party:.2f} calma {relax:.2f} | bpm {ini.get('Bpm')}/{fin.get('Bpm')} | sección {ini.get('Seccion')} / {fin.get('Seccion')} de {d['Segundos']}")
