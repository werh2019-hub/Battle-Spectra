shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Port of Daniel Gruginski's Humans/Cloth bone branch, CC0.
uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform vec4 bone_color : source_color = vec4(0.847059,0.811765,0.705882,1.0);
uniform float tri_tile = 0.15;
varying vec4 rest_data;
void vertex() { rest_data=CUSTOM0; }
void fragment() {
 vec3 rp=rest_data.xyz;
 vec3 rn=cross(dFdx(rp),dFdy(rp));
 vec3 tw=vec3(0.0,0.0,1.0);
 if(length(rn)>0.0000001) { tw=pow(abs(normalize(rn)),vec3(6.0)); }
 tw/=max(tw.x+tw.y+tw.z,0.00001);
 vec3 q=rp/tri_tile;
 vec3 tri=texture(pattern,q.yz).rgb*tw.x+texture(pattern,q.xz).rgb*tw.y+texture(pattern,q.xy).rgb*tw.z;
 vec3 pat=mix(tri,texture(pattern,UV).rgb,step(0.5,rest_data.w));
 ALBEDO=bone_color.rgb*pat*mix(0.5,1.0,COLOR.r);
 METALLIC=0.0;
 ROUGHNESS=0.72;
}
