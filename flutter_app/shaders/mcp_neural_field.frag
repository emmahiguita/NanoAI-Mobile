#include <flutter/runtime_effect.glsl>

// mcp_neural_field.frag
// Atmósfera de observatorio neuronal 3D: halo focal, anillos sutiles de órbita,
// 3 planos de micro-estrellas sub-píxel y onda cromática del tema Nano activo.

uniform vec2 uSize;
uniform float uTime;
uniform float uEnergy;
uniform vec2 uFocusUv;
uniform vec2 uShockUv;
uniform float uShockProgress;
uniform vec3 uAccent;
uniform vec3 uSecondary;
uniform float uIsDark;
uniform vec2 uCameraTilt;
uniform float uZoom;

out vec4 fragColor;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float starPlane(vec2 aspUv, float aspect, float density, float parallaxScale, float threshold, float size, float zoomScale) {
    vec2 center = vec2(aspect * 0.5, 0.5);
    vec2 zoomed = (aspUv - center) / zoomScale + center;
    vec2 p = (zoomed + uCameraTilt * parallaxScale) * density;
    vec2 id = floor(p);
    vec2 f = fract(p) - 0.5;
    float seed = hash21(id);
    if (seed < threshold) return 0.0;
    vec2 jitter = (vec2(hash21(id + 11.3), hash21(id + 47.9)) - 0.5) * 0.68;
    float d = length(f - jitter);
    float twinkle = 0.76 + 0.24 * sin(uTime * 1.4 + seed * 6.2831);
    return smoothstep(size, size * 0.08, d) * twinkle;
}

void main() {
    vec2 px = FlutterFragCoord().xy;
    vec2 safeSize = max(uSize, vec2(1.0));
    vec2 uv = px / safeSize;
    float aspect = safeSize.x / safeSize.y;
    vec2 aspUv = vec2(uv.x * aspect, uv.y);
    float zoomT = clamp((uZoom - 0.25) / 3.2, 0.0, 1.0);
    float zoomScale = mix(0.82, 1.38, zoomT);

    // 1. Halo focal sedoso y dos anillos discretos de observatorio alrededor del núcleo
    float focusDist = length((uv - uFocusUv) * vec2(aspect, 1.0));
    float haloDist = focusDist / mix(0.88, 1.24, zoomT);
    float breath = 0.88 + 0.12 * sin(uTime * 0.9);
    float halo = exp(-haloDist * 2.8) * (0.42 + 0.58 * uEnergy) * breath;

    float zoomRing = mix(0.86, 1.24, zoomT);
    float ring1 = exp(-pow((focusDist - 0.18 * zoomRing) * 240.0, 2.0));
    float ring2 = exp(-pow((focusDist - 0.33 * zoomRing) * 240.0, 2.0));

    // 2. Tres planos Z nítidos de micro-estrellas puntuales sub-píxel
    float farStars = starPlane(aspUv, aspect, 24.0, 0.025, 0.80, 0.018, mix(1.0, zoomScale, 0.35));
    float midStars = starPlane(aspUv, aspect, 16.0, 0.058, 0.85, 0.022, mix(1.0, zoomScale, 0.65));
    float nearStars = starPlane(aspUv, aspect, 11.0, 0.110, 0.90, 0.028, zoomScale);
    float starWeight = farStars * 0.28 + midStars * 0.42 + nearStars * 0.62;

    // 3. Anillo óptico de telemetría real con doble onda cromática del tema
    float shockOuter = 0.0;
    float shockInner = 0.0;
    if (uShockProgress > 0.001 && uShockProgress < 1.0) {
        float sDist = length((uv - uShockUv) * vec2(aspect, 1.0));
        float radius = uShockProgress * 0.56 * mix(0.85, 1.18, zoomT);
        float d1 = (sDist - radius) * 34.0;
        float d2 = (sDist - (radius - 0.012)) * 38.0;
        float fade = 1.0 - uShockProgress;
        shockOuter = exp(-(d1 * d1)) * fade;
        shockInner = exp(-(d2 * d2)) * fade * 0.85;
    }

    bool dark = uIsDark > 0.5;
    vec3 accent = clamp(uAccent, 0.0, 1.0);
    vec3 secondary = clamp(uSecondary, 0.0, 1.0);

    vec3 haloColor = dark ? mix(accent, secondary, 0.28) : accent;
    vec3 starColor = dark ? mix(vec3(0.92, 0.95, 1.0), accent, 0.22) : mix(accent, secondary, 0.45);

    float haloA = halo * (dark ? 0.22 : 0.10);
    float ringA = (ring1 + ring2 * 0.72) * (dark ? 0.045 : 0.030);
    float starA = starWeight * (dark ? 0.48 : 0.16);
    float shockOuterA = shockOuter * (dark ? 0.26 : 0.18);
    float shockInnerA = shockInner * (dark ? 0.22 : 0.14);

    vec3 premulRgb = haloColor * (haloA + ringA)
        + starColor * starA
        + secondary * shockOuterA
        + accent * shockInnerA;

    float rawA = haloA + ringA + starA + shockOuterA + shockInnerA;
    float maxAlpha = dark ? 0.36 : 0.18;
    float outA = min(rawA, maxAlpha);
    float scaleA = rawA > 0.0001 ? (outA / rawA) : 0.0;
    premulRgb = min(clamp(premulRgb * scaleA, 0.0, 1.0), vec3(outA));

    // Impeller requiere alfa pre-multiplicada exacta: C_premul = C_puro * outA
    fragColor = vec4(premulRgb, outA);
}
