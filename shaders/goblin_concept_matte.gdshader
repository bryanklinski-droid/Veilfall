shader_type canvas_item;
render_mode unshaded;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

float artwork_alpha(vec3 color) {
	float paper_value = smoothstep(0.74, 0.83, color.r);
	float paper_chroma = smoothstep(0.061, 0.092, color.g - color.b) * smoothstep(0.055, 0.081, color.r - color.g);
	return 1.0 - paper_value * paper_chroma;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float matte = artwork_alpha(art.rgb);
	if (matte > 0.0) {
		// Reject isolated paper flecks, not connected claws, ears, or gear.
		// Work in sheet texels so the cleanup holds at both window sizes.
		vec2 step_px = 2.25 * TEXTURE_PIXEL_SIZE;
		float support = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				if (x != 0 || y != 0) {
					support = max(support, artwork_alpha(texture(TEXTURE, UV + vec2(float(x), float(y)) * step_px).rgb));
				}
			}
		}
		matte *= smoothstep(0.13, 0.56, support);
	}
	COLOR = vec4(art.rgb * sprite_tint.rgb, art.a * sprite_tint.a * matte);
}
