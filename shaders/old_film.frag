// Old film for the preview, matching the export's FFmpeg filters (see
// lib/domain/visual_effect.dart for the shared numbers and
// lib/media/export_builder.dart for the filters): sepia and less contrast,
// flicker, grain, vignette and a scratch, in that order.
#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

// Set by the engine for ImageFilter.shader.
uniform vec2 u_size;
// Timeline time in seconds.
uniform float u_time;
// Strength, 0-1.
uniform float u_k;

uniform sampler2D u_texture;

out vec4 frag_color;

const float PI = 3.14159265;

// OldFilm in visual_effect.dart.
const float FLICKER = 0.05;
const float FLICKER_HZ1 = 7.3;
const float FLICKER_HZ2 = 13.7;
const float FLICKER_W1 = 0.6;
const float FLICKER_W2 = 0.4;
const float GRAIN = 28.0;
const float VIGNETTE = 0.7;
const float SCRATCH_HZ = 12.0;
const float SCRATCH_CHANCE = 0.35;
const float SCRATCH_ALPHA = 0.35;
const float CHANCE_STEP = 0.7548777;
const float PLACE_STEP = 0.618034;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void main() {
  vec2 coord = FlutterFragCoord().xy;
  vec4 src = texture(u_texture, coord / u_size);
  vec3 c = src.a > 0.0 ? src.rgb / src.a : vec3(0.0);

  // ColorMatrix.sepia blended by 0.75k, then contrast 1 - 0.1k.
  vec3 sepia = vec3(
    dot(c, vec3(0.393, 0.769, 0.189)),
    dot(c, vec3(0.349, 0.686, 0.168)),
    dot(c, vec3(0.272, 0.534, 0.131))
  );
  c = clamp(mix(c, sepia, 0.75 * u_k), 0.0, 1.0);
  float contrast = 1.0 - 0.1 * u_k;
  c = clamp(c * contrast + 0.5 * (1.0 - contrast), 0.0, 1.0);

  // eq brightness: one shift for the whole frame.
  float flicker = FLICKER * u_k * (
    FLICKER_W1 * sin(2.0 * PI * FLICKER_HZ1 * u_time) +
    FLICKER_W2 * sin(2.0 * PI * FLICKER_HZ2 * u_time));
  c += flicker;

  // Grain on brightness only, new every frame, like noise c0f=t.
  float frame = floor(u_time * 30.0);
  float g = hash(coord + vec2(frame * 1.37, frame * 2.11)) - 0.5;
  c += g * 2.0 * GRAIN * u_k / 255.0 * 0.6;

  // vignette: cos(angle * d / dmax)^4, d in pixels from the center.
  vec2 d = coord - u_size * 0.5;
  float dmax = length(u_size * 0.5);
  float v = cos(VIGNETTE * u_k * length(d) / dmax);
  c *= v * v * v * v;

  // The scratch: shown and placed by the step number.
  float n = floor(u_time * SCRATCH_HZ);
  if (fract(n * CHANCE_STEP) < SCRATCH_CHANCE) {
    float x = fract(n * PLACE_STEP) * u_size.x;
    float w = max(2.0, floor(u_size.x / 360.0 + 0.5));
    if (coord.x >= x && coord.x < x + w) {
      c = mix(c, vec3(1.0), SCRATCH_ALPHA * u_k);
    }
  }

  c = clamp(c, 0.0, 1.0);
  frag_color = vec4(c * src.a, src.a);
}
