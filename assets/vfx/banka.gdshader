shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Magiczna bańka: sześciokąty naciągnięte na elipsoidę, świecący brzeg, wędrujący refleks. Liczona na siatce pikseli ekranu.
uniform vec2 rozmiar = vec2(120.0, 150.0);
uniform vec3 kolor = vec3(0.55, 0.82, 1.0);
uniform float narasta = 1.0;       // 0..1 pojawianie się od ziemi
uniform float pekanie = 0.0;       // 0..1 rozpad na sześciokąty
uniform float trafienie = 0.0;     // 1 -> 0 po ciosie w tarczę
uniform vec2 skad = vec2(1.0, 0.0);
uniform float tyl = 0.0;           // 1 = tylna ścianka (słabsza, za postacią)
uniform float faza = 0.0;

float los(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 px = floor(UV * rozmiar) + 0.5;
	vec2 p = px / rozmiar * 2.0 - 1.0;
	float r2 = dot(p, p);
	float a = 0.0;
	vec3 k = kolor;
	if (r2 < 1.0) {
		float z = sqrt(1.0 - r2);
		// siatka sześciokątów w układzie kąta na kuli - komórki zagęszczają się ku brzegom
		vec2 s = p / (0.62 + 0.38 * z) * vec2(rozmiar.x, rozmiar.y) / 54.0;
		s.x += tyl * 0.5;
		vec2 g = vec2(1.0, 1.7320508);
		vec2 h1 = mod(s, g) - g * 0.5;
		vec2 h2 = mod(s - g * 0.5, g) - g * 0.5;
		vec2 h = dot(h1, h1) < dot(h2, h2) ? h1 : h2;
		vec2 id = s - h;
		vec2 q = abs(h);
		float brzeg = 0.5 - max(q.x, dot(q, vec2(0.5, 0.8660254)));
		float brz = 1.0 - z;
		float refleks = fract((p.x * 0.7 - p.y) * 0.35 - TIME * 0.45 + faza);
		float los1 = los(floor(id * 7.0 + 0.5));
		float mig = step(0.86, fract(los1 * 9.0 + TIME * 0.7));
		a = 0.04 + brz * brz * 0.40 + mig * 0.16;
		if (brzeg < 0.075) {
			a += 0.26 + brz * 0.45;
		}
		if (refleks > 0.95 || (refleks > 0.90 && refleks < 0.92)) {
			a += 0.30;
			k = mix(k, vec3(1.0), 0.6);
		}
		if (brz > 0.80) {
			a = 0.9;
			k = mix(k, vec3(1.0), 0.45);
		}
		// uderzenie rozchodzi się po osłonie od strony ciosu
		if (trafienie > 0.0) {
			float d = distance(p, skad * 0.75);
			float f = 1.0 - trafienie;
			if (abs(d - f * 1.7) < 0.16) {
				a += trafienie * 0.9;
				k = mix(k, vec3(1.0), 0.75);
			}
			a += trafienie * 0.16;
		}
		float gora = (1.0 - p.y) * 0.5;
		if (gora > narasta) {
			a = 0.0;
		} else if (narasta < 1.0 && gora > narasta - 0.07) {
			a = 0.95;
			k = vec3(1.0);
		}
		if (pekanie > 0.0) {
			float l = los(floor(id * 5.0 + 3.5));
			if (l < pekanie * 1.15) {
				a = 0.0;
			} else {
				a = min(1.0, a * (2.2 - pekanie));
				k = mix(k, vec3(1.0), 0.6 * (1.0 - pekanie));
			}
		}
		a *= mix(1.0, 0.45, tyl);
	}
	a = floor(clamp(a, 0.0, 1.0) * 7.0 + 0.5) / 7.0;
	COLOR = vec4(k * a * 0.85, a * 0.55) * COLOR.a;
}
