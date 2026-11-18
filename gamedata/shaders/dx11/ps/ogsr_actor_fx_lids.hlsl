#include "common\common.h"

// The eyelids of the sleepy actor fx (ogsr_actor_fx.ps has the blur and the vignette of it). Drawn over the final picture
// (phase_actor_fx_lids, after the bloom and phase_pp): black with alpha, 1 - the eyes are closed, nothing shows through.
// x - sleepy (not scaled by r__actor_screen_fx)
uniform float4 actor_fx_lids;

float4 main(float2 Tex0 : TEXCOORD0) : SV_Target
{
    float2 uv = Tex0;
    float t = timers.x;
    float sleepy = actor_fx_lids.x;

    // the center is 0, the corners of 16:9 are ~1
    float aspect = screen_res.x * screen_res.w;
    float2 c = (uv - 0.5) * float2(aspect, 1.0);

    // How far the eyelids are open, from the center (0) to the top and the bottom of the screen (1): at sleepy 0 the edge
    // of the lids is past the corners (the curve of the lids makes them lower at the sides: 1 - 0.35 * 0.79 at 16:9),
    // so they leave the screen smoothly before the pass is off. Heavy eyelids go a bit up and down, less as they open.
    float open = pow(saturate(1.0 - sleepy), 1.5) * 1.9;
    float wobble = 1.0 - 0.08 * saturate(sleepy * 1.5) * (0.5 + 0.5 * sin(t * 0.9));
    float lid = open * wobble * (1.0 - 0.35 * c.x * c.x);
    float m = smoothstep(lid - 0.15, lid + 0.02, abs(uv.y - 0.5) * 2.0);

    return float4(0.0, 0.0, 0.0, max(m, saturate(sleepy * 20.0 - 19.0)));
}
