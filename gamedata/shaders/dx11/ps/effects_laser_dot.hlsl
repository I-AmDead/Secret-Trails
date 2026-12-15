// Laser dots (effects_laser_dot.vs.hlsl): a small hot core going a little to white in a soft glow, hidden where the scene is in front of it
// (an object between) and on the own weapon (the HUD pixels: a weapon poking into a wall close in front would show the dot on itself; seen
// through a sight's ring the world pixels still show it)
#include "common\common.h"

uniform float4 tracer_res; // the size of the target: xy, 1 / xy

struct p_dot
{
    float2 uv : TEXCOORD0;
    nointerpolation float3 color : TEXCOORD1;
    float view_z : TEXCOORD2;
    nointerpolation float tol : TEXCOORD3;
    float4 HPos : SV_Position;
};

float4 main(p_dot I) : SV_Target
{
    const float d2 = dot(I.uv, I.uv);
    const float core = exp2(-133.f * d2); // DOT_CORE 0.15 of the radius
    const float glow = exp2(-3.f * d2) * 0.45f + exp2(-0.6f * d2) * 0.08f;
    // the edge of the quad (2.5 radii) at 0
    const float edge = saturate(2.5f - sqrt(d2));

    float3 result = I.color * (core * 2.f + glow) * edge + core * 0.3f * dot(I.color, 0.333f);

    float noise = get_noise(I.uv * timers.z);
    result.r *= noise;
    result.g *= noise;
    result.b *= noise;

    float scene_z = s_position.SampleLevel(smp_nofilter, I.HPos.xy * tracer_res.zw, 0).z;
    if (scene_z < 0.01f)
        scene_z = 100000.f; // the sky is not in the position buffer
    // the dot is 1 cm in front of its surface: hidden when the scene is more than the margin in front of it (a few cm; a facing quad: its
    // size, tested at its centre)
    const float vis = saturate((scene_z + I.tol - I.view_z) / I.tol);

    return float4(result * vis, 1.f);
}
