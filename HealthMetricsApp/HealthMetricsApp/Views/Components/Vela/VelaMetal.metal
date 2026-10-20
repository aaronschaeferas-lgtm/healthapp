// Flüssiges Metall als SwiftUI-Shader (ShapeStyle) für `VelaMetalBorder`.
//
// Portierung des Fragment-Shaders „liquidMetal“ aus Paper Shaders (https://github.com/paper-design/shaders),
// Copyright (c) Paper Design, Inc., lizenziert unter der Apache License, Version 2.0
// (http://www.apache.org/licenses/LICENSE-2.0). Änderungen gegenüber dem Original: nach Metal Shading Language
// übertragen, nur der Füll-Modus (shape 0, ohne Bildmaske), feste Werte für distortion/contour/angle,
// Ableitungen (fwidth) durch Konstanten ersetzt, Koordinaten aus dem Ausschnitt-Modell von metal-fx 2.0.11
// (MIT License, Copyright (c) Jakub Antalik) berechnet.

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

namespace velametal {

constant float PI = 3.14159265358979323846;
/// Virtuelle Kantenlänge des quadratischen Metall-Bilds in Pixeln (metal-fx: 96 pt × 2).
constant float CANVAS = 192.0;
/// Ersatz für fwidth(): Breite eines Pixels im Metall-Bild, leicht weichgezeichnet.
constant float AA = 1.5 / CANVAS;

inline float glslMod(float x, float y) { return x - y * floor(x / y); }
inline float3 glslMod(float3 x, float y) { return x - y * floor(x / y); }
inline float3 permute(float3 x) { return glslMod(((x * 34.0) + 1.0) * x, 289.0); }

inline float snoise(float2 v) {
    const float4 C = float4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
    float2 i = floor(v + dot(v, C.yy));
    float2 x0 = v - i + dot(i, C.xx);
    float2 i1 = (x0.x > x0.y) ? float2(1.0, 0.0) : float2(0.0, 1.0);
    float4 x12 = x0.xyxy + C.xxzz;
    x12.xy -= i1;
    i = float2(glslMod(i.x, 289.0), glslMod(i.y, 289.0));
    float3 p = permute(permute(i.y + float3(0.0, i1.y, 1.0)) + i.x + float3(0.0, i1.x, 1.0));
    float3 m = max(0.5 - float3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
    m = m * m;
    m = m * m;
    float3 x = 2.0 * fract(p * C.www) - 1.0;
    float3 h = abs(x) - 0.5;
    float3 ox = floor(x + 0.5);
    float3 a0 = x - ox;
    m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
    float3 g;
    g.x = a0.x * x0.x + h.x * x0.y;
    g.yz = a0.yz * x12.xz + h.yz * x12.yw;
    return 130.0 * dot(m, g);
}

/// Wie GLSL `mat2(cos, sin, -sin, cos) * uv`.
inline float2 rotate(float2 uv, float th) {
    float c = cos(th);
    float s = sin(th);
    return float2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
}

inline float colorChanges(float c1, float c2, float stripe, float3 w, float blur, float bump, float tint, float tintAlpha) {
    float ch = mix(c2, c1, smoothstep(0.0, 2.0 * blur, stripe));
    float border = w[0];
    ch = mix(ch, c2, smoothstep(border, border + 2.0 * blur, stripe));
    border = w[0] + 0.4 * (1.0 - bump) * w[1];
    ch = mix(ch, c1, smoothstep(border, border + 2.0 * blur, stripe));
    border = w[0] + 0.5 * (1.0 - bump) * w[1];
    ch = mix(ch, c2, smoothstep(border, border + 2.0 * blur, stripe));
    border = w[0] + w[1];
    ch = mix(ch, c1, smoothstep(border, border + 2.0 * blur, stripe));
    float gradientT = (stripe - w[0] - w[1]) / w[2];
    float gradient = mix(c1, c2, smoothstep(0.0, 1.0, gradientT));
    ch = mix(ch, gradient, smoothstep(border, border + 0.5 * blur, stripe));
    // Tönung per Farbig-Nachbelichten, wie im Original.
    ch = mix(ch, 1.0 - min(1.0, (1.0 - ch) / max(tint, 0.0001)), tintAlpha);
    return ch;
}

} // namespace velametal

/// - position: Punkt in der Form (pt), `size`: Größe der Form, `crop`: Anteil des Metall-Bilds, den die Form zeigt
///   (metal-fx: Breite/140, Höhe/40, geteilt durch die Ausschnitt-Skala, höchstens 1).
/// - time: Sekunden × Tempo des Presets; `tint`: Tönung (rgb) mit Stärke in `a`.
/// - opacity: Stärke × Deckkraft des Presets.
[[ stitchable ]] half4 velaLiquidMetal(float2 position, float2 size, float2 crop, float time, float4 tint,
                                       float shiftRed, float shiftBlue, float repetition, float softness, float opacity) {
    using namespace velametal;

    const float distortion = 0.1;
    const float contourParam = 0.4;
    const float angleParam = 90.0;

    float t = 0.3 * (time + 2.8);

    // Lage im quadratischen Metall-Bild (0…1, y nach unten), mittig ausgeschnitten.
    float2 local = position / max(size, float2(1.0));
    float2 uv = 0.5 + (local - 0.5) * crop;
    // GL-Koordinate des Originals (y nach oben, Mitte 0).
    float2 responsiveUV = float2(uv.x - 0.5, 0.5 - uv.y);

    float cycleWidth = repetition;

    float2 rotatedUV = uv - float2(0.5);
    float angle = (-angleParam + 70.0) * PI / 180.0;
    float cosA = cos(angle);
    float sinA = sin(angle);
    rotatedUV = float2(rotatedUV.x * cosA - rotatedUV.y * sinA, rotatedUV.x * sinA + rotatedUV.y * cosA) + float2(0.5);

    // Füll-Modus (shape 0): Kanten des Bilds werden dunkler.
    float2 borderUV = responsiveUV + 0.5;
    float2 mask = min(borderUV, 1.0 - borderUV);
    float2 thickness = min(250.0 / float2(CANVAS), float2(0.5));
    float maskX = pow(smoothstep(0.0, thickness.x, mask.x), 0.25);
    float maskY = pow(smoothstep(0.0, thickness.y, mask.y), 0.25);
    float edge = clamp(1.0 - maskX * maskY, 0.0, 1.0);
    uv = responsiveUV + 0.5;
    uv.y = 1.0 - uv.y;
    cycleWidth *= 2.0;

    edge = mix(smoothstep(0.9 - 2.0 * AA, 0.9, edge), edge, smoothstep(0.0, 0.4, contourParam));
    float alpha = 1.0 - smoothstep(0.9 - 2.0 * AA, 0.9, edge);
    edge = 1.2 * edge;

    float diagBLtoTR = rotatedUV.x - rotatedUV.y;
    float diagTLtoBR = rotatedUV.x + rotatedUV.y;

    float3 color1 = float3(0.98, 0.98, 1.0);
    float3 color2 = float3(0.1, 0.1, 0.1 + 0.1 * smoothstep(0.7, 1.3, diagTLtoBR));

    float2 gradUV = uv - 0.5;
    float dist = length(gradUV + float2(0.0, 0.2 * diagBLtoTR));
    gradUV = rotate(gradUV, (0.25 - 0.2 * diagBLtoTR) * PI);
    float direction = gradUV.x;

    float bump = pow(1.8 * dist, 1.2);
    bump = 1.0 - bump;
    bump *= pow(max(uv.y, 0.0), 0.3);

    float thinStrip1Ratio = 0.12 / cycleWidth * (1.0 - 0.4 * bump);
    float thinStrip2Ratio = 0.07 / cycleWidth * (1.0 + 0.4 * bump);
    float wideStripRatio = 1.0 - thinStrip1Ratio - thinStrip2Ratio;
    float thinStrip1Width = cycleWidth * thinStrip1Ratio;
    float thinStrip2Width = cycleWidth * thinStrip2Ratio;

    float noise = snoise(uv - t);
    edge += (1.0 - edge) * distortion * noise;

    direction += diagBLtoTR;
    direction -= 2.0 * noise * diagBLtoTR * (smoothstep(0.0, 1.0, edge) * (1.0 - smoothstep(0.0, 1.0, edge)));
    direction *= mix(1.0, 1.0 - edge, smoothstep(0.5, 1.0, contourParam));
    direction -= 1.7 * edge * smoothstep(0.5, 1.0, contourParam);
    direction += 0.2 * pow(contourParam, 4.0) * (1.0 - smoothstep(0.0, 1.0, edge));

    bump *= clamp(pow(max(uv.y, 0.0), 0.1), 0.3, 1.0);
    direction *= (0.1 + (1.1 - edge) * bump);
    direction *= (0.4 + 0.6 * (1.0 - smoothstep(0.5, 1.0, edge)));
    direction += 0.18 * (smoothstep(0.1, 0.2, uv.y) * (1.0 - smoothstep(0.2, 0.4, uv.y)));
    direction += 0.03 * (smoothstep(0.1, 0.2, 1.0 - uv.y) * (1.0 - smoothstep(0.2, 0.4, 1.0 - uv.y)));
    direction *= (0.5 + 0.5 * pow(max(uv.y, 0.0), 2.0));
    direction *= cycleWidth;
    direction -= t;

    float colorDispersion = clamp(1.0 - bump, 0.0, 1.0);
    float dispersionRed = colorDispersion;
    dispersionRed += 0.03 * bump * noise;
    dispersionRed += 5.0 * (smoothstep(-0.1, 0.2, uv.y) * (1.0 - smoothstep(0.1, 0.5, uv.y)))
        * (smoothstep(0.4, 0.6, bump) * (1.0 - smoothstep(0.4, 1.0, bump)));
    dispersionRed -= diagBLtoTR;

    float dispersionBlue = colorDispersion * 1.3;
    dispersionBlue += (smoothstep(0.0, 0.4, uv.y) * (1.0 - smoothstep(0.1, 0.8, uv.y)))
        * (smoothstep(0.4, 0.6, bump) * (1.0 - smoothstep(0.4, 0.8, bump)));
    dispersionBlue -= 0.2 * edge;

    dispersionRed *= shiftRed / 20.0;
    dispersionBlue *= shiftBlue / 20.0;

    float blur = softness / 15.0;

    float3 w = float3(thinStrip1Width, thinStrip2Width, wideStripRatio);
    w[1] -= 0.02 * smoothstep(0.0, 1.0, edge + bump);
    float tintAlpha = tint.a;
    float stripeR = fract(direction + dispersionRed);
    float r = colorChanges(color1.r, color2.r, stripeR, w, blur + AA, bump, tint.r, tintAlpha);
    float stripeG = fract(direction);
    float g = colorChanges(color1.g, color2.g, stripeG, w, blur + AA, bump, tint.g, tintAlpha);
    float stripeB = fract(direction - dispersionBlue);
    float b = colorChanges(color1.b, color2.b, stripeB, w, blur + AA, bump, tint.b, tintAlpha);

    float3 color = float3(r, g, b) * alpha;
    // Feines Rauschen gegen Farbstufen, wie im Original.
    color += 1.0 / 256.0 * (fract(sin(dot(0.028 * position, float2(12.9898, 78.233))) * 43758.5453123) - 0.5);

    float strength = clamp(opacity, 0.0, 1.0);
    return half4(half3(max(color, float3(0.0)) * strength), half(alpha * strength));
}
