// Laser beams (effects_laser_beam.vs.hlsl): a thin uniform core with a soft halo, dimmer along the beam to its max distance, ending soft in
// the surface it hits; never over the own weapon (the HUD pixels)
#include "common\common.h"

uniform float4 laser_params; // x - min core width (px), y - max core width (px), z - halo (core radii), w - soft depth (m)
uniform float4 laser_params2; // x - intensity, y - dust (0..1), z - dust cells per meter
uniform float4 tracer_res; // the size of the target: xy, 1 / xy

struct p_beam
{
    noperspective float2 local : TEXCOORD0;
    nointerpolation float4 seg : TEXCOORD1;
    nointerpolation float3 color : TEXCOORD2;
    noperspective float energy : TEXCOORD3;
    float view_z : TEXCOORD4;
    float along : TEXCOORD5;
    float3 wpos : TEXCOORD6;
    float dust : TEXCOORD7;
    float4 HPos : SV_Position;
};

float falloff(float d, float r) { return exp2(-3.f * (d / r) * (d / r)); }

float dust_hash(float3 p)
{
    p = frac(p * 0.1031f);
    p += dot(p, p.zyx + 31.32f);
    return frac((p.x + p.y) * p.z);
}

// value noise 0..1 in world cells
float dust_noise(float3 x)
{
    const float3 i = floor(x);
    float3 f = frac(x);
    f = f * f * (3.f - 2.f * f);
    return lerp(lerp(lerp(dust_hash(i), dust_hash(i + float3(1, 0, 0)), f.x), lerp(dust_hash(i + float3(0, 1, 0)), dust_hash(i + float3(1, 1, 0)), f.x), f.y),
                lerp(lerp(dust_hash(i + float3(0, 0, 1)), dust_hash(i + float3(1, 0, 1)), f.x), lerp(dust_hash(i + float3(0, 1, 1)), dust_hash(i + float3(1, 1, 1)), f.x), f.y), f.z);
}

// the drifting dust the beam lights: two octaves moving slowly through the air (in the world: it stays while the beam sweeps), with
// contrast; 1 = the beam's full brightness
float beam_dust(float3 wpos, float strength)
{
    if (strength <= 0.f)
        return 1.f;
    const float3 p = wpos * laser_params2.z;
    const float n = dust_noise(p + float3(0.13f, 0.05f, 0.11f) * timers.x) * 0.65f + dust_noise(p * 2.7f - float3(0.07f, 0.12f, 0.04f) * timers.x) * 0.35f;
    return lerp(1.f, saturate(n * n * 2.6f), strength);
}

float4 main(p_beam I) : SV_Target
{
    const float len = I.seg.x;
    const float x = I.local.x;
    const float y = I.local.y;

    const float t = len > 0.001f ? saturate(x / len) : 1.f;
    const float r = lerp(I.seg.y, I.seg.z, t);

    // the distance to the segment; past the hit nothing (the beam ends in the surface, no round cap behind the dot)
    const float dist = length(float2(x - clamp(x, 0.f, len), y));
    const float end_cut = saturate(1.f - max(x - len, 0.f) / max(r, 0.5f));

    const float core = falloff(dist, r);
    const float halo = falloff(dist, r * I.seg.w) * 0.2f;

    // the core goes a little towards white
    float3 result = I.color * (core + halo) + core * 0.3f * dot(I.color, 0.333f);

    float noise = get_noise(I.local * timers.z) * 2.f;
    result.r *= noise;
    result.g *= noise;
    result.b *= noise;

    // the scene depth (render size, read by uv: the target may be of the display size): soft against the surfaces
    // never over the own weapon (the HUD pixels): a beam leaves the lens forward, it crosses the weapon only when the weapon pokes into a
    // wall close in front
    float scene_z = s_position.SampleLevel(smp_nofilter, I.HPos.xy * tracer_res.zw, 0).z;
    if (scene_z < 0.01f)
        scene_z = 100000.f; // the sky is not in the position buffer
    const float soft = saturate((scene_z - I.view_z) / max(laser_params.w, 0.001f));

    return float4(result * (I.energy * soft * end_cut * saturate(I.along) * beam_dust(I.wpos, I.dust)), 1.f);
}
