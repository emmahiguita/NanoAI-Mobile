#include <flutter/runtime_effect.glsl>

// nano_owl_liquid_water.frag
// Efecto iOS Liquid Glass transparente profesional para la membrana del búho FAB:
// centro fundido con el plumaje del rostro, cuerpo exterior de vidrio líquido
// translúcido con ondas capilares (gradiente analítico de 1 sola evaluación),
// doble reflejo especular tipo cúpula iOS y filo Fresnel prismático.

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uVel;
uniform float uEnergy;
uniform float uDark;
uniform float uMode; // Reservado para compatibilidad de índices de uniformes.
uniform sampler2D uFeatherTex;

out vec4 fragColor;

// Devuelve vec3(grad.x, grad.y, height) en 1 sola evaluación analítica (ahorra ~40% ALU en Mali-G57).
vec3 waterField(vec2 p, float t, vec2 vel, float energy) {
    float speed = length(vel);
    vec2 dir = speed > 0.01 ? vel / speed : vec2(0.707, -0.707);
    vec2 perp = vec2(-dir.y, dir.x);
    float along = dot(p, dir);
    float across = dot(p, perp);
    float amp = 0.014 + 0.032 * energy;

    float inner = across * 4.0 + t * 1.2;
    float p1 = along * 7.5 - t * (2.4 + 4.0 * energy) + sin(inner);
    float p2 = across * 9.5 + t * 1.9 + along * 3.2;

    float h = (sin(p1) * 0.60 + cos(p2) * 0.40) * amp;
    float c1 = cos(p1) * 0.60;
    float s2 = -sin(p2) * 0.40;
    float dAlong = (c1 * 7.5 + s2 * 3.2) * amp;
    float dAcross = (c1 * (4.0 * cos(inner)) + s2 * 9.5) * amp;
    vec2 grad = -(dir * dAlong + perp * dAcross) * 0.024;
    return vec3(grad, h);
}

void main() {
    vec2 frag = FlutterFragCoord().xy;
    // Compensa el lienzo ampliado (1.24 / 1.12) para dar margen al halo blanco exterior sin recortes.
    vec2 uv = ((frag / max(uSize, vec2(1.0))) * 2.0 - 1.0) * 1.1071428;
    float r = length(uv);
    float ang = atan(uv.y, uv.x);

    float motion = smoothstep(0.06, 0.95, uEnergy);
    vec3 wf = waterField(uv, uTime, uVel, motion);
    vec2 grad = wf.xy;
    float h = wf.z;
    vec3 waveN = normalize(vec3(grad.x * 16.0, grad.y * 16.0, 1.0));

    // Silueta líquida aerodinámica: esfera cristalina en reposo → squircle fluido al moverse.
    float squircleP = mix(2.0, 2.65, motion);
    float superR = pow(
        pow(abs(uv.x) + 1e-5, squircleP) + pow(abs(uv.y) + 1e-5, squircleP),
        1.0 / squircleP
    );

    float speed = length(uVel);
    vec2 dir = speed > 0.01 ? uVel / speed : vec2(0.0, -1.0);
    float align = dot(uv / max(r, 1e-4), dir);

    float lobeAmp = 0.008 + 0.044 * motion;
    float lobes =
        sin(2.0 * ang + uTime * 2.0) * (lobeAmp * 0.6) +
        cos(3.0 * ang - uTime * 2.5) * (lobeAmp * 0.4);

    float dropTail = 0.14 * motion * pow(max(0.0, -align), 2.5);
    float nosePull = 0.055 * motion * max(0.0, align);

    float targetR = mix(r, superR, 0.55 * motion) - lobes - dropTail - nosePull - h * (0.25 + 0.95 * motion);
    float radialScale = targetR / max(r, 1e-4);
    vec2 warped = uv * radialScale * (1.04 + 0.06 * motion);
    float wr = length(warped);
    if (wr > 1.12) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 elasticShift = -uVel * (0.048 * motion) * smoothstep(0.0, 0.85, r);
    vec2 sampleUv = (warped + elasticShift + grad * (0.4 + 2.0 * motion)) * 0.5 + 0.5;
    float inBounds =
        step(0.002, sampleUv.x) * step(sampleUv.x, 0.998) *
        step(0.002, sampleUv.y) * step(sampleUv.y, 0.998);
    vec4 tex = texture(uFeatherTex, clamp(sampleUv, 0.002, 0.998));
    // Despremultiplica tex.rgb para eliminar el halo gris oscuro en los bordes de alpha suave.
    vec3 texStraight = tex.a > 0.02 ? min(tex.rgb / tex.a, vec3(1.0)) : vec3(1.0);
    float featherMask = tex.a * inBounds * (1.0 - smoothstep(0.84, 0.98, wr));

    float domeZ = sqrt(max(0.02, 1.0 - min(wr * wr, 0.98)));
    vec3 domeN = normalize(vec3(warped * 0.85, domeZ));
    vec3 N = normalize(mix(domeN, waveN, 0.34 + 0.30 * motion));

    vec3 L1 = normalize(vec3(-0.46 + uVel.x * 0.42, -0.68 + uVel.y * 0.42, 0.88));
    vec3 L2 = normalize(vec3(0.52 - uVel.x * 0.35, 0.62 - uVel.y * 0.35, 0.72));
    vec3 V = vec3(0.0, 0.0, 1.0);

    float fresnel = pow(1.0 - max(dot(N, V), 0.0), 2.1);
    float specTop = pow(max(dot(N, normalize(L1 + V)), 0.0), 26.0);
    float specBot = pow(max(dot(N, normalize(L2 + V)), 0.0), 14.0);

    // Luz blanca orgánica acoplada al flujo de las ondas y la geometría deformada de la membrana.
    float flowSweep = 0.5 + 0.5 * sin(ang * 2.0 - uTime * 1.9 + dot(warped, uVel) * 3.0);
    float rippleBoost = clamp(abs(h) * 26.0 + fresnel * 0.65, 0.0, 1.0);
    float rimBand = smoothstep(0.68, 0.87, wr) * (1.0 - smoothstep(0.89, 1.08, wr));
    float outerAura = exp(-pow(max(0.0, wr - 0.84) / 0.14, 2.0)) * (1.0 - smoothstep(0.96, 1.11, wr));

    float innerSolid = 1.0 - smoothstep(0.52, 0.82, wr);
    float coreAlpha = featherMask * mix(uDark > 0.5 ? 0.38 : 0.48, 0.88, innerSolid);
    float lightAlpha = (rimBand * (0.70 + 0.25 * flowSweep) + outerAura * (0.45 + 0.30 * rippleBoost))
        * (uDark > 0.5 ? 0.52 : 0.86);
    float finalAlpha = clamp(max(coreAlpha, lightAlpha), 0.0, 0.94);
    if (finalAlpha < 0.003) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 cleanFeather = mix(texStraight, vec3(1.0), smoothstep(0.56, 0.88, wr) * 0.88);
    vec3 whiteLumen = vec3(0.985, 0.992, 1.0) + vec3(0.015) * flowSweep;
    vec3 glassColor = mix(cleanFeather, whiteLumen, smoothstep(0.64, 0.92, wr))
        + vec3(1.0) * (specTop * 0.30 + specBot * 0.16);
    fragColor = vec4(clamp(glassColor, 0.0, 1.0) * finalAlpha, finalAlpha);
}
