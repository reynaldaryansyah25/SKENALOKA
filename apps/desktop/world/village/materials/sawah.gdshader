shader_type spatial;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=world.xz;
 float wave=sin(dot(p,vec2(18.,3.))+.19*TIME+sin(p.y*4.))+.41*sin(dot(p,vec2(5.,23.))-.25*TIME);
 float silt=.5+.5*sin(p.x*2.7+.8*sin(p.y*1.6))*cos(p.y*1.3);
 ALBEDO=mix(vec3(.078,.098,.069),vec3(.17,.21,.15),silt);
 NORMAL_MAP=normalize(vec3(.044*wave,.023*cos(dot(p,vec2(4.,19.))+.3*TIME),1.))*.5+.5;
 ROUGHNESS=.13+.055*silt;
 SPECULAR=.67;
}
