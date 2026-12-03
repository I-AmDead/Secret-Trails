// Laser beams (CRenderTarget::draw_laser_beams): the quad is built around the segment in screen space as the bullet tracers'
// (effects_bullet_tracer.vs.hlsl), every vertex knows both ends; the tail is the emitter, the head the hit
#include "common\common.h"

uniform float4 laser_params; // x - min core width (px), y - max core width (px), z - halo (core radii), w - soft depth (m)
uniform float4 laser_params2; // x - intensity, y - dust (0..1), z - dust cells per meter
uniform float4 tracer_res; // the size of the target: xy, 1 / xy

struct v_beam
{
    float3 P : POSITION; // this end
    float4 other : TEXCOORD0; // xyz - the other end, w - the corner: +-1 the emitter, +-2 the hit (the sign is the side)
    float4 cw : TEXCOORD1; // rgb - HDR color, w - width (m)
    float max_dist : TEXCOORD2; // meters from the emitter: the brightness is 0 there
};

struct v2p_beam
{
    noperspective float2 local : TEXCOORD0; // pixels from the emitter: x - along the segment, y - across
    nointerpolation float4 seg : TEXCOORD1; // x - length (px), y - core radius at the emitter, z - at the hit (px), w - halo (core radii)
    nointerpolation float3 color : TEXCOORD2;
    noperspective float energy : TEXCOORD3; // the brightness lost by the min width
    float view_z : TEXCOORD4;
    float along : TEXCOORD5; // the brightness along the beam: 1 - meters from the emitter / max distance
    float3 wpos : TEXCOORD6; // the world point on the beam (the dust)
    float dust : TEXCOORD7; // the dust's strength: less where a dust cell gets smaller than a few pixels (no sparkling far away)
    float4 HPos : SV_Position;
};

#define BEAM_Z_NEAR 0.05f

float2 to_pixels(float4 c) { return (c.xy / c.w * float2(0.5f, -0.5f) + 0.5f) * tracer_res.xy; }

v2p_beam main(v_beam I)
{
    v2p_beam O;

    const bool is_head = abs(I.other.w) > 1.5f;
    const float side = sign(I.other.w);

    const float3 t_w = is_head ? I.other.xyz : I.P;
    const float3 h_w = is_head ? I.P : I.other.xyz;
    float3 t_v = mul(m_V, float4(t_w, 1.f));
    float3 h_v = mul(m_V, float4(h_w, 1.f));
    const float beam_len = length(h_w - t_w);
    float t_m = 0.f, h_m = beam_len; // meters from the emitter at the ends

    if (t_v.z < BEAM_Z_NEAR && h_v.z < BEAM_Z_NEAR)
    {
        O = (v2p_beam)0;
        O.HPos = float4(0.f, 0.f, -1.f, 1.f);
        return O;
    }

    // the part behind the near plane is cut off
    if (t_v.z < BEAM_Z_NEAR)
    {
        const float k = (BEAM_Z_NEAR - t_v.z) / (h_v.z - t_v.z);
        t_v = lerp(t_v, h_v, k);
        t_m = beam_len * k;
    }
    if (h_v.z < BEAM_Z_NEAR)
    {
        const float k = (BEAM_Z_NEAR - h_v.z) / (t_v.z - h_v.z);
        h_v = lerp(h_v, t_v, k);
        h_m = lerp(h_m, t_m, k);
    }

    const float4 t_c = mul(m_P, float4(t_v, 1.f));
    const float4 h_c = mul(m_P, float4(h_v, 1.f));
    const float2 t_s = to_pixels(t_c);
    const float2 h_s = to_pixels(h_c);

    const float2 d = h_s - t_s;
    const float len = length(d);
    const float2 dir = len > 0.001f ? d / len : float2(1.f, 0.f);
    const float2 nrm = float2(-dir.y, dir.x);

    // the core radius in pixels: the width in meters projected, kept between min and max, the brightness goes with it below the min
    const float px_per_m = m_P._22 * 0.5f * tracer_res.y;
    const float r_t_raw = 0.5f * I.cw.w * px_per_m / t_v.z;
    const float r_h_raw = 0.5f * I.cw.w * px_per_m / h_v.z;
    const float r_t = clamp(r_t_raw, 0.5f * laser_params.x, 0.5f * laser_params.y);
    const float r_h = clamp(r_h_raw, 0.5f * laser_params.x, 0.5f * laser_params.y);

    const float halo = max(laser_params.z, 1.f);
    const float ext = max(r_t, r_h) * halo * 1.5f + 1.f; // the quad covers the halo

    const float this_z = is_head ? h_v.z : t_v.z;
    const float this_r_raw = is_head ? r_h_raw : r_t_raw;
    const float this_r = is_head ? r_h : r_t;
    const float4 this_c = is_head ? h_c : t_c;
    const float this_m = is_head ? h_m : t_m;

    O.energy = saturate(this_r_raw / this_r);
    O.along = 1.f - this_m / max(I.max_dist, 0.001f);
    O.wpos = t_w + (h_w - t_w) * (this_m / max(beam_len, 0.0001f));
    O.dust = laser_params2.y * saturate((px_per_m / (this_z * max(laser_params2.z, 0.01f)) - 2.f) / 4.f);

    const float along = is_head ? len + ext : -ext;
    const float across = side * ext;
    const float2 s = t_s + dir * along + nrm * across;

    O.local = float2(along, across);
    O.seg = float4(len, r_t, r_h, halo);
    O.color = I.cw.rgb * laser_params2.x;
    O.view_z = this_z;

    const float2 ndc = (s * tracer_res.zw - 0.5f) * float2(2.f, -2.f);
    O.HPos = float4(ndc * this_c.w, 0.f, this_c.w);

    return O;
}
