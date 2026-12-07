#version 460 core
#include <flutter/runtime_effect.glsl>

// Orden exacto de los uniformes Dart.
uniform vec2 uResolution;
uniform float uTime;
uniform float uEnergy;
uniform float uBurst;

out vec4 fragColor;

float hash21(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2d(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);

  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));

  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uResolution, vec2(1.0));
  vec2 p = uv - 0.5;

  float radius = length(p);
  float angle = atan(p.y, p.x);

  // Corrientes de plasma orgánico.
  float n = noise2d(p * 11.0 + vec2(uTime * 0.27, -uTime * 0.21));
  float secondary = noise2d(p * 24.0 + vec2(-uTime * 0.13, uTime * 0.18));
  float waves = sin(angle * 5.0 - uTime * 3.1 + n * 3.0);
  float flow = 0.55 + 0.30 * waves + 0.15 * secondary;

  // Franja exterior: evita colorear el rostro.
  float outer = smoothstep(0.31, 0.41, radius);
  float rim = exp(-pow((radius - 0.415) * 30.0, 2.0));

  float intensity = 0.025 + 0.11 * uEnergy + 0.11 * uBurst;
  float alpha = clamp((outer * flow + rim * 0.8) * intensity, 0.0, 0.24);

  // Blanco perlado con reflejo lavanda tenue; conserva el color del plumaje.
  vec3 color = mix(
    vec3(0.99, 0.98, 1.00),
    vec3(0.91, 0.88, 0.98),
    0.25 * n
  );

  // Alfa premultiplicado exigido por Flutter Impeller / Skia.
  fragColor = vec4(color * alpha, alpha);
}
