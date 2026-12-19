shader_type canvas_item;
render_mode unshaded;

uniform bool console_mode;
uniform float t;
uniform float signal_strength = 0.0;
uniform float platform_y = .806;
uniform float model_scale = 1.;

float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float dust(vec2 p, float time) {
	float seed = hash(floor(p));
	vec2 xy = fract(p) - vec2(fract(seed * 42.0), fract(seed * 31.0)) * 0.8 - 0.1;
	float d = dot(xy, xy);
	return smoothstep(0.33, 1.0, seed) * (0.55 + 0.4 * sin(63.0 * seed + time)) *
		(exp(-d * 1050.) + 0.16 * exp(-d * 65.));
}

void fragment() {
	vec2 p = (UV - vec2(.5,.48)) * vec2(1.77778,1.);
	float r2 = dot(p,p);
	vec3 blue = vec3(.18,.47,1.);
	vec3 ice = vec3(.33,.84,1.);
	vec3 c;
	if (console_mode) {
		c = vec3(.017,.059,.19) + vec3(.009,.117,.39) * exp(-r2*2.7);
		c += blue * .19 * exp(-4.8*dot(p+vec2(.41,.36),p+vec2(.41,.36)));
		vec2 grid = (fract(UV * vec2(50.,28.125)) - .5);
		c += ice * (.035 + .035*abs(p.x)) * (1.-smoothstep(.01,.054,length(grid)));
		// Small point traces from the first incoming transmission.
		if (signal_strength > .001) {
			float x = p.x;
			float a = exp(-6.2*x*x);
			float v = 0.;
			for(int i=0; i<12; i++) {
				float k = float(i)/11.;
				float h = .116 * sin(x*9.-t*.56+k*2.) + .031 * sin(x*19.+t+k*5.);
				float d = abs(p.y-.025-a*h);
				v += (.05 * exp(-d*90.) + .56 * exp(-d*820.)) *
					smoothstep(.07,.45,abs(fract(x*130.+k*.5)-.5));
			}
			c += ice * v * a * signal_strength;
		}
	} else {
		c = vec3(.008,.021,.066) + vec3(.012,.059,.153)*exp(-r2*4.);
		float glow = r2 / (model_scale * model_scale);
		c += blue * .21 * exp(-glow*10.) + ice * .12 * exp(-glow*22.);
		c += vec3(.18,.15,.66)*.09 * exp(-6.*dot(p-vec2(.42,.04),p-vec2(.42,.04)));
		vec2 floor_p = vec2(p.x, UV.y-platform_y) / model_scale;
		c += ice * .25 * exp(-dot(floor_p*vec2(4.6,35.),floor_p*vec2(4.6,35.)));
		if (floor_p.y > -.10) {
			float depth = 1. / (floor_p.y+.171);
			vec2 grid = vec2(floor_p.x*depth*2.,depth*1.52);
			vec2 edge = abs(fract(grid - .5)-.5) / max(fwidth(grid),vec2(.001));
			float line = 1.-smoothstep(.2,1.15,min(edge.x,edge.y));
			c += blue*line*.09*smoothstep(-.095,.02,floor_p.y)*exp(-dot(floor_p,floor_p)*5.);
		}
		c += ice * dust(p*19. + vec2(.017,.1)*t,t) * .68;
		c += blue * dust(p*34. - vec2(.019,-.074)*t,t*.75) * .44;
	}
	c += (hash(FRAGCOORD.xy)-.5)*.012;
	COLOR = vec4(c,1.);
}
