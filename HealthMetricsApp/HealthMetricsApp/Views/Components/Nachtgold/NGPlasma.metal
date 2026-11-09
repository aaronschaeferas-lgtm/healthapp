// Nachtgold-Plasma: Port des WebGL-2-Shaders aus `design/nachtgold/components/bundle.js` (Plasma).
// Zwei Durchgänge wie im Original: (1) Volumen per Raymarching (60 Schritte) in eine Textur mit reduzierter
// Auflösung, (2) Einfärben im Ton, Glanz, Korn und Glühen unter dem Finger in voller Auflösung.
// Koordinaten: Metal zählt y von oben, GLSL von unten – darum wird y für die Rechnung gespiegelt.

#include <metal_stdlib>
using namespace metal;

struct NGPlasmaVertexOut {
    float4 position [[position]];
};

struct NGPlasmaVolumeUniforms {
    float2 view;      // Ansicht in Punkten
    float2 scale;     // Punkte je Texturpixel
    float2 orbit;     // Gieren, Nicken
    float2 target;    // Texturgröße in Pixeln
    float time;
    float twist;
    float wave;
    float sharpness;
    float zoom;
    float dither;
    float pad0;
    float pad1;
};

struct NGPlasmaCompositeUniforms {
    float4 color;      // Grundton linear (rgb)
    float4 highlight;  // Glanzton linear (rgb)
    float4 heat;       // x, y in Pixeln (Metal-Koordinaten), z = Stärke
    float2 resolution; // Zielgröße in Pixeln
    float gain;
    float shine;
    float presence;
    float grain;
    float opacity;
    float time;
};

vertex NGPlasmaVertexOut ngPlasmaVertex(uint vid [[vertex_id]]) {
    const float2 positions[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
    NGPlasmaVertexOut out;
    out.position = float4(positions[vid], 0.0, 1.0);
    return out;
}

static float ngPlasmaHash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

fragment float4 ngPlasmaVolume(NGPlasmaVertexOut in [[stage_in]],
                               constant NGPlasmaVolumeUniforms &u [[buffer(0)]]) {
    // gl_FragCoord (y nach oben)
    float2 frag = float2(in.position.x, u.target.y - in.position.y);
    float2 c = (frag * u.scale - 0.5 * u.view) / u.zoom;
    float3 rd = normalize(float3(c, u.view.y));
    float3 ro = float3(0.0, 0.0, -4.0);
    float cy = cos(u.orbit.x);
    float sy = sin(u.orbit.x);
    float cx = cos(u.orbit.y);
    float sx = sin(u.orbit.y);
    float3x3 yaw = float3x3(float3(cy, 0.0, -sy), float3(0.0, 1.0, 0.0), float3(sy, 0.0, cy));
    float3x3 pitch = float3x3(float3(1.0, 0.0, 0.0), float3(0.0, cx, sx), float3(0.0, -sx, cx));
    float3x3 orbit = yaw * pitch;
    ro = orbit * ro;
    rd = orbit * rd;

    float z = 0.0;
    float density = 0.0;
    float band = 0.0;
    for (int i = 0; i < 60; i++) {
        float3 p = ro + rd * z;
        float3 s = p;
        float d = p.y - u.time;
        p.x += u.wave * (1.0 + p.y) * sin(d + p.x * 0.1) * cos(0.34 * d + p.x * 0.05);
        float4 cv = cos(p.y * u.twist + float4(0.0, 11.0, 33.0, 0.0) - u.time);
        float2x2 m = float2x2(cv.xy, cv.zw);
        float2 q = p.xz * m;
        p.x = q.x;
        p.z = q.y;
        float shell = abs(sqrt(length(q * q)) - 0.25 * (5.0 + s.y)) / 3.0;
        float stepLength = shell + 0.0008;
        z += stepLength;
        float phase = s.y + p.z * 0.5 + s.z - length(s - p);
        float weight = (1.0 + sin(phase + 8.0)) * exp(-shell * u.sharpness) * stepLength;
        density += weight;
        band += weight * (0.5 + 0.5 * sin(phase * 0.5 + 1.0));
    }
    float2 raw = float2(density, band);
    float2 encoded = sqrt(raw / (1.0 + raw));
    encoded += (float2(ngPlasmaHash(frag), ngPlasmaHash(frag.yx + 17.0)) - 0.5) * u.dither;
    return float4(encoded, 0.0, 1.0);
}

fragment float4 ngPlasmaComposite(NGPlasmaVertexOut in [[stage_in]],
                                  constant NGPlasmaCompositeUniforms &u [[buffer(0)]],
                                  texture2d<float> volumeTexture [[texture(0)]]) {
    constexpr sampler linearSampler(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.position.xy / u.resolution;
    float2 encoded = clamp(volumeTexture.sample(linearSampler, uv).rg, 0.0, 0.9995);
    encoded *= encoded;
    float2 volume = encoded / (1.0 - encoded);
    float2 offset = (in.position.xy - u.heat.xy) / u.resolution.y;
    float heat = u.heat.z * exp(-dot(offset, offset) / 0.05);
    float density = volume.r * u.gain * u.presence * (1.0 + heat * 0.35);
    float band = clamp(volume.g / max(volume.r, 0.00001), 0.0, 1.0);
    float3 tint = mix(u.color.rgb, u.highlight.rgb, band * 0.35);
    float3 hdr = tint * density + u.highlight.rgb * density * density * u.shine;
    float peak = max(hdr.r, max(hdr.g, hdr.b));
    float level = 1.0 - exp(-peak);
    float hot = smoothstep(1.0, 3.0, peak);
    float2 frag = float2(in.position.x, u.resolution.y - in.position.y);
    float grain = (ngPlasmaHash(frag + fract(u.time * 7.31) * 113.0) - 0.5) * u.grain;
    float3 hue = hdr / max(peak, 0.0001);
    float3 color = mix(hue * level, float3(level), hot * 0.6);
    color = pow(max(color, float3(0.0)), float3(1.0 / 2.2));
    color = clamp(color + grain * level, 0.0, 1.0) * u.opacity;
    return float4(color, max(color.r, max(color.g, color.b)));
}
