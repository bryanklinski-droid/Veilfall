shader_type canvas_item;
render_mode unshaded;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

bool in_box(vec2 p, vec2 low, vec2 high) {
	return all(greaterThanEqual(p, low)) && all(lessThan(p, high));
}

// The original wash under the feet and weapons is darker than the blank
// parchment. Key it only in these source-sheet regions, never on the armor,
// rope or eyes. The battle stage already draws its own contact shadows.
bool is_ground_wash(vec2 p) {
	return in_box(p, vec2(76.0, 417.0), vec2(239.0, 453.0)) ||
		in_box(p, vec2(327.0, 435.0), vec2(464.0, 469.0)) ||
		in_box(p, vec2(501.0, 420.0), vec2(706.0, 460.0)) ||
		in_box(p, vec2(768.0, 423.0), vec2(897.0, 468.0)) ||
		in_box(p, vec2(985.0, 444.0), vec2(1089.0, 474.0)) ||
		in_box(p, vec2(1080.0, 410.0), vec2(1218.0, 449.0)) ||
		in_box(p, vec2(1260.0, 425.0), vec2(1420.0, 470.0)) ||
		in_box(p, vec2(47.0, 925.0), vec2(221.0, 960.0)) ||
		in_box(p, vec2(291.0, 946.0), vec2(428.0, 989.0)) ||
		in_box(p, vec2(495.0, 928.0), vec2(702.0, 968.0)) ||
		in_box(p, vec2(770.0, 942.0), vec2(890.0, 981.0)) ||
		in_box(p, vec2(1014.0, 916.0), vec2(1170.0, 958.0)) ||
		in_box(p, vec2(1160.0, 957.0), vec2(1334.0, 994.0)) ||
		in_box(p, vec2(1359.0, 910.0), vec2(1397.0, 929.0)) ||
		in_box(p, vec2(1397.0, 909.0), vec2(1518.0, 940.0));
}

// These bright painted details use the very same pigments as the paper.
// Restore them explicitly inside the source silhouette.
bool is_painted_detail(vec2 p) {
	bool warlord_eyes = in_box(p, vec2(1116.0, 634.0), vec2(1143.0, 657.0)) ||
		in_box(p, vec2(1165.0, 630.0), vec2(1190.0, 655.0));
	bool elite_plate = in_box(p, vec2(782.0, 579.0), vec2(838.0, 638.0));
	bool elite_blade = p.x >= 557.0 && p.x <= 635.0 &&
		p.y > 861.0 + (p.x - 557.0) * 0.48 && p.y < 907.0 + (p.x - 557.0) * 0.50;
	bool lookout_club = in_box(p, vec2(518.0, 417.0), vec2(550.0, 446.0));
	bool warlord_club = in_box(p, vec2(1178.0, 906.0), vec2(1240.0, 950.0));
	return warlord_eyes || elite_plate || elite_blade || lookout_club || warlord_club;
}

float cutout_alpha(vec3 color, vec2 sheet_px) {
	if (is_painted_detail(sheet_px)) {
		return 1.0;
	}
	float red_green = color.r - color.g;
	float green_blue = color.g - color.b;
	float paper = smoothstep(0.73, 0.84, color.r) *
		smoothstep(0.050, 0.076, red_green) *
		smoothstep(0.080, 0.105, green_blue);
	float wash = 0.0;
	if (is_ground_wash(sheet_px)) {
		wash = smoothstep(0.61, 0.71, color.r) *
			smoothstep(0.072, 0.096, red_green) *
			smoothstep(0.080, 0.105, green_blue);
	}
	return 1.0 - max(paper, wash);
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec2 sheet_px = UV / TEXTURE_PIXEL_SIZE;
	float matte = cutout_alpha(art.rgb, sheet_px);
	float north = cutout_alpha(texture(TEXTURE, UV + vec2(0.0, -2.25) * TEXTURE_PIXEL_SIZE).rgb, sheet_px + vec2(0.0, -2.25));
	float south = cutout_alpha(texture(TEXTURE, UV + vec2(0.0, 2.25) * TEXTURE_PIXEL_SIZE).rgb, sheet_px + vec2(0.0, 2.25));
	float west = cutout_alpha(texture(TEXTURE, UV + vec2(-2.25, 0.0) * TEXTURE_PIXEL_SIZE).rgb, sheet_px + vec2(-2.25, 0.0));
	float east = cutout_alpha(texture(TEXTURE, UV + vec2(2.25, 0.0) * TEXTURE_PIXEL_SIZE).rgb, sheet_px + vec2(2.25, 0.0));
	// Heal tiny gaps in the paint (e.g. bright chips in a club) only when
	// enclosed. Reject detached dust without closing negative space.
	float surrounded = min(min(north, south), min(west, east));
	float neighbor = max(max(north, south), max(west, east));
	float silhouette = max(matte * smoothstep(0.38, 0.86, neighbor), surrounded);
	silhouette = smoothstep(0.40, 0.92, silhouette);
	COLOR = vec4(art.rgb * sprite_tint.rgb, art.a * sprite_tint.a * silhouette);
}
