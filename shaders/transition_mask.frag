// How much of the outgoing clip each pixel shows during a transition, for
// the preview's ShaderMask: alpha 1 is the outgoing clip, 0 the incoming.
// Each formula is FFmpeg xfade's (libavfilter/vf_xfade.c, LGPL), checked
// pixel by pixel against FFmpeg in test/media/transition_test.dart.
#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 u_size;
// TransitionMask.id in lib/features/editor/transition_shader.dart.
uniform float u_type;
// xfade's progress: 1 when the transition starts, 0 when it ends.
uniform float u_p;

out vec4 frag_color;

const float PI = 3.14159265;

float ss(float e0, float e1, float x) {
  float t = clamp((x - e0) / (e1 - e0), 0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

float slice(float pos, float p) {
  float s = ss(-0.5, 0.0, pos - p * 1.5);
  return s <= fract(10.0 * pos) ? 1.0 : 0.0;
}

float weight(int type, vec2 c) {
  float x = c.x, y = c.y, W = u_size.x, H = u_size.y, p = u_p;
  float z = length(u_size * 0.5);
  float d = length(c - u_size * 0.5);
  if (type == 0) return ss(0.0, 1.0, d / z + (p - 0.5) * 3.0);  // circleopen
  if (type == 1) return 1.0 - ss(0.0, 1.0, d / z + (0.5 - p) * 3.0);  // circleclose
  if (type == 2) return x > floor(W * (1.0 - p)) ? 1.0 : 0.0;  // wiperight
  if (type == 3) return y > floor(H * p) ? 0.0 : 1.0;  // wipeup
  if (type == 4) return y > floor(H * (1.0 - p)) ? 1.0 : 0.0;  // wipedown
  if (type == 5) return 1.0 - ss(0.0, 1.0, 1.0 + x / W - p * 2.0);  // smoothleft
  if (type == 6) return 1.0 - ss(0.0, 1.0, 1.0 + (W - 1.0 - x) / W - p * 2.0);
  if (type == 7) return 1.0 - ss(0.0, 1.0, 1.0 + y / H - p * 2.0);  // smoothup
  if (type == 8) return 1.0 - ss(0.0, 1.0, 1.0 + (H - 1.0 - y) / H - p * 2.0);
  if (type == 9) {  // radial
    float s = atan(x - W / 2.0, y - H / 2.0) - (p - 0.5) * (PI * 2.5);
    return 1.0 - ss(0.0, 1.0, s);
  }
  if (type == 10) {  // diagbr
    return 1.0 - ss(0.0, 1.0, 1.0 + (W - 1.0 - x) / W * (H - 1.0 - y) / H - p * 2.0);
  }
  if (type == 11) return slice(x / W, p);  // hlslice
  if (type == 12) return slice((H - 1.0 - y) / H, p);  // vdslice
  if (type == 13) return 1.0 - ss(0.0, 1.0, 2.0 - abs((y - H / 2.0) / (H / 2.0)) - p * 2.0);
  if (type == 14) return 1.0 - ss(0.0, 1.0, 2.0 - abs((x - W / 2.0) / (W / 2.0)) - p * 2.0);
  return 1.0;
}

void main() {
  // xfade works on whole pixels, numbered from 0.
  vec2 c = floor(FlutterFragCoord().xy);
  frag_color = vec4(weight(int(u_type + 0.5), c));
}
