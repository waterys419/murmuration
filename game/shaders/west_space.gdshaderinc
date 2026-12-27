// The town is built in metres and drawn larger, so that it suits the birds. Patterns are laid out in
// the town's own metres. Keep these two in step with SCALE and MIDDLE in west.gd.
const float WEST_SCALE = 1.8;
const vec3 WEST_MIDDLE = vec3(0.0, 0.0, -62.0);
vec3 in_town(vec3 world) { return world / WEST_SCALE + WEST_MIDDLE; }
