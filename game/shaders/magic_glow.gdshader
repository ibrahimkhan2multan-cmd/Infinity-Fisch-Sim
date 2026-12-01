shader_type spatial;
// Always-glowing "magic" surfaces (crystals, star orbs, golden rings). Unlike glow.gdshader this
// does not depend on the time of day, so the three late-game islands sparkle in daylight too.
uniform float strength = 1.6;
uniform float pulse = 0.3;
varying float v_phase;

void vertex() {
	v_phase = (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.07;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float p = 1.0 + pulse * sin(TIME * 1.6 + v_phase);
	ALBEDO = c * 0.45;
	EMISSION = c * strength * p + vec3(0.55, 0.75, 1.0) * fres * 0.5;
	ROUGHNESS = 0.2;
	SPECULAR = 0.8;
}
