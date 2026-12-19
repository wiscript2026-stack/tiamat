shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform bool back;
varying vec2 face;
varying vec3 world;
varying vec3 axis;

void vertex() {
	// Derive coordinates per face, independently of the box UV atlas.
	face = abs(NORMAL.x) > .5 ? VERTEX.zy : (abs(NORMAL.y) > .5 ? VERTEX.xz : VERTEX.xy);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = NORMAL;
}

void fragment() {
	if (FRONT_FACING == back) { discard; }
	vec2 margin = 1. - abs(face);
	float d = min(margin.x,margin.y);
	float corner = length(margin);
	float px = clamp(fwidth(d),.002,.013);
	float edge = 1.-smoothstep(.002,px+.004,d);
	float inset = 1.-smoothstep(.0001,px,abs(d-.037));
	float bevel = exp(-d*49.);
	vec2 grid = abs(fract(face * 5.+.5)-.5) / max(fwidth(face * 5.),vec2(.0001));
	float line = 1.-smoothstep(0.,1.05,min(grid.x,grid.y));
	float crosspoint = 1.-smoothstep(.0,1.7,length(grid));
	float f = pow(1.-abs(dot(VIEW,NORMAL)),2.);
	float light = dot(world,vec3(.83,.44,-.27));
	float shine = smoothstep(.83,.87,light) * (1.-smoothstep(.87,1.24,light));
	float top = max(0.,axis.y);
	float hot = exp(-corner*13.);
	float haze = exp(-d*6.);
	vec3 teal = vec3(.18,.9,1.);
	vec3 blue = vec3(.05,.38,1.);
	vec3 body = mix(blue,teal,.16+.5*top+.15*world.y+.17*axis.x);
	float a = .08 + .11*top + .16*f + .08*shine + haze*.095;
	float flare = .54*bevel + .016*line + .13*crosspoint + .21*inset + hot;
	vec3 rim = mix(vec3(.23,.85,1.),vec3(.88,1.,1.),clamp(.7*edge + hot + .2*shine,0.,1.));
	ALBEDO = mix(body,rim,min(1.,edge + flare*1.3));
	ALPHA = min(1.,a + .9*edge + flare) * (back ? .43 : 1.);
}
