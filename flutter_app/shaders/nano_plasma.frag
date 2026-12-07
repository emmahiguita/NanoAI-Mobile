#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uEnergy;
uniform vec2 uDir;
uniform float uMorph;

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
  float value = 0.0;
  float amp = 0.5;
  mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
  for (int i = 0; i < 3; i++) {
    value += amp * noise(p);
    p = rot * p * 2.05 + vec2(1.7, 9.2);
    amp *= 0.5;
  }
  return value;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 p = uv * 2.0 - 1.0;
  float r = length(p);
  if (r > 1.02) {
    fragColor = vec4(0.0);
    return;
  }

  float energy = clamp(uEnergy, 0.0, 1.0);
  vec2 flow = uDir * (0.45 * energy) + vec2(0.18, -0.14) * uTime;

  float n1 = fbm(p * 2.6 - flow);
  float n2 = fbm(p * 4.4 + vec2(n1 * 1.4, -n1 * 1.1) + uTime * 0.25);
  float plasma = smoothstep(0.32, 0.88, n2);

  // Corriente óptica concentrada en el anillo de membrana (nunca invade el rostro).
  float ring = smoothstep(0.42, 0.84, r) * (1.0 - smoothstep(0.88, 1.0, r));
  float rim = pow(clamp(r, 0.0, 1.0), 3.0) * (1.0 - smoothstep(0.92, 1.01, r));

  vec3 pearl = vec3(0.96, 0.98, 1.00);
  vec3 cyanTint = vec3(0.66, 0.88, 1.00);
  vec3 col = mix(pearl, cyanTint, plasma * 0.55 + energy * 0.25);

  float intensity = (plasma * ring * (0.20 + 0.45 * energy)) +
                    (rim * (0.28 + 0.34 * uMorph));
  float alpha = clamp(intensity, 0.0, 0.72);

  // Salida premultiplicada obligatoria para Impeller / Skia.
  fragColor = vec4(col * alpha, alpha);
}
