// Every pixel step of the visual effects, for the preview. The order and
// formulas follow lib/domain/visual_effect.dart and match the export's
// FFmpeg filters (lib/media/export_builder.dart); test/media/
// visual_effect_test.dart checks them against FFmpeg.
#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

// Set by the engine for ImageFilter.shader; set by hand otherwise.
uniform vec2 u_size;
// Seconds from the start of the effect clip.
uniform float u_time;
// Color matrix rows: r, g, b coefficients and the offset in 0-1 units.
uniform vec4 u_mr;
uniform vec4 u_mg;
uniform vec4 u_mb;
// Shake mode (0 none, 1 smooth, 2 jitter), amount, Hz.
uniform vec4 u_shake;
// Mirror (0 none, 1 horizontal, 2 vertical, 3 quad), pixel block share,
// RGB split share, posterize levels.
uniform vec4 u_geo;
// Flicker, strobe, strobe Hz, hue turns per second.
uniform vec4 u_light;
// Grain (FFmpeg noise units), vignette angle, scanline spacing share,
// scanline darkness.
uniform vec4 u_tex;
uniform float u_scratch;

uniform sampler2D u_texture;

out vec4 frag_color;

const float PI = 3.14159265;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 shakeOffset(float t) {
  float f = u_shake.z;
  if (u_shake.x < 1.5) {
    return vec2(
      0.6 * sin(2.0 * PI * f * t) + 0.4 * sin(2.0 * PI * 1.7 * f * t + 1.3),
      0.6 * sin(2.0 * PI * 1.3 * f * t + 0.7) + 0.4 * sin(2.0 * PI * 2.1 * f * t + 2.1));
  }
  float n = floor(f * t);
  if (fract(n * 0.7548777) >= 0.45) return vec2(0.0);
  return vec2(2.0 * fract(n * 0.618034) - 1.0, fract(n * 0.4142136) - 0.5);
}

// Output pixel -> source color, undoing mirror, then shake.
vec3 unmoved(vec2 p) {
  float m = u_geo.x;
  if ((m > 0.5 && m < 1.5) || m > 2.5) {
    if (p.x >= u_size.x * 0.5) p.x = u_size.x - p.x;
  }
  if (m > 1.5) {
    if (p.y >= u_size.y * 0.5) p.y = u_size.y - p.y;
  }
  if (u_shake.x > 0.5) {
    float a = u_shake.y;
    float z = 1.0 + 2.0 * a;
    vec2 origin = u_size * (z - 1.0) * 0.5 + a * u_size * shakeOffset(u_time);
    p = (p + origin) / z;
  }
  p = clamp(p, vec2(0.5), u_size - 0.5);
  vec4 c = texture(u_texture, p / u_size);
  return c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
}

// Output pixel -> source color: with pixelate, the mean of its block
// (FFmpeg's pixelize averages), from a 4 x 4 grid of samples; blocks at
// the right and bottom edges are cut short, as there.
vec3 sourceAt(vec2 p) {
  float b = floor(u_geo.y * u_size.x + 0.5);
  if (b < 2.0) return unmoved(p);
  vec2 lo = floor(p / b) * b;
  vec2 span = min(lo + b, u_size) - lo;
  vec3 sum = vec3(0.0);
  for (int i = 0; i < 4; i++) {
    for (int j = 0; j < 4; j++) {
      sum += unmoved(lo + (vec2(float(i), float(j)) + 0.5) / 4.0 * span);
    }
  }
  return sum / 16.0;
}

void main() {
  vec2 coord = FlutterFragCoord().xy;

  // RGB split: red from the left, blue from the right.
  float s = floor(u_geo.z * u_size.x + 0.5);
  vec3 c = sourceAt(coord);
  if (s >= 1.0) {
    c.r = sourceAt(coord - vec2(s, 0.0)).r;
    c.b = sourceAt(coord + vec2(s, 0.0)).b;
  }

  c = clamp(vec3(
    dot(u_mr.xyz, c) + u_mr.w,
    dot(u_mg.xyz, c) + u_mg.w,
    dot(u_mb.xyz, c) + u_mb.w), 0.0, 1.0);

  float levels = u_geo.w;
  if (levels > 1.5) {
    c = floor(c * 255.0 * levels / 256.0) * 255.0 / (levels - 1.0) / 255.0;
  }

  // Hue spin, turning the chroma as FFmpeg's hue filter does.
  if (u_light.w > 0.0) {
    float ang = 2.0 * PI * u_light.w * u_time;
    float y = dot(c, vec3(0.299, 0.587, 0.114));
    float u = dot(c, vec3(-0.168736, -0.331264, 0.5));
    float v = dot(c, vec3(0.5, -0.418688, -0.081312));
    float cs = cos(ang), sn = sin(ang);
    float u2 = u * cs - v * sn;
    float v2 = u * sn + v * cs;
    c = clamp(vec3(y + 1.402 * v2, y - 0.344136 * u2 - 0.714136 * v2, y + 1.772 * u2), 0.0, 1.0);
  }

  float bright = u_light.x * (
      0.6 * sin(2.0 * PI * 7.3 * u_time) + 0.4 * sin(2.0 * PI * 13.7 * u_time));
  if (u_light.z > 0.0 && fract(u_time * u_light.z) < 0.2) bright += u_light.y;
  c += bright;

  if (u_tex.x > 0.0) {
    float frame = floor(u_time * 30.0);
    float g = hash(coord + vec2(frame * 1.37, frame * 2.11)) - 0.5;
    c += g * 2.0 * u_tex.x / 255.0 * 0.6;
  }

  if (u_tex.y > 0.0) {
    float dmax = length(u_size * 0.5);
    float v = cos(u_tex.y * length(coord - u_size * 0.5) / dmax);
    c *= v * v * v * v;
  }

  if (u_tex.z > 0.0 && u_tex.w > 0.0) {
    // A multiple of 4, so lines and gaps fall on whole 2 x 2 chroma blocks
    // of the exported video.
    float spacing = 4.0 * max(1.0, floor(u_tex.z * u_size.y / 4.0 + 0.5));
    float thick = spacing / 2.0;
    if (mod(floor(coord.y), spacing) < thick) c *= 1.0 - u_tex.w;
  }

  if (u_scratch > 0.0) {
    float n = floor(u_time * 12.0);
    if (fract(n * 0.7548777) < 0.35) {
      float x = fract(n * 0.618034) * u_size.x;
      float w = max(2.0, floor(u_size.x / 360.0 + 0.5));
      if (coord.x >= x && coord.x < x + w) c = mix(c, vec3(1.0), u_scratch);
    }
  }

  frag_color = vec4(clamp(c, 0.0, 1.0), 1.0);
}
