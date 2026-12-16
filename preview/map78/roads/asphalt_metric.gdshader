shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// World-space scale in metres. UV repeats, imported object scale, and zone splits
// do not change aggregate size. No wet-look gloss on a dry asphalt preset.
uniform vec3 binder : source_color = vec3(0.19,0.186,0.178);
uniform vec3 aggregate : source_color = vec3(0.33,0.319,0.296);
uniform float aggregate_m : hint_range(0.003,0.025) = 0.007;
varying vec3 ground_world;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453);
}
float field(vec2 p) {
	vec2 c=floor(p), in_c=fract(p);
	vec2 w=in_c*in_c*(3.0-2.0*in_c);
	return mix(mix(hash21(c),hash21(c+vec2(1.0,0.0)),w.x),
		mix(hash21(c+vec2(0.0,1.0)),hash21(c+vec2(1.0,1.0)),w.x),w.y);
}
float grains(vec2 p) {
	float fleck=field(p);
	return mix(smoothstep(0.42,0.79,fleck),field(p*2.31),0.29);
}
void vertex() {
	ground_world=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p=ground_world.xz;
	float footprint=max(length(dFdx(p)),length(dFdy(p)));
	float filter_out=smoothstep(aggregate_m*0.55,aggregate_m*1.9,footprint);
	vec2 grain_pos=p/aggregate_m;
	float detail=mix(grains(grain_pos),0.46,filter_out);
	float mid=field(p/0.22);
	float macro=field(p/2.35);
	float value=clamp(0.24 + detail * 0.63 + (mid-0.5)*0.11,0.0,1.0);
	ALBEDO=mix(binder,aggregate,value)*(0.90+0.16*macro);
	ROUGHNESS=clamp(0.91-0.12*detail+0.04*(mid-0.5),0.74,0.95);
	METALLIC=0.0;
	SPECULAR=0.26;
}
