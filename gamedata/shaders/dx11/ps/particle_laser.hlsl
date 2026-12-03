#include "common\common.h"
#include "common\soft_particles.h"

uniform float4 m_affects;

struct PSInput
{
    float2 Tex0 : TEXCOORD0;
    float4 Tex1 : TEXCOORD1;
    float4 Color : COLOR0;
    float Fog : FOG;
    float4 HPos : SV_Position;
};

struct PSOutput
{
    float4 main : SV_Target0;
    float4 additional : SV_Target1;
};

//////////////////////////////////////////////////////////////////////////////////////////
// Pixel
PSOutput main(PSInput I) : SV_Target
{
    PSOutput O;

    float4 result = I.Color * s_base.Sample(smp_base, I.Tex0);
    result.rgb = result.rgb * 0.9;

    float mig = 1.0f - (m_affects.x * 2.f);
    result.a = random(timers.xz) > mig ? 0.f : result.a;

    result *= soft_particles_fade(I.Tex1, I.HPos);

    clip(result.a - (0.01f / 255.0f));
    result.a *= I.Fog * I.Fog; // ForserX: Port Skyloader fog fix

    O.main = result;
    O.additional = float4(0.0, result.a > 0.2 ? (result.r + result.g + result.b) / 3.0f : 0.0, 0.0, result.a > 0.2 ? 1.0 : 0.0);

    return O;
}