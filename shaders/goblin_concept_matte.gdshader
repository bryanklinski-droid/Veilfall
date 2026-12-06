shader_type canvas_item;
render_mode unshaded;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	// Key out the warm paper, not the pale eyes or low-saturation metal.
	// This affects only the live battle layer; the source painting is untouched.
	float paper_value = smoothstep(0.74, 0.83, art.r);
	float paper_chroma = smoothstep(0.061, 0.092, art.g - art.b) * smoothstep(0.055, 0.081, art.r - art.g);
	float matte = 1.0 - paper_value * paper_chroma;
	COLOR = vec4(art.rgb * sprite_tint.rgb, art.a * sprite_tint.a * matte);
}
