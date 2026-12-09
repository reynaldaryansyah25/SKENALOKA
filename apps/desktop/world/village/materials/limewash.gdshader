shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plaster_map : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D weathering : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_normal : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color = vec4(.88,.82,.65,1.);
varying vec3 surface_point;
varying vec3 face;
void vertex(){surface_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;face=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
float hash(vec2 p){return fract(sin(dot(p,vec2(94.32,28.4)))*4133.21);}
float dirt(vec2 p){vec2 k=floor(p);vec2 a=fract(p);a=a*a*(3.-2.*a);return mix(mix(hash(k),hash(k+vec2(1,0)),a.x),mix(hash(k+vec2(0,1)),hash(k+1.),a.x),a.y);}
void fragment(){
 vec2 uv=vec2(surface_point.x*abs(face.z)+surface_point.z*abs(face.x),-surface_point.y);
 vec3 plaster=texture(plaster_map,uv*.54).rgb;
 float speck=dirt(uv*7.5)*.25+dirt(uv*2.7)*.38+dirt(uv*.79)*.37;
 float waterline=.33+.30*dirt(vec2(uv.x*2.,4.5))+.11*dirt(uv*15.);
 float damp=(1.-smoothstep(waterline,waterline+.39,surface_point.y))*speck;
 float streak=smoothstep(.60,.86,dirt(uv*vec2(7.5,.95)))*smoothstep(1.45,2.96,surface_point.y);
 ALBEDO=plaster*pigment.rgb*mix(.77,1.24,speck)*mix(vec3(1.),vec3(.31,.37,.23),clamp(damp+streak*.42,0.,1.));
 vec3 stain=texture(weathering,uv*vec2(.49,.56)+vec2(.13,.05)*speck).rgb;
 float chip=smoothstep(.42,.75,speck+.20*damp);
 ALBEDO=mix(ALBEDO,stain*pigment.rgb*(.74+.27*speck),.11+.33*chip);
 ROUGHNESS=.88;NORMAL_MAP=texture(plaster_normal,uv*.54).rgb;NORMAL_MAP_DEPTH=.70;
}
