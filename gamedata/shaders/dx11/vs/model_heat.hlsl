// The glow pass of hot weapon parts (common\model_heat.h): the position as the G-buffer pass has it, the skinned object space position
#include "common\common.h"
#include "common\skin.h"
#include "common\model_heat.h"

v2p_heat _main(v_model I)
{
    v2p_heat O;
    O.hpos = mul(m_WVP, I.P);
    O.hpos.xy = get_taa_jitter(O.hpos);
    O.P = I.P.xyz;
    O.N = mul((float3x3)m_WV, (float3)I.N);
    O.Pe = mul(m_WV, I.P);
    return O;
}

/////////////////////////////////////////////////////////////////////////
#ifdef SKIN_NONE
v2p_heat main(v_model v) { return _main(v); }
#endif

#ifdef SKIN_0
v2p_heat main(v_model_skinned_0 v) { return _main(skinning_0(v)); }
#endif

#ifdef SKIN_1
v2p_heat main(v_model_skinned_1 v) { return _main(skinning_1(v)); }
#endif

#ifdef SKIN_2
v2p_heat main(v_model_skinned_2 v) { return _main(skinning_2(v)); }
#endif

#ifdef SKIN_3
v2p_heat main(v_model_skinned_3 v) { return _main(skinning_3(v)); }
#endif

#ifdef SKIN_4
v2p_heat main(v_model_skinned_4 v) { return _main(skinning_4(v)); }
#endif
