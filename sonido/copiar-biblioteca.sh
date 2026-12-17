#!/bin/bash
# La lista de canciones de Cosmiral, copiada a una base chica que nadie escribe. El análisis no lee la base de Cosmiral
# directamente: Cosmiral la escribe todo el tiempo (y la optimiza de madrugada) y una lectura a la mitad la ve dañada.
# Uso: copiar-biblioteca.sh <carpeta>
set -e
DESTINO=$1
FUENTE=/home/esli/cosmiral-ssd/data/jellyfin.db
mkdir -p "$DESTINO"
rm -f "$DESTINO/nueva.db"
sqlite3 "$DESTINO/nueva.db" "attach 'file:$FUENTE?mode=ro' as s;
create table BaseItems as select Id, Path, DateModified, Type, IsVirtualItem from s.BaseItems
where Type = 'MediaBrowser.Controller.Entities.Audio.Audio' and Path is not null and IsVirtualItem = 0;"
[ "$(sqlite3 "$DESTINO/nueva.db" 'select count(*) from BaseItems;')" -gt 0 ]
mv "$DESTINO/nueva.db" "$DESTINO/jellyfin.db"
