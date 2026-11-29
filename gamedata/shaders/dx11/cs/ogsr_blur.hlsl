#include "common\ogsr_blur.h"

RWTexture2D<float4> blur_output : register(u0);

[numthreads(8, 8, 1)]
void main(uint3 thread_id : SV_DispatchThreadID)
{
    uint2 size;
    blur_output.GetDimensions(size.x, size.y);
    if (any(thread_id.xy >= size))
        return;

    float2 uv = (float2(thread_id.xy) + 0.5f) / float2(size);
    blur_output[thread_id.xy] = float4(ogsr_blur(uv), 0.0f);
}
