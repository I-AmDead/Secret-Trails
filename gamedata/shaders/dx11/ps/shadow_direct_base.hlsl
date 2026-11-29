#include "common\common.h"
#include "common\sload.h"

#ifdef USE_AREF
void main(float2 Tex0 : TEXCOORD0)
{
    float alpha = s_base.Sample(smp_linear, Tex0).a;
    hashed_alpha_test(Tex0, alpha);
}
#else
void main()
{
}
#endif
