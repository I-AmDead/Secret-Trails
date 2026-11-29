#include "common\common.h"
#include "common\screenspace\screenspace_dof.h"

RWTexture2D<float4> dof_output : register(u0);

[numthreads(8, 8, 1)]
void main(uint3 thread_id : SV_DispatchThreadID)
{
    uint2 size;
    dof_output.GetDimensions(size.x, size.y);
    if (any(thread_id.xy >= size))
        return;

    float2 uv = (float2(thread_id.xy) + 0.5f) / float2(size);
    float depth = gbuffer_depth(uv);
    float3 image = s_image.SampleLevel(smp_nofilter, uv, 0).rgb;
    dof_output[thread_id.xy] = float4(SSFX_DOF(uv, depth, image), 1.0f);
}
