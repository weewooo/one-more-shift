// The one set of blood colours (linear), used by pools, splashes, drops, wounds and loose pieces. GDScript reads this file
// through blood_palette.gd, so a colour is changed here and nowhere else. After a change run tests/bake_blood.gd.
// Green stays above blue on purpose: with more blue than green the red turns purple in blue rooms.
const vec3 BLOOD_FRESH = vec3(0.560, 0.0045, 0.0032);
const vec3 BLOOD_DEEP = vec3(0.340, 0.0027, 0.0019);
const vec3 BLOOD_EDGE = vec3(0.300, 0.0024, 0.0017);
