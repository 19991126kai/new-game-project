shader_type canvas_item;
// ワープで現れるときの、ホログラムが下から組み上がるような見た目。
// progress が 0 で何も見えず、1 で元の絵と同じになる。絵は横にだけコマを並べたもの（vframes = 1）を前提にしている。

// 下から見えている割合（0〜1）
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// 組み上がっていく境目の光と、組み上がりの途中でかける色
uniform vec4 glow_color : source_color = vec4(0.3, 0.95, 1.0, 1.0);
// 境目の光の太さ（絵の高さに対する割合）
uniform float edge_width = 0.05;
// 走査線の本数（絵の高さあたり）
uniform float scanline_count = 48.0;
// 走査線のちらつきを毎回変えるための値。スクリプトから少しずつ変える
uniform float seed = 0.0;

float random(float x) {
	return fract(sin(x * 12.9898 + seed * 78.233) * 43758.5453);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float height = 1.0 - UV.y;
	float cut = progress * (1.0 + edge_width);
	float shown = step(height, cut);
	float edge = smoothstep(cut - edge_width, cut, height) * shown;
	float unfinished = 1.0 - progress;

	// 組み上がるまでは、走査線の帯がところどころ抜けて、ちらつく
	float band = floor(UV.y * scanline_count);
	float flicker = step(0.35 * unfinished, random(band));
	float scanline = 1.0 - 0.3 * unfinished * step(0.5, fract(UV.y * scanline_count));

	vec3 tinted = mix(base.rgb, glow_color.rgb, 0.65 * unfinished) * scanline;
	vec3 rgb = mix(tinted, glow_color.rgb * 1.8, edge);
	COLOR = vec4(rgb, base.a * shown * flicker);
}
