Texture2D<float> depthIn : register(t0);
RWTexture2D<float> depthOut : register(u0);

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    uint2 outputSize;
    depthOut.GetDimensions(outputSize.x, outputSize.y);
    if (any(id.xy >= outputSize))
        return;

    uint2 inputSize;
    depthIn.GetDimensions(inputSize.x, inputSize.y);
    const uint2 first = id.xy * 2;
    const uint2 last = min(first + 1, inputSize - 1);
    const float top = max(depthIn.Load(int3(first, 0)), depthIn.Load(int3(last.x, first.y, 0)));
    const float bottom = max(depthIn.Load(int3(first.x, last.y, 0)), depthIn.Load(int3(last, 0)));
    depthOut[id.xy] = max(top, bottom);
}
