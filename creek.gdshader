shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D surface : repeat_enable, filter_linear_mipmap;
uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
uniform sampler2D wakes : repeat_disable, filter_linear;
uniform float mirror_margin;
uniform vec3 weather;
uniform vec3 sun;
uniform vec3 sun_color : source_color;
uniform vec3 haze : source_color;
uniform float fog_density;
uniform float clock;
uniform vec2 strike;
uniform vec2 bait;
uniform float disturbance;
uniform float splash_power = 1.0;
uniform vec3 skaters[3];
uniform vec3 rise = vec3(0.0, 0.0, 10.0);
uniform float impact = 10.0;
varying vec3 world;

void vertex() {
	world = VERTEX;
}

float distance_below(vec2 uv, mat4 inv, float water_z) {
	// Compatibility uses OpenGL NDC, including with reverse Z.
	float z = texture(depth_map, uv).r;
	vec4 p = inv * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
	return water_z - p.z / p.w;
}

vec2 rain_ring(vec2 p, float time) {
	vec2 cell = floor(p);
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	seed += dot(seed, seed.yzx + 19.19);
	seed = fract((seed.xxy + seed.yzz) * seed.zyx);
	vec2 offset = fract(p) - 0.3 - 0.4 * seed.xy;
	float age = fract(time + seed.z);
	float phase = length(offset) - age * 0.31;
	return normalize(offset + 0.00001) * sin(phase * 114.0) * exp(-abs(phase) * 26.0) * (1.0 - age);
}

