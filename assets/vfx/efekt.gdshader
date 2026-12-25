shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Wspólny materiał wszystkich klatek efektów. Jeden materiał = jedno grupowanie rysowania, a barwa i sposób
// mieszania jadą w kolorze wierzchołka: rgb = barwa, a = krycie + 2 (świecenie) + 4 (barwienie rysunku).

varying vec4 v;

void vertex() {
	v = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float kod = v.a;
	bool barwi = kod >= 3.5;
	if (barwi) {
		kod -= 4.0;
	}
	bool swieci = kod >= 1.5;
	if (swieci) {
		kod -= 2.0;
	}
	float a = clamp(kod, 0.0, 1.0) * c.a;
	vec3 k = c.rgb;
	if (barwi) {          // jasność rysunku -> rampa z barwy: ciemny brzeg, barwa, prawie biały rdzeń
		float l = dot(c.rgb, vec3(0.32, 0.50, 0.18));
		k = l < 0.5 ? mix(v.rgb * 0.22, v.rgb, l / 0.5) : mix(v.rgb, mix(v.rgb, vec3(1.0), 0.88), (l - 0.5) / 0.5);
	} else {
		k *= v.rgb;
	}
	COLOR = vec4(k * a, swieci ? a * 0.18 : a);
}
