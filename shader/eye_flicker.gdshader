shader_type canvas_item;

uniform float blink_speed: hint_range(0.5, 3.0) = 1.2;
uniform float open_amount: hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Create a smooth blink cycle (0 to 1 and back to 0)
	float time_cycle = mod(TIME * blink_speed, 2.0);
	
	// Create a smooth eyelid closing and opening motion
	// 0 to 1: closing, 1 to 2: opening
	float blink_progress;
	if (time_cycle < 1.0) {
		// Closing phase (0 to 1): smooth ease-in
		blink_progress = time_cycle;
		blink_progress = blink_progress * blink_progress * (3.0 - 2.0 * blink_progress); // Smoothstep
	} else {
		// Opening phase (1 to 2): smooth ease-out
		blink_progress = 2.0 - time_cycle;
		blink_progress = blink_progress * blink_progress * (3.0 - 2.0 * blink_progress); // Smoothstep
	}
	
	// Eye open amount: 1.0 = fully open, 0.0 = fully closed
	float eye_open = mix(0.0, open_amount, blink_progress);
	
	// Create a smooth eyelid effect from top and bottom
	// The eyelid closes from top and bottom toward the center
	float dist_from_center = abs(UV.y - 0.5) * 2.0; // 0 at center, 1 at edges
	
	// Eyelid position: higher value = more closed (0 = fully open, 1 = fully closed)
	float eyelid_position = 1.0 - eye_open;
	
	// Smooth transition for eyelid - eyelids cover more area as they close
	// When eyelid_position is 0 (open), only edges are covered
	// When eyelid_position is 1 (closed), entire screen is covered
	float eyelid_mask = smoothstep(eyelid_position - 0.1, eyelid_position + 0.1, dist_from_center);
	
	// Create eyelid color: black when closed, transparent when open
	vec4 eyelid_color = vec4(0.0, 0.0, 0.0, eyelid_mask);
	
	COLOR = eyelid_color;
}
