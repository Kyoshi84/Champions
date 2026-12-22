#!/bin/sh
# Zapisuje wersja.json dla budowanej gry: numer z najnowszego tagu vX.Y.Z (albo z pliku VERSION), skrócony hash
# commita i datę budowy. Wywoływane w CI przed eksportem, więc menu pokazuje dokładnie ten build, który powstał.
# Uruchomienie lokalne: sh tools/wersja.sh
set -e
cd "$(dirname "$0")/.."
WERSJA="$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)"
if [ -z "$WERSJA" ]; then
  WERSJA="v$(tr -d ' \r\n' < VERSION)"
fi
SHA="${GITHUB_SHA:-$(git rev-parse HEAD 2>/dev/null || echo dev)}"
SHA="$(printf '%s' "$SHA" | cut -c1-7)"
DATA="$(date -u +%Y-%m-%d)"
printf '{"wersja": "%s", "build": "%s", "data": "%s"}\n' "$WERSJA" "$SHA" "$DATA" > wersja.json
# numer wersji także w eksporcie Androida (version/name), bez ręcznego wpisywania
NUMER="$(printf '%s' "$WERSJA" | sed 's/^v//')"
sed -i "s/^version\/name=\".*\"/version\/name=\"$NUMER\"/" export_presets.cfg
cat wersja.json
