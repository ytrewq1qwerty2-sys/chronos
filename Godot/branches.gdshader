shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float wind_time;
void vertex(){
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = smoothstep(0.0, 6.0, VERTEX.y);
	float gust = sin(wind_time * 1.35 + p.x * .21 + p.z * .16);
	VERTEX.x += (gust + .25*sin(wind_time*3.4+p.y)) * (.012 + .06*bend) * smoothstep(0., .45, VERTEX.y);
}
void fragment(){
	vec4 leaf=texture(leaves,UV);
	ALBEDO=leaf.rgb;
	ALPHA=leaf.a;
	ALPHA_SCISSOR_THRESHOLD=.43;
	NORMAL_MAP=texture(relief,UV).rgb;
	ROUGHNESS=.85;
}
