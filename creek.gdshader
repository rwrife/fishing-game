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
uniform vec2 kick;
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
	vec2 map_uv = clamp((p + vec2(32.0, 40.0)) / vec2(64.0, 128.0), vec2(0.002), vec2(0.998, 0.498));
	vec4 stones = texture(wakes, map_uv);
	vec4 eddy = texture(wakes, map_uv + vec2(0.0, 0.5));
	// Follow the bank's smooth bend: its derivative is the local channel direction.
	float turn = clamp((-p.x - 21.0) / 47.0, 0.0, 1.0);
	float point = (p.x + 21.0) * 0.13;
	float bar = 2.7 * exp(-point * point);
	float cross_stream = p.y - 34.0 * smoothstep(0.0, 1.0, turn) + bar;
	float upstream = smoothstep(3.0, 27.0, -p.x);
	float seam = cross_stream + 0.18 * max(-23.0, p.x) + smoothstep(-21.0, 2.0, p.x) * 5.1;
	seam += noise.x * 1.8 + sin(p.x * 0.56) * 0.58;
	float reach = 1.0 - smoothstep(-1.0, 25.0, p.x);
	float river = reach * (1.0 - smoothstep(2.0, 10.0, seam)) * (1.0 - smoothstep(11.0, 22.0, -seam));
	float shear = reach * (exp(-abs(seam) * 0.83) + 0.59 * exp(-abs(seam + 7.3) * 0.67));
	float speed = mix(0.82, 3.95, upstream) * (1.0 + noise.x * 0.37);
	float slope_z = -4.34 * turn * (1.0 - turn) + 0.26 * point * bar - 0.18 * (1.0 - upstream);
	vec2 velocity = speed * normalize(vec2(1.0, slope_z + noise.y * 0.15));
	velocity = (velocity + (stones.rg - 0.5) * speed * 2.6) * river;
	float mouth = 1.0 - smoothstep(5.0, 16.0, -p.x);
	// Slow both the background drift and the river in the bounded advection step;
	// scaling the clock directly here would stretch the pattern over time.
	vec2 carry = vec2(0.18, -0.033);
	vec2 transport = (velocity + carry) * (1.0 - 0.34 * mouth) - carry;
	// Two overlapping intervals reset the spatially varying flow without snapping or stretching.
	float phase = fract(clock * 0.47 + noise.x * 0.11);
	vec2 drift = -carry * clock;
	vec2 q0 = p + drift - transport * (phase - 0.5) * 2.128;
	vec2 q1 = p + drift - transport * (fract(phase + 0.5) - 0.5) * 2.128 + vec2(3.4, -1.7);
	float blend = abs(phase * 2.0 - 1.0);
	vec2 scale = vec2(0.146, 0.093);
	float amplitude = inversesqrt(1.0 - 2.0 * blend * (1.0 - blend));
	vec4 rolls = mix(texture(waves, q0 * scale), texture(waves, q1 * scale), blend);
	rolls.rg = (rolls.rg - 0.5) * amplitude + 0.5;
	vec2 wind = texture(waves, p.yx * vec2(0.069, 0.083) + clock * vec2(0.003, -0.028)).gr - 0.5;
	vec2 chop = texture(waves, p * vec2(0.38, 0.27) + clock * vec2(-0.17, 0.039)).rg - 0.5;
	float whitewater = stones.b * 0.86 + stones.a * 1.48;
	vec2 slope = wind * (0.12 + weather.y * 0.14 + noise.y * 0.15);
	slope += chop * (0.045 + weather.y * 0.06);
	vec2 riffle = (rolls.rg - 0.5) * (river * (0.17 + upstream * 0.21) + shear * 0.13 + whitewater * 0.5);
	slope += (riffle + chop * (river * 0.064 + whitewater * 0.21)) * (1.0 - mouth * 0.36);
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
		vec2 uv = vec2(0.104, 0.53);
		vec2 streak = mix(texture(surface, q0 * uv + warp, -1.4).rg, texture(surface, q1 * uv + warp, -1.4).rg, blend);
		streak = (streak - 0.5) * amplitude + 0.5;
		float bubbles = texture(surface, p * vec2(1.4, 3.2) + noise * 0.45 + drift * 4.0, -1.4).r;
		float froth = streak.x * 0.72 + streak.y * 0.28 + rolls.b * 0.14 + (bubbles - 0.5) * 0.44;
		float density = river * (0.083 + upstream * (0.07 + noise.g * 0.107)) + shear * 0.113 + min(whitewater, 1.0) * 0.237;
		foam = smoothstep(0.791, 1.028, froth + density - mouth * 0.033) * min(0.74, density * 4.0) * (0.38 + bubbles);
		foam += whitewater * (0.065 + 0.31 * rolls.b) * bubbles;
		foam *= 1.0 - mouth * 0.046;
		foam *= 1.0 - smoothstep(0.6, 10.0, p.x + noise.r * 3.6) * (0.66 + 0.28 * bubbles);
		if (eddy.a > 0.01) {
			// Backtrace in each vortex's own frame; differential rotation winds the foam inward.
			vec2 local = eddy.rg * 2.0 - 1.0 + (rolls.rg - 0.5) * 0.076 + noise * 0.15;
			float radius = length(local);
			float spin = sign(eddy.b - 0.5);
			float pulse = sin(clock * 1.31 + dot(p, vec2(0.73, 1.67)));
			float angle = spin * (clock * 1.52 + pulse * 0.38 + radius * (5.2 + 0.42 * spin));
			vec2 cs = vec2(cos(angle), sin(angle));
			vec2 curl = mat2(cs, vec2(-cs.y, cs.x)) * local;
			vec2 foam_uv = curl * vec2(0.085, 0.29) + wind * 0.032 + vec2(spin, clock * 0.027);
			vec2 whorl = texture(surface, foam_uv, -0.65).rg;
			float strand = smoothstep(0.49, 0.75, whorl.r + 0.27 * (whorl.g - 0.5) + (bubbles - 0.5) * 0.3);
			foam = mix(foam, strand * (0.36 + bubbles * 0.66), eddy.a * (0.76 + 0.22 * pulse));
			slope = mix(slope, wind * 0.23 + vec2(local.y, -local.x) * spin * (whorl.g - 0.38) * 0.7, eddy.a * 0.77);
		}
	}

	if (impact < 3.6 || disturbance > 0.0) {
		float power = clamp(splash_power, 0.2, 1.6);
		float age = min(impact, 3.6);
		vec2 delta = p - strike - velocity * age * 0.71 * (1.0 - 0.34 * mouth);
		vec2 wash = texture(surface, (delta + strike * 0.32) * 0.74 + slope * 0.21).rg - 0.5;
		vec2 broken = delta + (slope + wash * 0.23) * (0.16 + age * 0.29);
		float wake_bias = dot(normalize(broken + 0.00001), kick);
		float radius = length(broken) * (1.0 - 0.15 * wake_bias);
		float front = (0.15 + 1.67 * age / (1.0 + age * 0.38)) * (0.48 + power * 0.64);
		float ring = radius - front;
		float fade = (1.0 - smoothstep(0.06, 1.14 + power * 1.52, age)) * sqrt(power);
		float ripples = exp(-abs(ring) * (ring > 0.0 ? 16.0 : 3.9)) * sin(ring * 36.0 / (0.53 + power * 0.42));
		slope += normalize(delta + 0.00001) * ripples * fade * 0.26;
		vec2 trail = p - bait + slope * 0.32 + wash * 0.073;
		float d = length(trail - velocity * 0.09) * (1.0 + 0.18 * wash.y);
		float wake = disturbance * exp(-d * 2.67);
		slope += normalize(trail + 0.00001) * wake * sin(d * 32.0 - clock * 9.4) * 0.44;
		float foam_radius = (0.17 + 0.39 * smoothstep(0.0, 0.57, age)) * power;
		vec2 churn_offset = (broken - kick * min(age, 0.46) * 0.31 + wash * (0.16 + 0.32 * age)) * vec2(0.83, 1.34);
		float churn = exp(-length(churn_offset) / foam_radius - 1.88 * age) * fade * (1.8 + wash.y) + wake * 0.64;
		vec2 bubbles = texture(surface, delta * 1.16 + slope * 0.58 + clock * 0.068).rg;
		foam += smoothstep(0.47, 0.93, bubbles.x + churn * 0.3) * min(1.0, churn * 2.2) * (bubbles.y + 0.29);
		foam += fade * exp(-abs(ring) * 18.0 - age * 1.9) * smoothstep(0.27, 0.82, bubbles.y + wash.x * 0.42);
		foam += max(0.0, wake_bias) * fade * exp(-abs(ring) * 16.0 - age * 2.1) * bubbles.y;
		foam += (1.0 - smoothstep(0.42, 0.82, power)) * (1.0 - smoothstep(0.03, 0.33, age))
			* smoothstep(0.38, 0.75, bubbles.r) * exp(-radius * 4.5);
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
	// Shorten the reflected ray where water meets rock, bark or gravel.
	float contact = smoothstep(0.01, 0.48, gap);
	vec2 offset = distortion / sqrt(1.0 + 335.0 * distortion * distortion);
	vec3 reflected = texture(reflection, mirror + offset * contact).rgb;
	vec3 col = mix(through, reflected, fresnel * (0.34 + contact * 0.66));
	col *= 0.81 + 0.19 * smoothstep(0.0, 0.17, gap);
	float glint = max(0.0, dot(reflect(-eye, normal), sun));
	vec3 light = sun_color * sun_color;
	col += light * (3.9 * pow(glint, 1120.0) + 0.24 * pow(glint, 90.0)) * (1.0 - weather.y - weather.x);
	vec3 foam_color = vec3(0.84, 0.9, 0.94) * sun_color;
	col = mix(col, foam_color, clamp(foam + splash, 0.0, 1.0));
	// Reflected scenery is already fogged by the mirror camera.
	col = mix(col, haze, (1.0 - fresnel) * (1.0 - exp(-range_m * fog_density)));
	ALBEDO = mix(col, haze, smoothstep(40.0, 221.0, -p.x));
}
