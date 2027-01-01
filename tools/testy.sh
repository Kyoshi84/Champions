#!/bin/sh
# Testy GUT tak, jak sprawdza je CI: porażka także przy SCRIPT ERROR (GUT potrafi mimo niego zaliczyć test).
# Użycie (po imporcie projektu): sh tools/testy.sh    inny silnik: GODOT=/sciezka/godot sh tools/testy.sh
log=$(mktemp)
"${GODOT:-godot}" --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json >"$log" 2>&1
kod=$?
cat "$log"
if [ "$kod" -eq 0 ] && grep -q "SCRIPT ERROR" "$log"; then
	echo "TESTY: w logu jest SCRIPT ERROR"
	kod=1
fi
if [ "$kod" -eq 0 ] && ! grep -q "All tests passed" "$log"; then
	echo "TESTY: brak potwierdzenia, że testy przeszły"
	kod=1
fi
rm -f "$log"
exit "$kod"
