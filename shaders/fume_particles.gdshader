shader_type particles;

// Black fume particles that rise and swirl around the character

uniform float emission_radius : hint_range(0.1, 3.0) = 0.8;
uniform float rise_speed : hint_range(0.1, 5.0) = 1.0;
uniform float swirl_speed : hint_range(0.1, 5.0) = 2.0;
uniform float swirl_radius : hint_range(0.0, 1.0) = 0.3;
uniform float lifetime_randomness : hint_range(0.0, 1.0) = 0.5;

float rand_from_seed(inout uint seed) {
	seed = seed * 1103515245u + 12345u;
	return float(seed % 65536u) / 65535.0;
}

void start() {
	uint seed = uint(INDEX) + uint(TIME * 1000.0);
	
	// Random spawn position in a cylinder around the character
	float angle = rand_from_seed(seed) * 6.28318;
	float radius = rand_from_seed(seed) * emission_radius;
	float height = rand_from_seed(seed) * 2.0 - 0.5; // Start from below feet to above head
	
	TRANSFORM[3].x = cos(angle) * radius;
	TRANSFORM[3].y = height;
	TRANSFORM[3].z = sin(angle) * radius;
	
	// Random initial velocity (mostly upward with some swirl)
	VELOCITY.x = (rand_from_seed(seed) - 0.5) * 0.5;
	VELOCITY.y = rise_speed * (0.5 + rand_from_seed(seed) * 0.5);
	VELOCITY.z = (rand_from_seed(seed) - 0.5) * 0.5;
	
	// Random scale
	float scale = 0.1 + rand_from_seed(seed) * 0.15;
	TRANSFORM[0].x = scale;
	TRANSFORM[1].y = scale;
	TRANSFORM[2].z = scale;
	
	// Store initial angle for swirling
	CUSTOM.x = angle;
	CUSTOM.y = rand_from_seed(seed); // Random phase offset
}

void process() {
	// Swirling motion
	float swirl_angle = CUSTOM.x + TIME * swirl_speed + CUSTOM.y * 6.28318;
	float current_radius = swirl_radius * (1.0 - LIFETIME * 0.5); // Radius decreases as particle rises
	
	VELOCITY.x += cos(swirl_angle) * swirl_radius * 0.1;
	VELOCITY.z += sin(swirl_angle) * swirl_radius * 0.1;
	
	// Slow down horizontal movement over time
	VELOCITY.x *= 0.99;
	VELOCITY.z *= 0.99;
	
	// Fade out by shrinking (alpha handled in material)
	float life_ratio = 1.0 - LIFETIME;
	float fade = 1.0 - life_ratio * life_ratio; // Quadratic fade
	
	TRANSFORM[0].x *= 0.995;
	TRANSFORM[1].y *= 0.995;
	TRANSFORM[2].z *= 0.995;
}
