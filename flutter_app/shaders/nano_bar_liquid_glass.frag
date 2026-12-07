#include <flutter/runtime_effect.glsl>

// nano_bar_liquid_glass.frag
// Shader GPU Liquid Glass para la cápsula de navegación: SDF exacto de cápsula
// fusionado con el orbe del búho FAB mediante SDF Smooth Union (smin), bisel
// iluminado, reflejo Fresnel neutro y ondas elásticas reactivas al tacto y giroscopio.

uniform vec2 uSize;
uniform float uRadius;
uniform float uTime;
uniform vec2 uTilt;
uniform vec2 uTouch;   // UV normalizado [0..1] del punto de toque/arrastre
uniform float uDeform; // 0..1 intensidad elástica de deformación de la barra
uniform float uDark;
uniform vec3 uAccent;

out vec4 fragColor;

// Distancia con signo (SDF) a un rectángulo redondeado centrado en 0.
float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

// Unión suave polinomial (SDF Smooth Minimum) para fusionar barra y mascota.
float smoothUnion(float a, float b, float k) {
    k = max(k, 0.0001);
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// Campo SDF unificado: cápsula de navegación + orbe del búho FAB en el extremo derecho.
float sdDockUnion(vec2 p, vec2 halfSize, float rad, float deform) {
    float boxD = sdRoundedBox(p, halfSize, rad);
    float owlR = min(halfSize.y * 0.86, 23.0);
    vec2 owlCenter = vec2(halfSize.x - owlR - 6.0, 0.0);
    float owlD = length(p - owlCenter) - owlR;
    float k = mix(8.0, 16.0, deform);
    return smoothUnion(boxD, owlD, k);
}

void main() {
    vec2 frag = FlutterFragCoord().xy;
    vec2 size = max(uSize, vec2(1.0));
    vec2 uv = frag / size;
    vec2 halfSize = size * 0.5;
    vec2 p = frag - halfSize;
    float rad = min(uRadius, min(halfSize.x, halfSize.y));

    float d = sdDockUnion(p, halfSize, rad, uDeform);
    if (d > 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    // Gradiente del SDF unificado para normal 3D real del bisel y del menisco líquido.
    float eps = 1.2;
    vec2 grad = normalize(vec2(
        sdDockUnion(p + vec2(eps, 0.0), halfSize, rad, uDeform) -
        sdDockUnion(p - vec2(eps, 0.0), halfSize, rad, uDeform),
        sdDockUnion(p + vec2(0.0, eps), halfSize, rad, uDeform) -
        sdDockUnion(p - vec2(0.0, eps), halfSize, rad, uDeform)
    ) + vec2(1e-5));

    float rimWidth = max(10.0, min(halfSize.y * 0.45, 22.0));
    float edgeT = clamp(-d / rimWidth, 0.0, 1.0);
    float bevel = pow(1.0 - edgeT, 2.2);

    // Onda líquida de deformación irradiando desde el toque/arrastre.
    vec2 aspectUv = (uv - uTouch) * vec2(size.x / max(size.y, 1.0), 1.0);
    float distTouch = length(aspectUv);
    float ripple = sin(distTouch * 16.0 - uTime * 7.5) * exp(-distTouch * 2.4) * uDeform;

    // Normal 3D refractiva combinando bisel curvo + onda líquida + giroscopio.
    vec3 N = normalize(vec3(
        grad.x * bevel * 0.95 + ripple * 0.45,
        grad.y * bevel * 0.95 + ripple * 0.45,
        max(0.22, sqrt(max(0.04, 1.0 - bevel * bevel * 0.85)))
    ));

    vec3 L1 = normalize(vec3(-0.35 + uTilt.x * 0.85 + sin(uTime * 0.5) * 0.18,
                             -0.75 + uTilt.y * 0.65, 0.88));
    vec3 L2 = normalize(vec3(0.45 - uTilt.x * 0.65, 0.65 - uTilt.y * 0.55, 0.72));
    vec3 V = vec3(0.0, 0.0, 1.0);

    float fresnel = pow(1.0 - max(dot(N, V), 0.0), 2.4);
    float spec1 = pow(max(dot(N, normalize(L1 + V)), 0.0), 22.0);
    float spec2 = pow(max(dot(N, normalize(L2 + V)), 0.0), 14.0);

    float luminance = dot(uAccent, vec3(0.2126, 0.7152, 0.0722));
    vec3 tint = vec3(mix(0.96, 1.0, clamp(luminance, 0.0, 1.0)));

    float touchGlow = exp(-distTouch * 3.2) * uDeform * 0.42;
    float edgeLine = smoothstep(2.4, 0.0, abs(d + 0.9)) * (0.45 + 0.45 * fresnel + 0.35 * uDeform);

    float intensity = bevel * (0.24 + 0.34 * uDeform) * fresnel +
        (spec1 * 0.58 + spec2 * 0.28) * (0.35 + 0.65 * bevel) +
        touchGlow + edgeLine + abs(ripple) * 0.22;

    float maxAlpha = uDark > 0.5 ? 0.22 : 0.30;
    float alpha = clamp(intensity * (uDark > 0.5 ? 0.30 : 0.38), 0.0, maxAlpha) *
        smoothstep(0.8, -0.8, d);
    fragColor = vec4(tint * alpha, alpha);
}
