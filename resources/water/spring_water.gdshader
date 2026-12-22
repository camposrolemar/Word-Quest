shader_type spatial;
// Crystal-clear spring water for Libuacan Cold Spring.
//
// One thin transparent sheet drawn over an opaque, painted bed. There is no screen texture, no
// depth texture, no refraction, no reflection probe and no second transparent layer: the whole
// effect is crossing sine waves, a depth colour ramp and a fresnel sky tint. That keeps it
// inside the GL Compatibility renderer and costs one blended draw, which matters on Android.
//
// Two modes share this shader:
//   * `use_uv_depth = 0` (default, also used by the 2D menu backdrop): radial ramp from
//     `length(VERTEX.xz) / pool_radius`, as the round menu vignette expects.
//   * `use_uv_depth = 1` (the production irregular basin and stream): the mesh carries
//     UV.x = depth parameter (0 deep .. 1 shallow) and UV.y = shoreline proximity (0 centre ..
//     1 waterline), so an irregular shoreline and a narrow stream both get the right ramp and
//     no foam line ever cuts across the middle of the stream.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform vec3 deep_color : source_color = vec3(0.004, 0.045, 0.085);
uniform vec3 mid_color : source_color = vec3(0.012, 0.240, 0.290);
uniform vec3 shallow_color : source_color = vec3(0.180, 0.580, 0.500);
uniform vec3 sky_color : source_color = vec3(0.420, 0.620, 0.760);
uniform vec3 foam_color : source_color = vec3(0.780, 0.900, 0.880);
uniform float pool_radius = 4.0;
uniform float use_uv_depth = 0.0;
uniform float wave_height = 0.010;
uniform float normal_strength = 0.80;
uniform float alpha_shallow = 0.26;
uniform float alpha_deep = 0.64;

varying float depth_t;
varying float shore_t;
varying vec2 local_xz;
varying vec3 world_pos;

void vertex() {
	local_xz = VERTEX.xz;
	float radial = clamp(length(VERTEX.xz) / pool_radius, 0.0, 1.0);
	if (use_uv_depth > 0.5) {
		depth_t = clamp(UV.x, 0.0, 1.0);
		shore_t = clamp(UV.y, 0.0, 1.0);
	} else {
		depth_t = radial;
		shore_t = smoothstep(0.88, 1.0, radial);
	}
	// The displacement fades to nothing at the shoreline, so the sheet cannot lift off the bed
	// edge or cut into the rim stones.
	float rim = 1.0 - smoothstep(0.86, 1.0, shore_t);
	float wave = sin(VERTEX.x * 2.05 + TIME * 1.15)
		+ sin(VERTEX.z * 2.65 - TIME * 0.95)
		+ sin((VERTEX.x + VERTEX.z) * 1.35 + TIME * 1.70);
	VERTEX.y += wave * wave_height * rim;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = depth_t;

	// Depth ramp: deep blue-green over the source, turquoise through the body, clearer green on
	// the beach. In UV mode the shallow stop lands at the shoreline rather than a fixed radius.
	vec3 water = mix(deep_color, mid_color, smoothstep(0.0, 0.58, r));
	water = mix(water, shallow_color, smoothstep(0.72, 0.98, r));

	// Three low-frequency trains plus a finer chop. The derivatives are analytic, so the normal
	// costs a handful of cosines and no texture sample.
	float t = TIME;
	float dx = cos(world_pos.x * 2.05 + t * 1.15) * 2.05
		+ cos((world_pos.x + world_pos.z) * 1.35 + t * 1.70) * 1.35
		+ cos(world_pos.x * 2.90 + t * 2.30) * 1.45
		+ cos(world_pos.z * 3.70 - t * 1.90) * 0.74;
	float dz = cos(world_pos.z * 2.65 - t * 0.95) * 2.65
		+ cos((world_pos.x + world_pos.z) * 1.35 + t * 1.70) * 1.35
		+ cos(world_pos.z * 3.70 - t * 1.90) * 1.85
		+ cos(world_pos.x * 2.90 + t * 2.30) * 0.58;
	vec3 n_world = normalize(vec3(-dx * normal_strength * 0.05, 1.0, -dz * normal_strength * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Very faint brightness drift only; large bright patches read as cloud shadows on the
	// surface, so the movement stays in the normals and the shoreline waves instead.
	float carry = sin(world_pos.x * 1.90 + t * 0.90) * sin(world_pos.z * 2.30 - t * 0.70);
	water *= 0.985 + 0.015 * carry;

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	// Sky tint only grows at grazing angles. It is deliberately a medium blue rather than the
	// pale horizon colour: a full sky value here turns the whole sheet into white milk.
	ALBEDO = mix(water, sky_color, fresnel * 0.30);

	// Thin water at the edge is clearer; deep water is denser. Fresnel adds opacity at grazing.
	ALPHA = mix(alpha_shallow, alpha_deep, smoothstep(0.10, 0.78, r));
	ALPHA = mix(ALPHA, 0.92, fresnel * 0.18);

	// A narrow, soft foam line where the sheet meets the bed. In UV mode the shoreline
	// proximity drives it; the radial mode keeps its wobbling radius so the menu vignette is
	// unchanged.
	float edge = 0.0;
	if (use_uv_depth > 0.5) {
		edge = smoothstep(0.80, 0.94, shore_t) * (1.0 - smoothstep(0.97, 1.0, shore_t));
	} else {
		float angle = atan(local_xz.y, local_xz.x);
		float broken_r = r * (1.0 + 0.030 * sin(angle * 7.0) + 0.016 * sin(angle * 11.0));
		edge = smoothstep(0.915, 0.985, broken_r) * (1.0 - smoothstep(0.985, 1.0, broken_r));
	}
	ALBEDO = mix(ALBEDO, foam_color, edge * 0.10);
	ALPHA = mix(ALPHA, 0.66, edge * 0.35);

	// A trace of scattered light keeps the turquoise from going murky under the alpha blend.
	EMISSION = water * 0.03;

	// A low specular is important here: on a flat horizontal sheet the sky's radiance otherwise
	// mirrors across the whole pool and rinses the colour out. The fresnel tint above is what sells
	// the reflection instead.
	ROUGHNESS = 0.11;
	SPECULAR = 0.24;
	METALLIC = 0.0;
}
