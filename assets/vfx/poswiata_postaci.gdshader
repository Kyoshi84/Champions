shader_type canvas_item;
// Złota obwódka sylwetki (karczma: postać pod kursorem albo wybrana). Rysuje tylko piksele tuż poza rysunkiem.
uniform vec4 kolor : source_color = vec4(1.0, 0.82, 0.36, 1.0);

varying float krycie;           // COLOR we fragmencie zawiera już alfę tekstury, więc krycie węzła bierzemy z wierzchołka

void vertex() {
	krycie = COLOR.a;
}

void fragment() {
	float a = texture(TEXTURE, UV).a;
	float blisko = 0.0;
	float dalej = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float n = texture(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE).a;
			dalej = max(dalej, n);
			if (abs(x) <= 1 && abs(y) <= 1) blisko = max(blisko, n);
		}
	}
	float s = max(step(0.5, blisko), step(0.5, dalej) * 0.35) * (1.0 - step(0.5, a));
	COLOR = vec4(kolor.rgb, s * kolor.a * krycie);
}
