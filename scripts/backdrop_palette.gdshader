shader_type canvas_item;
render_mode unshaded;

// Keep the values in sync with UI.BackdropGrade.
const int VOID_GATE = 1;
const int FOREST = 2;
uniform int scene_grade = 0;

void fragment() {
	vec4 art = COLOR;
	float luminance = dot(art.rgb, vec3(0.299, 0.587, 0.114));
	vec3 palette = mix(vec3(luminance), art.rgb, 1.16);
	float shade = 1.0 - smoothstep(0.08, 0.53, luminance);
	float sunlight = smoothstep(0.39, 0.88, luminance);
	float foliage = smoothstep(0.035, 0.23, art.g - art.b) * smoothstep(-0.17, 0.015, art.g - art.r);
	palette += shade * vec3(-0.021, 0.001, 0.058);
	palette += sunlight * vec3(0.047, 0.025, -0.016);
	palette += foliage * vec3(-0.077, 0.044, -0.012);

	if (scene_grade == VOID_GATE) {
		float neutral = dot(palette, vec3(0.2126, 0.7152, 0.0722));
		// Match the arena as it widens from the stairs toward the camera.
		float floor_width = mix(0.29, 0.49, smoothstep(0.415, 0.64, UV.y));
		float floor_mask = smoothstep(0.41, 0.49, UV.y)
			* (1.0 - smoothstep(floor_width - 0.06, floor_width, abs(UV.x - 0.5)));
		vec3 stone = mix(vec3(neutral), palette, 0.73) * 0.79 + vec3(0.089, 0.091, 0.102);
		palette = mix(palette, stone, floor_mask);

		vec2 gate = (UV - vec2(0.5, 0.207)) / vec2(0.218, 0.261);
		float gate_mask = 1.0 - smoothstep(0.76, 1.03, length(gate));
		float peak = max(palette.r, palette.b);
		float flare = smoothstep(0.43, 0.91, peak) * smoothstep(0.12, 0.40, peak - palette.g);
		vec3 restrained = mix(palette, vec3(neutral), 0.17) * vec3(0.84, 0.93, 0.91);
		palette = mix(palette, restrained, gate_mask * flare);
	} else if (scene_grade == FOREST) {
		// Grade the playable meadow below the arch and feather into the trees.
		float ground = smoothstep(0.305, 0.388, UV.y)
			* (1.0 - smoothstep(0.30, 0.46, abs(UV.x - 0.5)));
		float grass = smoothstep(0.02, 0.15, palette.g - palette.b)
			* smoothstep(-0.14, -0.015, palette.g - palette.r);
		float neutral = dot(palette, vec3(0.2126, 0.7152, 0.0722));
		float bright = smoothstep(0.50, 0.86, neutral);
		vec3 turf = mix(vec3(neutral), palette, 0.84) * (1.0 - 0.145 * bright) + vec3(-0.009, 0.005, 0.010);
		palette = mix(palette, turf, ground * mix(0.42, 1.0, grass));
	}
	COLOR = vec4(clamp(palette, 0.0, 1.0), art.a);
}
