shader_type canvas_item;
// Sprite postaci: błysk trafienia, „tonięcie” poległego i magia nałożona na sylwetkę.
// Cała magia liczona jest na siatce pikseli rysunku i w kilku progach jasności, bez płynnych przejść - żeby
// wyglądała jak dorysowane klatki, a nie jak filtr. Szum (assets/vfx/szum.png): R języki, G drobny, B komórki.

uniform float sila = 0.0;                 // błysk trafienia
uniform vec3 barwa = vec3(1.0);
uniform float ziemia = 100000.0;          // linia ziemi w świecie (tonące ciało)

uniform sampler2D szum : repeat_enable, filter_nearest;
uniform vec2 stopy = vec2(0.0);           // punkt stóp w pikselach rysunku
uniform float wys = 100.0;                // wysokość postaci
uniform float faza = 0.0;                 // przesunięcie, żeby dwie postacie nie płonęły identycznie
uniform float odbicie = 1.0;              // -1, gdy rysunek jest odbity w poziomie
uniform float margines = 0.0;             // o ile pikseli powiększyć prostokąt, żeby płomień wyszedł poza klatkę

// dwie nałożone magie naraz: 1 ogień, 2 trucizna, 3 mróz, 4 furia, 5 klątwa, 6 porażenie, 7 osłona
uniform int a_typ = 0;
uniform vec4 a_kol = vec4(0.0);           // rgb + siła
uniform int b_typ = 0;
uniform vec4 b_kol = vec4(0.0);
uniform vec4 obrys = vec4(0.0);           // świecący kontur: rgb + siła
uniform vec4 puls = vec4(0.0);            // krótkie zabarwienie całej sylwetki (migotanie)
uniform vec4 fala_kol = vec4(0.0);        // fala światła idąca od stóp do głowy
uniform float fala = -1.0;                // położenie fali: 0 stopy, 1 głowa

varying float wy;

