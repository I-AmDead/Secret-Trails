#include "common\ogsr_blur.h"

float3 main(float2 uv : TEXCOORD0) : SV_Target
{
    return ogsr_blur(uv);
}
