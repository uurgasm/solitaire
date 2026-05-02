shader_type canvas_item;

// Allows reading the pixels behind this object (the screen).
// If you want to distort a sprite image instead, see the note below.


// Controls how narrow the bottom becomes.
// 0.0 = No distortion (Rectangle).
// 0.5 = Bottom is half width.
// 1.0 = Bottom is a sharp point (Triangle).
uniform float bottom_shrink : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	// 1. Get the current UV coordinates.
	// We use SCREEN_UV for full-screen effects, or UV if applying to a specific texture rect.
	vec2 uv = UV;
	
	// 2. Calculate the "width" of the viewport at the current Y position.
	// At the top (y=0), width is 1.0. At the bottom (y=1), width reduces by bottom_shrink.
	// You can flip this (use 1.0 - uv.y) if you want the top to be the slim part.
	float current_width = 1.0 - (uv.y * bottom_shrink);
	
	// 3. Remap the X coordinate to "zoom in" based on that width.
	// We shift X to center (-0.5), divide by width to stretch, then shift back (+0.5).
	float centered_x = uv.x - 0.5;
	float warped_x = (centered_x / current_width) + 0.5;
	
	// 4. Construct the new UV coordinate to read from.
	vec2 warp_uv = vec2(warped_x, uv.y);
	
	// 5. Apply the texture, but cut off pixels that fall outside the [0,1] range
	// effectively creating the transparent "sides" of the trapezoid.
	if (warp_uv.x < 0.0 || warp_uv.x > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0); // Transparent
	} else {
		COLOR = texture(TEXTURE, warp_uv);
	}
}