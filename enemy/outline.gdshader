shader_type canvas_item;

// Makes a sprite stand out on the dark arena: lifts its brightness a little and draws
// a soft rim around its silhouette. The sprite's own modulate (hit flash, fades) is kept.
uniform vec4 outline_color : source_color = vec4(0.75, 0.85, 1.0, 0.9);
uniform float width = 2.0;
uniform float brightness = 1.2;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * width;
	float around = max(
		max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	vec4 rim = vec4(outline_color.rgb, outline_color.a * around);
	vec4 body = vec4(c.rgb * brightness, c.a);
	vec4 result = mix(rim, body, c.a);
	COLOR = result * tint;
}
