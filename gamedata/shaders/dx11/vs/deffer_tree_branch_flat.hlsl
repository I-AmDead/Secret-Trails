#define USE_TDETAIL

#include "common\common.h"
#include "common\screenspace\check_screenspace.h"

#ifdef SSFX_WIND
#include "common\screenspace\screenspace_wind.h"
#endif

#include "common\screenspace\screenspace_benders.h"

v2p_flat main(v_tree I)
{
    float3x4 m_xform = float3x4(I.M0, I.M1, I.M2);
    float4 consts = I.Consts;

    I.N = unpack_D3DCOLOR(I.N);
    I.T = unpack_D3DCOLOR(I.T);
    I.B = unpack_D3DCOLOR(I.B);

    v2p_flat O;

    // Transform to world coords
    float3 pos = mul(m_xform, I.P);

    float H = pos.y - m_xform._24; // height of vertex
    float2 tc = (I.Tex0 * consts).xy;

#ifndef SSFX_WIND
    float4 w_pos = float4(pos.xyz, 1);
    float4 w_pos_previous = w_pos;
#else
    wind_setup wset = ssfx_wind_setup();
    float3 wind_result = ssfx_wind_tree_branches(m_xform, pos, H, tc.y, wset);
    float4 w_pos = float4(pos.xyz + wind_result.xyz, 1);

    wind_setup wset_old = ssfx_wind_setup(true);
    float3 wind_result_old = ssfx_wind_tree_branches(m_xform, pos, H, tc.y, wset_old, true);
    float4 w_pos_previous = float4(pos.xyz + wind_result_old.xyz, 1);
#endif

    // INTERACTIVE GRASS ( Bushes ) - SSS Update 15.4
    // https://www.moddb.com/mods/stalker-anomaly/addons/screen-space-shaders/
#ifdef SSFX_INTER_GRASS
    w_pos = tree_benders(w_pos, pos.y, tc.y, false);
    w_pos_previous = tree_benders(w_pos_previous, pos.y, tc.y, true);
#endif

    // Final xform
    float3 Pe = mul(m_V, w_pos);
    float hemi = I.N.w * consts.z + consts.w;

    /////////////
    O.hpos = mul(m_VP, w_pos);
    O.hpos_old = mul(m_VP_old, w_pos_previous);
    O.hpos_curr = O.hpos;
    O.hpos.xy = get_taa_jitter(O.hpos);
    /////////////

    float3x3 m_xform_v = mul((float3x3)m_V, (float3x3)m_xform);
    O.N = mul(m_xform_v, unpack_bx2(I.N));
    O.tcdh = float4((I.Tex0 * consts).xyyy);
    O.position = float4(Pe, hemi);

#ifdef USE_TDETAIL
    O.tcdbump = O.tcdh * dt_params; // dt tc
#endif

    return O;
}
