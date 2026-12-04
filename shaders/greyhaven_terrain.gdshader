shader_type canvas_item;

varying vec2 map_pos;

void vertex() {
	map_pos = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float terrain_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float trail_segment(vec2 p, vec2 a, vec2 b) {
	vec2 travel = b - a;
	vec2 offset = p - a;
	return length(offset - travel * clamp(dot(offset, travel) / dot(travel, travel), 0.0, 1.0));
}

void fragment() {
	vec2 p = map_pos;
	float broad = terrain_noise(p / 135.0);
	float soil = terrain_noise(p / 27.0 + 12.0);
	float grain = terrain_noise(p / 3.4);
	float verge = terrain_noise(p / 9.0 + 48.0);

	// Keep the playable crossroads and approaches, but break the ruler-straight
	// silhouette with softened shoulders, variable width and drifting wheel wear.
	float north = 985.0 + sin((p.y - 780.0) / 185.0) * 25.0 + sin(p.y / 65.0) * 7.0;
	float east = 747.0 + sin((p.x - 990.0) / 145.0) * 23.0 + sin(p.x / 83.0) * 8.0;
	float north_edge = abs(p.x - north) / (65.0 + broad * 13.0);
	float east_edge = abs(p.y - east) / (39.0 + broad * 13.0);
	float off_road = min(north_edge, east_edge);
	float shoulder = (verge - 0.5) * 0.31 + (soil - 0.5) * 0.22;
	float road_mask = 1.0 - smoothstep(0.69, 1.18, off_road + shoulder);

	vec3 floor_color = mix(vec3(0.060, 0.086, 0.058), vec3(0.175, 0.196, 0.102),
		smoothstep(0.13, 0.88, broad * 0.56 + soil * 0.44));
	floor_color *= 0.84 + 0.31 * grain;
	vec3 leaf = mix(vec3(0.15, 0.185, 0.084), vec3(0.30, 0.31, 0.13), soil);
	float litter = smoothstep(0.66, 0.90, grain * 0.7 + verge * 0.3);
	floor_color = mix(floor_color, leaf, litter * (0.29 + 0.42 * broad));
	float corruption = (1.0 - smoothstep(132.0, 344.0, length((p - vec2(1730.0, 510.0)) * vec2(1.0, 0.78))));
	corruption *= smoothstep(0.16, 0.78, soil + broad * 0.35);
	floor_color = mix(floor_color, mix(vec3(0.07, 0.041, 0.075), vec3(0.20, 0.095, 0.21), verge), corruption * 0.86);

	vec3 path_color = mix(vec3(0.23, 0.163, 0.097), vec3(0.48, 0.35, 0.21),
		smoothstep(0.10, 0.91, soil * 0.64 + broad * 0.36));
	path_color *= 0.79 + grain * 0.37;
	path_color *= 1.0 - (1.0 - smoothstep(0.02, 0.16, abs(off_road - 0.40))) * 0.12;

	vec2 cells = p / vec2(16.0, 12.0);
	vec2 id = floor(cells);
	vec2 center = vec2(hash(id + 5.0), hash(id - 17.0)) * 0.28 + 0.36;
	float n = hash(id + 2.0);
	vec2 chip = (fract(cells) - center) * vec2(1.0, 1.35);
	float distance_to_chip = length(chip) + (grain - 0.5) * 0.10;
	float radius = mix(0.10, 0.41, hash(id - 3.0));
	float stone = (1.0 - smoothstep(radius * 0.72, radius, distance_to_chip)) * step(0.55, n);
	float shadow = (1.0 - smoothstep(radius * 0.77, radius * 1.15, length(chip - vec2(0.0, 0.10)))) * step(0.55, n);
	path_color *= 1.0 - shadow * 0.34;
	vec3 rock = mix(vec3(0.21, 0.18, 0.15), vec3(0.54, 0.47, 0.35), n);
	rock *= 1.04 - chip.y * 1.4 + grain * 0.14;
	path_color = mix(path_color, rock, stone * 0.84);

	// Bare earth leading to landmarks is worn, not paved like the main road.
	float well_lane = min(trail_segment(p, vec2(1048.0, 861.0), vec2(1093.0, 875.0)),
		trail_segment(p, vec2(1093.0, 875.0), vec2(1136.0, 888.0)));
	float rest_lane = min(trail_segment(p, vec2(1212.0, 763.0), vec2(1282.0, 814.0)),
		trail_segment(p, vec2(1282.0, 814.0), vec2(1409.0, 944.0)));
	float chapel_lane = min(trail_segment(p, vec2(1550.0, 737.0), vec2(1636.0, 662.0)),
		trail_segment(p, vec2(1636.0, 662.0), vec2(1715.0, 580.0)));
	float trail_edge = min(well_lane, min(rest_lane, chapel_lane));
	float trail = 1.0 - smoothstep(12.0, 34.0, trail_edge + (verge - 0.5) * 13.0);
	vec3 footpath = path_color * vec3(0.63, 0.67, 0.72);
	vec3 ground = mix(floor_color, footpath, trail * (0.74 - 0.23 * corruption));
	COLOR = vec4(mix(ground, path_color, road_mask), 1.0);
}
