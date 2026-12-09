shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grove : source_color, filter_linear_mipmap, repeat_enable;
uniform float far_layer = 0.;
uniform float night = 0.;
uniform vec3 sunlight=vec3(.3,.7,.5);
varying vec3 world;
varying vec3 world_normal;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec2 uv=world.xz*.079+world.y*.028;
 vec3 patch=texture(grove,uv).rgb;
 float detail=clamp(.57+dot(patch,vec3(.29,.57,.14))*1.75,.57,1.15);
 float slope=.45+.55*abs(dot(normalize(world_normal),sunlight));
 vec3 green=mix(vec3(.137,.236,.211),vec3(.272,.382,.314),slope)*detail;
 vec3 haze=mix(green,vec3(.30,.41,.48),.19+.19*far_layer);
 ALBEDO=mix(haze,haze*vec3(.19,.23,.37),night);
}