void fragment() {
	vec2 p = world.xz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	float range_m = length(p);
	float gap = max(distance_below(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z), 0.0);
	vec2 noise = texture(surface, p * 0.037).rg - 0.5;
	vec4 stones = texture(wakes, p * 0.015625 + vec2(0.5, 0.625));
	// Along/across the channel. The plume broadens and slows as it enters the lake.
	float bend = smoothstep(-21.0, 2.0, p.x);
	float seam = p.y + 0.18 * max(-23.0, p.x) + bend * 5.1 + noise.x * 1.8 + sin(p.x * 0.56) * 0.58;
	float reach = 1.0 - smoothstep(-1.0, 25.0, p.x);
	float river = reach * (1.0 - smoothstep(2.0, 10.0, seam)) * (1.0 - smoothstep(11.0, 22.0, -seam));
	float shear = reach * (exp(-abs(seam) * 0.83) + 0.59 * exp(-abs(seam + 7.3) * 0.67));
	vec2 velocity = vec2(1.32 + noise.x * 0.58, -0.24 + noise.y * 0.3) + (stones.rg - 0.5) * 2.4;
	velocity *= river;
	// Two overlapping intervals reset the spatially varying flow without snapping or stretching.
	float phase = fract(clock * 0.47 + noise.x * 0.11);
	vec2 drift = vec2(-0.32, 0.058) * clock;
	vec2 q0 = p + drift - velocity * (phase - 0.5) * 2.128;
	vec2 q1 = p + drift - velocity * (fract(phase + 0.5) - 0.5) * 2.128 + vec2(3.4, -1.7);
	float blend = abs(phase * 2.0 - 1.0);
	vec2 scale = vec2(0.146, 0.093);
	float amplitude = inversesqrt(1.0 - 2.0 * blend * (1.0 - blend));
	vec4 rolls = mix(texture(waves, q0 * scale), texture(waves, q1 * scale), blend);
	rolls.rg = (rolls.rg - 0.5) * amplitude + 0.5;
	vec2 wind = texture(waves, p.yx * vec2(0.069, 0.083) + clock * vec2(0.003, -0.028)).gr - 0.5;
	vec2 chop = texture(waves, p * vec2(0.38, 0.27) + clock * vec2(-0.17, 0.039)).rg - 0.5;
	float whitewater = stones.b * 0.86 + stones.a * 1.76;
	vec2 slope = wind * (0.12 + weather.y * 0.14 + noise.y * 0.15);
	slope += (rolls.rg - 0.5) * (river * 0.206 + shear * 0.13 + whitewater * 0.5);
	slope += chop * (0.045 + river * 0.064 + weather.y * 0.06 + whitewater * 0.21);
	float rain = weather.y * (1.0 - smoothstep(6.0, 17.0, range_m));
	float splash = 0.0;
	if (rain > 0.01) {
		vec2 ring = rain_ring(p * 1.54, clock * 0.95) + rain_ring(p.yx * 2.07, clock * 1.31).yx;
		slope += rain * ring * 0.22;
		splash = rain * dot(ring, ring) * 0.26;
	}

	float foam = 0.0;
	if (river > 0.002) {
		vec2 warp = (rolls.rg - 0.5) * 0.083 + noise * 0.18;
		vec2 uv = vec2(0.14, 0.69);
		vec2 streak = mix(texture(surface, q0 * uv + warp, -1.0).rg, texture(surface, q1 * uv + warp, -1.0).rg, blend);
		streak = (streak - 0.5) * amplitude + 0.5;
		float bubbles = texture(surface, p * vec2(1.4, 3.2) + warp * 3.0 + drift * 4.0, -1.4).r;
		float froth = streak.x * 0.72 + streak.y * 0.28 + rolls.b * 0.14 + (bubbles - 0.5) * 0.44;
		float density = river * 0.071 + shear * 0.122 + min(whitewater, 1.0) * 0.237;
		foam = smoothstep(0.791, 1.028, froth + density) * min(0.74, density * 4.0) * (0.38 + bubbles);
		foam += whitewater * (0.065 + 0.31 * rolls.b) * bubbles;
	}

	if (impact < 3.6 || disturbance > 0.0) {
		float power = clamp(splash_power, 0.2, 1.6);
		float age = min(impact, 3.6);
		vec2 delta = p - strike - velocity * age * 0.51;
		float radius = length(delta + slope * (0.16 + age * 0.29));
		float front = (0.15 + 1.67 * age / (1.0 + age * 0.38)) * (0.48 + power * 0.64);
		float ring = radius - front;
		float fade = (1.0 - smoothstep(0.06, 1.14 + power * 1.52, age)) * sqrt(power);
		float ripples = exp(-abs(ring) * (ring > 0.0 ? 16.0 : 3.9)) * sin(ring * 36.0 / (0.53 + power * 0.42));
		slope += normalize(delta + 0.00001) * ripples * fade * 0.26;
		vec2 trail = p - bait + slope * 0.32;
		float d = length(trail);
		float wake = disturbance * exp(-d * 2.67);
		slope += normalize(trail + 0.00001) * wake * sin(d * 32.0 - clock * 9.4) * 0.44;
		float foam_radius = (0.15 + 0.49 * smoothstep(0.0, 0.57, age)) * power;
		float churn = exp(-radius / foam_radius - 1.65 * age) * fade * 2.3 + wake * 0.68;
		vec2 bubbles = texture(surface, delta * 1.16 + slope * 0.58 + clock * 0.068).rg;
		foam += smoothstep(0.47, 0.93, bubbles.x + churn * 0.3) * min(1.0, churn * 2.2) * (bubbles.y + 0.29);
		foam += fade * exp(-abs(ring) * 21.0 - age * 1.74) * smoothstep(0.24, 0.78, bubbles.y);
	}

	if (range_m < 4.7) {
		for (int i = 0; i < 3; i++) {
			vec2 v = p - skaters[i].xy;
			float age = skaters[i].z;
			float ring = length(v) - (0.024 + age * 0.21);
			slope += normalize(v + 0.00001) * (0.098 * sin(ring * 182.0) * exp(-abs(ring) * 34.0) * (1.0 - age));
		}
	}
	if (rise.z < 1.9) {
		vec2 v = p - rise.xy;
		float ring = length(v) - rise.z * 1.11 - 0.11;
		float pulse = exp(-abs(ring) * 9.1 - rise.z * 1.55);
		slope += normalize(v + 0.00001) * (0.37 * pulse * sin(ring * 41.0));
		foam += pulse * rolls.b + exp(-length(v) * 3.6 - rise.z * 2.7) * rolls.a;
	}
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	float angle = clamp(dot(normal, eye), 0.0, 1.0);
	float fresnel = 0.078 + 0.91 * pow(1.0 - angle, 3.71);
	vec2 view_slope = (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.052), min(SCREEN_UV, 1.0 - SCREEN_UV));
	vec2 uv = SCREEN_UV + (view_slope * 0.12 + vec2(0.0, 0.016)) * min(1.0, gap) * edge;
	if (distance_below(uv, INV_PROJECTION_MATRIX, VERTEX.z) < 0.0) { uv = SCREEN_UV; }
	vec3 bottom = texture(scene, uv).rgb;
	vec3 pool = mix(vec3(0.174, 0.228, 0.189), vec3(0.132, 0.255, 0.298), smoothstep(2.0, 16.0, p.x));
	pool *= sun_color * (1.0 - 0.16 * weather.y - 0.21 * weather.z);
	float path = gap * (0.81 + eye.y * 0.36);
	vec3 through = mix(pool, bottom, exp(-path * vec3(0.58, 0.48, 0.58)));
	vec2 mirror = (vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) - 0.5) / mirror_margin + 0.5;
	vec2 distortion = vec2(view_slope.x, -dot(eye.xz, slope)) * vec2(0.32, 0.78);
	vec3 reflected = texture(reflection, mirror + clamp(distortion, vec2(-0.055), vec2(0.055))).rgb;
	vec3 col = mix(through, reflected, fresnel);
	float glint = max(0.0, dot(reflect(-eye, normal), sun));
	vec3 light = sun_color * sun_color;
	col += light * (3.9 * pow(glint, 1120.0) + 0.24 * pow(glint, 90.0)) * (1.0 - weather.y - weather.x);
	vec3 foam_color = vec3(0.84, 0.9, 0.94) * sun_color;
	col = mix(col, foam_color, clamp(foam + splash, 0.0, 1.0));
	// Reflected scenery is already fogged by the mirror camera.
	col = mix(col, haze, (1.0 - fresnel) * (1.0 - exp(-range_m * fog_density)));
	ALBEDO = mix(col, haze, smoothstep(40.0, 221.0, -p.x));
}
