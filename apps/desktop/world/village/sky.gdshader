shader_type sky;
uniform sampler2D panorama : filter_linear,repeat_enable;
uniform vec4 sky_tint : source_color = vec4(1.);
uniform float night = 0.;
void sky() {
	vec3 sky_photo=texture(panorama,SKY_COORDS).rgb;
	// Compress only the HDR sun hotspot. Retain the photographed cloud contrast.
	vec3 sky=sky_photo/(sky_photo+vec3(.63));
	float height=clamp(EYEDIR.y,0.,1.);
	vec3 blue=mix(vec3(.52,.67,.78),vec3(.11,.31,.55),sqrt(height));
	sky=mix(blue,sky,.64)*sky_tint.rgb;
	float clear_air=clamp((sky_photo.b-sky_photo.r)/max(.05,sky_photo.b)*2.8,0.,1.);
	sky=mix(pow(sky,vec3(.53)),mix(vec3(.62,.78,.88),vec3(.35,.61,.83),.45+height)*sky_tint.rgb,.42+.33*clear_air);
	float luminance=dot(sky_photo,vec3(.2126,.7152,.0722));
	vec3 moon=mix(vec3(.055,.077,.122),vec3(.012,.024,.047),sqrt(height));
	COLOR=mix(sky,moon*(.73+.31*smoothstep(.14,2.0,luminance)),night);
}
