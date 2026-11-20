uniform vec2 wake_extent = vec2(1.0);
uniform vec4 wake_a = vec4(0.0);
uniform vec4 wake_b = vec4(0.0);
uniform vec4 wake_c = vec4(0.0);
vec3 local_wake(vec2 uv, vec4 stamp) {
	vec2 delta=(uv-stamp.xy)*wake_extent;
	vec2 d=delta/max(stamp.z,1.0)*vec2(1.0,1.8);
	float force=exp(-dot(d,d)*2.0)*stamp.w;
	return vec3(sign(delta.x)*force*12.0/max(wake_extent.x,1.0),-force*4.0/max(wake_extent.y,1.0),force);
}
vec3 ground_wake(vec2 uv) { return local_wake(uv,wake_a)+local_wake(uv,wake_b)+local_wake(uv,wake_c); }
