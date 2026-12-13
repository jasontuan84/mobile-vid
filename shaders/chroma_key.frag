// Chroma key for the preview, matching FFmpeg's chromakey and despill
// filters (see lib/domain/chroma_key.dart for the same math in Dart).
#version 460 core

#include <flutter/runtime_effect.glsl>

// Set by the engine for ImageFilter.shader.
uniform vec2 u_size;
// Key color, 0-1 RGB.
uniform vec3 u_key;
uniform float u_similarity;
uniform float u_blend;
uniform float u_despill;
// 0 none, 1 green, 2 blue.
uniform float u_spill;
// 1 shows the matte: white kept, black cleared.
uniform float u_mask;

uniform sampler2D u_texture;

out vec4 frag_color;

// Full range BT.601 chroma, 0-1 units.
vec2 chroma(vec3 c) {
  return vec2(
    -0.16874 * c.r - 0.33126 * c.g + 0.5 * c.b,
    0.5 * c.r - 0.41869 * c.g - 0.08131 * c.b
  );
}

vec3 unpremultiply(vec4 c) {
  return c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
}

// The filter input is sampled the right way up on every backend in this
// Flutter version, OpenGL ES included (checked on an emulator), despite
// older docs asking for a flip there.
vec2 flipped(vec2 uv) {
  return uv;
}

void main() {
  vec2 coord = FlutterFragCoord().xy;
  vec4 src = texture(u_texture, flipped(coord / u_size));
  vec2 key = chroma(u_key);

  // Mean chroma distance over the 3x3 pixels around, as FFmpeg does.
  float diff = 0.0;
  for (int dy = -1; dy <= 1; dy++) {
    for (int dx = -1; dx <= 1; dx++) {
      vec2 p = clamp(coord + vec2(float(dx), float(dy)), vec2(0.5), u_size - 0.5);
      vec3 n = unpremultiply(texture(u_texture, flipped(p / u_size)));
      vec2 d = chroma(n) - key;
      diff += sqrt(dot(d, d) / 2.0);
    }
  }
  diff /= 9.0;

  float keep = u_blend > 0.0001
      ? clamp((diff - u_similarity) / u_blend, 0.0, 1.0)
      : (diff > u_similarity ? 1.0 : 0.0);

  float alpha = src.a * keep;
  if (u_mask > 0.5) {
    frag_color = vec4(vec3(alpha), 1.0);
    return;
  }

  vec3 c = unpremultiply(src);
  if (u_spill > 0.5 && u_spill < 1.5) {
    float spill = max(c.g - (c.r * 0.5 + c.b * 0.5), 0.0);
    c.g = max(c.g - spill * u_despill, 0.0);
  } else if (u_spill > 1.5) {
    float spill = max(c.b - (c.r * 0.5 + c.g * 0.5), 0.0);
    c.b = max(c.b - spill * u_despill, 0.0);
  }
  frag_color = vec4(clamp(c, 0.0, 1.0) * alpha, alpha);
}
