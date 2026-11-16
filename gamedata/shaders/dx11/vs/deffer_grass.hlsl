#define SSFX_WIND_ISGRASS

#include "common\common.h"
#include "common\screenspace\check_screenspace.h"

#ifdef SSFX_WIND
#include "common\screenspace\screenspace_wind.h"
#endif

#include "common\screenspace\screenspace_benders.h"

cbuffer dynamic_inter_grass
{
    uniform float m_taa_jitter_disable;
    uniform int grass_align;
}

struct VSInput
{
    float4 pos : POSITION; // (float,float,float,0)
    float4 misc : NORMAL; // (u,v,frac,0)

    float4 m0 : COLOR0;
    float4 m1 : COLOR1;
    float4 m2 : COLOR2;
    float4 consts : COLOR3;
    float4 tnorm : COLOR4;
};

struct VSOutput
{
    float2 tcdh : TEXCOORD0; // Texture coordinates
    float4 position : TEXCOORD1; // position + hemi
    float4 N : TEXCOORD2; // Eye-space normal        (for lighting)
    float4 hpos_curr : TEXCOORD8;
    float4 hpos_old : TEXCOORD9;
    float4 hpos : SV_Position;
};

VSOutput main(VSInput I)
{
    VSOutput O;

    const float3x4 m_xform = float3x4(I.m0, I.m1, I.m2);
    const float hemi = I.consts.x;
    const float alpha = I.consts.y;
    const bool use_wave = I.consts.z == 0.f;
    const float3 data = I.tnorm.xyz; // Terrain Normal [xyz

    // Transform pos to world coords
    float3 P = mul(m_xform, I.pos);
    float H = P.y - m_xform._24; // height of vertex

    // Force grass to go up
    P.xz = P.xz - 0.5f * data.xz * H * grass_align;

    float4 pos = float4(P.xyz, 1);
    ;
    float4 w_pos_previous = pos;

    if (use_wave)
    {
#ifdef SSFX_WIND

        wind_setup wset = ssfx_wind_setup();
        float3 wind_result = ssfx_wind_grass(P.xyz, H, wset);
        pos = float4(P.xyz + wind_result.xyz, 1);

        wind_setup wset_old = ssfx_wind_setup(true);
        float3 wind_result_old = ssfx_wind_grass(P.xyz, H, wset_old, true);
        w_pos_previous = float4(P.xyz + wind_result_old.xyz, 1);
#endif

    // INTERACTIVE GRASS - SSS Update 15.4
    // https://www.moddb.com/mods/stalker-anomaly/addons/screen-space-shaders/
#ifdef SSFX_INTER_GRASS
        // The bend map (render_PLAN_bend_map.md B3, the per-vertex loop gone in B5): the push of all benders at once, limited by the blade height
        const bender_push bp = bender_sample(pos.xyz, false);
        pos.xz += bp.xz * 2.0f * bp.height * H;
        pos.y -= bp.down * 0.6f * bp.height * H;

        const bender_push bp_old = bender_sample(w_pos_previous.xyz, true);
        w_pos_previous.xz += bp_old.xz * 2.0f * bp_old.height * H;
        w_pos_previous.y -= bp_old.down * 0.6f * bp_old.height * H;
#endif
    }

    // Use terrain normal [ c0.xyz ]
    float3 N = mul((float3x3)m_WV, data.xyz);
    O.N = float4(N, alpha);

    // Eye-space pos/normal
    float3 Pe = mul(m_V, pos);
    O.tcdh = I.misc.xyyy;
    O.hpos = mul(m_VP, pos);

    /////////////
    O.hpos_old = mul(m_VP_old, w_pos_previous);
    O.hpos_curr = O.hpos;

    if (!m_taa_jitter_disable)
    { // Disable for shadows generation
        O.hpos.xy = get_taa_jitter(O.hpos);
    }
    /////////////

    O.position = float4(Pe, hemi);

    return O;
}
