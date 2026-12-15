// The glow of hot weapon parts (common\model_heat.h), added to the light accumulator (and the bloom's emissive target) after the lights.
// Tarkov's term per box: f = max(1 - |p in the unit box|, 0), k = f x intensity, emission = lerp(_HeatColor1, _HeatColor2, k) x k x
// VisibleHeatAlpha x rim; rim = 0.5 x (_SpecVals.x + _SpecVals.y x 0.5 x (1 - N.V)^2) with the weapons' _SpecVals (1, 1)
#include "common\common.h"
#include "common\model_heat.h"

uniform float4 m_heat_glow[26]; // 8 boxes (IKinematics::heat_glow::max_boxes)

// _HeatColor1 (1, 0, 0) and _HeatColor2 (1, 0.34, 0) of every Tarkov heat material, linear (Unity converts the colours of a linear project)
static const float3 heat_color1 = float3(0.6, 0.05, 0.0);
static const float3 heat_color2 = float3(0.7, 0.15, 0.0);

float4 main(v2p_heat I) : SV_Target
{
    const float4 P = float4(I.P, 1.0);
    const uint count = (uint)m_heat_glow[0].y;
    float3 glow = 0.0;
    float total_weight = 0.0;
    for (uint i = 0; i < count; ++i)
    {
        const float3 u = float3(dot(m_heat_glow[2 + i * 3], P), dot(m_heat_glow[3 + i * 3], P), dot(m_heat_glow[4 + i * 3], P));
        const float k = max(1.0 - length(u), 0.0) * m_heat_glow[0].x;
        const float strength = max(k * m_heat_glow[1][i], 0.0);
        glow += lerp(heat_color1, heat_color2, saturate(k)) * strength * strength;
        total_weight += strength;
    }

    // Average overlapping contributions to avoid adding brightness.
    if (total_weight > 0.0)
        glow /= total_weight;

    const float ndv = saturate(dot(normalize(I.N), normalize(-I.Pe)));
    const float rim = 0.5 * (1.0 + 0.5 * (1.0 - ndv) * (1.0 - ndv));
    return float4(glow * rim, 0.0);
}
