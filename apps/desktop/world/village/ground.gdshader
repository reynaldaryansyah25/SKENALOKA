shader_type spatial;
uniform sampler2D gravel : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sod : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sod_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D sod_rough : filter_linear_mipmap, repeat_enable;

// Segmen dan lebar jalan dikirim langsung dari graf di roads.gd.
uniform vec4 lanes[10];
uniform float half_widths[10];
uniform vec4 grass : source_color = vec4(0.43, 0.53, 0.28, 1.0);
uniform vec4 earth : source_color = vec4(0.70, 0.58, 0.43, 1.0);
varying vec2 ground_position;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float distance_to_road = 1000.0;
	float rut = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 segment = lanes[i].zw - lanes[i].xy;
		vec2 offset = ground_position - lanes[i].xy;
		float t = clamp(dot(offset, segment) / max(dot(segment, segment), 0.001), 0.0, 1.0);
		float d = length(offset - t * segment);
		distance_to_road = min(distance_to_road, d - half_widths[i]);
		rut = max(rut, 1.0 - smoothstep(0.05, 0.32, abs(d - half_widths[i] * 0.52)));
	}
	// Continue the village lane past the limit of the walkable simulation.
	vec2 tail = ground_position - vec2(.42*sin(ground_position.y*.14), clamp(ground_position.y,-52.,-23.));
	distance_to_road=min(distance_to_road,length(tail)-1.52);
	float clumps = noise_at(ground_position * 1.4);
	float grain = noise_at(ground_position * 15.0);
	float path = 1.0 - smoothstep(-0.24, 0.18, distance_to_road + clumps * 0.69 - 0.34 + .10*sin(ground_position.y*.8));
	vec2 duv = ground_position * 0.64;
	vec2 guv = ground_position * 0.38;
	vec3 pasture = texture(sod, guv).rgb * vec3(0.77, 0.88, 0.67);
	float patch = smoothstep(.24,.72,noise_at(ground_position*.43));
	vec3 lane = mix(texture(dirt,duv).rgb,texture(dirt,duv.yx*0.76+vec2(.17,.62)).rgb,patch);
	vec2 gravel_uv=ground_position*vec2(.27,.14)+vec2(.31,-.16)*noise_at(ground_position*.36);
	vec3 stones=texture(gravel,gravel_uv).rgb;
	lane=mix(lane,stones,.82+.12*noise_at(ground_position*.67));
	lane *= vec3(1.04,1.01,.98) * (0.82 + 0.31 * noise_at(ground_position*.32));
	float verge = smoothstep(-.58,.38,distance_to_road+.37*clumps);
	pasture *= vec3(.83,.97,.88)*(.76+.39*noise_at(ground_position*.75));
	float tracks = rut * smoothstep(0.24, 0.72, clumps);
	float wet = smoothstep(.57,.73,noise_at(ground_position*vec2(.72,.36))+.12*tracks)*path;
	lane *= 1.-wet*.21;
	lane=mix(lane,pasture,verge*.23);
	ALBEDO = mix(pasture, lane * (1.0 - 0.24 * tracks), path);
	NORMAL_MAP = mix(texture(sod_normal, guv).rgb, texture(dirt_normal, duv).rgb, path);
	NORMAL_MAP_DEPTH = mix(.55,.29,path);
	ROUGHNESS = mix(texture(sod_rough, guv).r, texture(dirt_rough, duv).r * (1.0 - 0.40 * tracks), path) * (1.-.54*wet);
}
