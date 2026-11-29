#include "common\screenspace\ogsr_ssr_trace.h"

RWTexture2D<float4> ssr_output : register(u0);
float4 ssr_output_size;
float4 ssr_history_valid;

[numthreads(8, 8, 1)]
void main(uint3 thread_id : SV_DispatchThreadID)
{
    if (any(thread_id.xy >= uint2(ssr_output_size.xy)))
        return;

    float2 uv = (float2(thread_id.xy) + 0.5f) * ssr_output_size.zw;
    ssr_output[thread_id.xy] = ssr_trace(uv, uv * screen_res.xy, ssr_history_valid.x != 0.0f);
}
