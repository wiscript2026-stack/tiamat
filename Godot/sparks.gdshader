shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float t;
varying float strength;

void vertex() {
	float s = sin(dot(VERTEX,vec3(73.,163.,5.1)) + t*1.84);
	strength = .83 + s*.16;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX,1.);
	// Four co-located corners face the camera as the network turns.
	v.xy += (UV-.5) * COLOR.a * (.94+.06*s);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = (UV-.5)*2.;
	float r2 = dot(p,p);
	float r = sqrt(r2);
	float core = 1.-smoothstep(.083,.175,r);
	float halo = .66*exp(-r2*19.) + .18*exp(-r2*4.);
	ALBEDO = mix(COLOR.rgb,vec3(1.),core*.85);
	ALPHA = min(1.,strength*(halo+core))*(1.-smoothstep(.8,1.,r));
}