void vertex() {
	vec2 k = UV * 2.0 - 1.0;
	VERTEX += vec2(k.x * odbicie, k.y) * margines;
	UV += k * margines * TEXTURE_PIXEL_SIZE;
	wy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

// krycie rysunku w podanym pikselu (0 poza klatką); makro, bo TEXTURE nie wolno przekazywać do funkcji
float w_ramce(vec2 u) {
	return u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0 ? 0.0 : 1.0;
}
#define KRYJE(q) (texture(TEXTURE, ((q) + 0.5) * ps).a * w_ramce(((q) + 0.5) * ps))

vec3 rampa(vec3 kol, float st) {          // 0 ciemny brzeg, 1 barwa, 2 jasna, 3 prawie biała
	if (st < 0.5) return kol * vec3(0.62, 0.42, 0.45);
	if (st < 1.5) return kol;
	if (st < 2.5) return mix(kol, vec3(1.0, 0.95, 0.6), 0.5) * 1.1;
	return mix(kol, vec3(1.0, 1.0, 0.82), 0.68);
}

// zwraca: x = stopień jasności, y = krycie
vec2 magia(int typ, vec2 px, float h, float t) {
	vec2 s = floor(px) + vec2(faza * 64.0, 0.0);
	if (typ == 1) {                       // ogień: języki lecą w górę, najgorętsze przy ziemi
		float n = texture(szum, (s + vec2(0.0, floor(t * 62.0))) / 64.0).r;
		float m = texture(szum, (s * vec2(1.0, 0.8) + vec2(17.0, floor(t * 96.0))) / 64.0).g;
		float v = n * 0.62 + m * 0.38 + (0.55 - h) * 0.42;
		if (v > 0.90) return vec2(3.0, 0.9);
		if (v > 0.70) return vec2(2.0, 0.80);
		if (v > 0.52) return vec2(1.0, 0.70);
		if (v > 0.40) return vec2(0.0, 0.42);
		return vec2(1.0, 0.20);
	}
	if (typ == 2) {                       // trucizna: bąble wędrują w górę, zacieki spływają
		float b = texture(szum, (s + vec2(floor(sin(t * 2.0) * 3.0), floor(t * 16.0))) / 64.0).b;
		float z = texture(szum, (s * vec2(1.0, 0.35) - vec2(0.0, floor(t * 9.0))) / 64.0).r;
		if (b > 0.80) return vec2(2.0, 0.72);
		if (b < 0.09) return vec2(1.0, 0.70);
		if (z > 0.66) return vec2(0.0, 0.60);
		return vec2(1.0, 0.26 + 0.10 * step(0.0, sin(t * 7.0)));
	}
	if (typ == 3) {                       // mróz: szron rośnie od stóp, iskrzy
		float b = texture(szum, s / 64.0).b;
		float g = texture(szum, s / 64.0).g;
		float granica = 0.62 + (g - 0.5) * 0.35;
		float iskra = step(0.93, texture(szum, (s + vec2(floor(t * 7.0) * 23.0, floor(t * 7.0) * 11.0)) / 64.0).g);
		if (h > granica) return vec2(1.0, 0.22);
		if (iskra > 0.5) return vec2(3.0, 0.95);
		if (b < 0.12) return vec2(3.0, 0.72);
		if (b > 0.62) return vec2(2.0, 0.55);
		return vec2(1.0, 0.52);
	}
	if (typ == 4) {                       // furia: fale żaru biegną w górę po całej sylwetce
		float n = texture(szum, (s + vec2(0.0, floor(t * 40.0))) / 64.0).r;
		float f = fract(h * 1.4 - t * 1.5 + n * 0.35);
		if (f > 0.90) return vec2(3.0, 0.80);
		if (f > 0.78) return vec2(2.0, 0.62);
		if (f > 0.55) return vec2(1.0, 0.42);
		return vec2(0.0, 0.16);
	}
	if (typ == 5) {                       // klątwa: ciemny dym spływa po postaci, pulsują żyły
		float n = texture(szum, (s * vec2(0.8, 0.6) - vec2(floor(sin(t + h * 5.0) * 5.0), floor(t * 22.0))) / 64.0).r;
		float b = texture(szum, (s + vec2(5.0, 0.0)) / 64.0).b;
		if (b < 0.07 && fract(t * 1.3 + h) < 0.6) return vec2(2.0, 0.80);
		if (n > 0.70) return vec2(1.0, 0.62);
		if (n > 0.45) return vec2(0.0, 0.62);
		return vec2(0.0, 0.30);
	}
	if (typ == 6) {                       // porażenie: poszarpane nitki prądu przeskakują po sylwetce
		float k = floor(t * 14.0);
		float n = texture(szum, (s + vec2(k * 29.0, k * 13.0)) / 64.0).r;
		float w = abs(n - 0.5);
		if (w < 0.045) return vec2(3.0, 0.95);
		if (w < 0.110) return vec2(1.0, 0.75);
		return vec2(1.0, mod(k, 3.0) < 1.0 ? 0.30 : 0.08);
	}
	// 7 osłona: skośny refleks przesuwa się po postaci
	float f = fract((s.x + s.y) / 90.0 - t * 0.8);
	if (f > 0.93) return vec2(3.0, 0.75);
	if (f > 0.84) return vec2(2.0, 0.45);
	return vec2(1.0, 0.16);
}

void fragment() {
	if (wy > ziemia) {
		discard;
	}
	vec2 ps = TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV / ps);
	bool srodek = UV.x >= 0.0 && UV.y >= 0.0 && UV.x <= 1.0 && UV.y <= 1.0;
	vec4 c = srodek ? texture(TEXTURE, UV) : vec4(0.0);
	float h = (stopy.y - px.y) / wys;
	float t = TIME + faza * 7.0;
	vec3 k = c.rgb;
	float al = c.a;
	if (margines > 0.0) {
		if (c.a > 0.5) {
			// jaśniejsze miejsca rysunku przebijają spod magii - sylwetka zostaje czytelna
			float jasn = dot(c.rgb, vec3(0.3, 0.55, 0.15));
			if (a_typ > 0) {
				vec2 m = magia(a_typ, px, h, t);
				k = mix(k, rampa(a_kol.rgb, m.x) * max(0.62 + 0.75 * jasn, 0.5 + 0.2 * m.x), m.y * a_kol.a);
			}
			if (b_typ > 0) {
				vec2 m = magia(b_typ, px, h, t + 3.7);
				k = mix(k, rampa(b_kol.rgb, m.x) * max(0.62 + 0.75 * jasn, 0.5 + 0.2 * m.x), m.y * b_kol.a);
			}
			if (fala > -0.5) {
				float d = floor((h - fala) * wys * 0.25);
				float s = d > 0.5 ? 0.0 : (d > -1.5 ? 1.0 : (d > -4.5 ? 0.6 : (d > -9.5 ? 0.25 : 0.0)));
				k = mix(k, d > -1.5 ? vec3(1.0) : fala_kol.rgb, s * fala_kol.a);
			}
			k = mix(k, puls.rgb, puls.a);
		} else {
			// poza sylwetką: płomienie odrywające się od konturu w górę albo świecący obrys
			bool ogien = a_typ == 1 || b_typ == 1;
			bool dym = a_typ == 4 || a_typ == 5 || b_typ == 4 || b_typ == 5;
			if (ogien || dym) {
				vec3 kol = (a_typ == 1 || (!ogien && a_typ >= 4 && a_typ <= 5)) ? a_kol.rgb : b_kol.rgb;
				vec2 s = px + vec2(faza * 64.0, 0.0);
				float n = texture(szum, (s + vec2(0.0, floor(t * 62.0))) / 64.0).r;
				float m = texture(szum, (s + vec2(17.0, floor(t * 96.0))) / 64.0).g;
				float zasieg = ogien ? 5.0 : 3.5;
				for (int i = 1; i <= 4; i++) {
					float d = float(i) * zasieg;
					vec2 q = px + vec2(floor((m - 0.5) * 5.0), d);
					if (KRYJE(q) > 0.5 && n > 0.30 + float(i) * 0.12) {
						k = rampa(kol, ogien ? 2.3 - float(i) * 0.55 : 1.4 - float(i) * 0.4);
						al = (ogien ? 0.95 : 0.70) - float(i) * 0.10;
						break;
					}
				}
			}
			if (al < 0.01 && obrys.a > 0.0) {
				float o1 = max(max(KRYJE(px + vec2(1.0, 0.0)), KRYJE(px - vec2(1.0, 0.0))),
					max(KRYJE(px + vec2(0.0, 1.0)), KRYJE(px - vec2(0.0, 1.0))));
				if (o1 > 0.5) {
					k = mix(obrys.rgb, vec3(1.0), 0.35);
					al = obrys.a;
				} else {
					float o2 = max(max(KRYJE(px + vec2(2.0, 0.0)), KRYJE(px - vec2(2.0, 0.0))),
						max(KRYJE(px + vec2(0.0, 2.0)), KRYJE(px - vec2(0.0, 2.0))));
					if (o2 > 0.5) {
						k = obrys.rgb;
						al = obrys.a * 0.5;
					}
				}
			}
		}
	}
	k = mix(k, barwa, sila * step(0.5, c.a));
	float mokro = clamp(1.0 - (ziemia - wy) / 7.0, 0.0, 1.0);
	k = mix(k, vec3(0.32, 0.02, 0.03), mokro * 0.75);
	COLOR = vec4(k, al);
}
