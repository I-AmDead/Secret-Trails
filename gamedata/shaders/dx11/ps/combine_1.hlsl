#include "common\common.h"

// Check MODs
#include "common\screenspace\check_screenspace.h"
#include "common\screenspace\screenspace_fog.h"

#include "common\lmodel.h"
#include "common\hmodel.h"

#include "common\night_vision.h"

#ifdef SSAO_QUALITY
#ifdef USE_GTAO
#include "common\gtao.h"
#else
#include "ps\ssdo.hlsl"
#endif
#endif

float4 main(p_screen I) : SV_Target
{
    gbuffer_data gbd = gbuffer_load_data(I.Tex0, I.HPos);

    // Sample the buffers:
    float4 P = float4(gbd.P, gbd.mtl); // position.(mtl or sun)
    float4 N = float4(gbd.N, gbd.hemi); // normal.hemi
    float4 D = float4(gbd.C, gbd.gloss); // rgb.gloss
    float4 L = s_accumulator.Sample(smp_nofilter, I.Tex0); // diffuse.specular

    float3 occ = float3(1.0, 1.0, 1.0);

#ifdef SSAO_QUALITY
#ifdef USE_GTAO
    occ = calc_gtao(P, N, I.Tex0);
#else
    occ = calc_ssdo(P, N, I.Tex0, I.HPos);
#endif
    occ = compute_colored_ao(occ.x, D.xyz);
#endif

    L.rgb += L.a * SRGBToLinear(D.rgb); // illum in alpha

    // hemisphere
    float3 hdiffuse, hspecular;
    hmodel(hdiffuse, hspecular, P.w, N.w, D, P.xyz, N.xyz);

    // AO implementation
#ifdef SSAO_QUALITY
#ifdef SSFX_AO
    hdiffuse *= (1.0f - SRGBToLinear(1.0f - occ) * (1.0f - dot(hdiffuse.rgb, LUMINANCE_VECTOR)));
#else
    hdiffuse *= occ;
#endif
#endif

    float3 color = L.rgb + hdiffuse.rgb;
    color = LinearTosRGB(color); // gamma correct

#ifdef SSFX_FOG
    float3 WorldP = mul(m_inv_V, float4(P.xyz, 1));
    float fog = SSFX_HEIGHT_FOG(P.xyz, WorldP.y, color);
#else
    float3 pos = P.xyz;
    float distance = length(pos);
    float fog = saturate(distance * fog_params.w + fog_params.x);
    color = lerp(color, fog_color, fog);
#endif

    return float4(color, 0.f);
}
