// Laser dots (CRenderTarget::draw_laser_beams): a quad at the hit, its 4 vertices at the same centre, the corner in the vertex. Facing the
// camera (r_laser_dot_facing 1, a round dot from every angle), or lying on the surface leaned half way to the camera (0: a spot stretched by
// the surface, never a sliver), or between. The radius is the glow's (the source's point size); the hot core inside it (0.15 of the radius)
// is never thinner than the min pixel size: the whole dot grows and its brightness goes down (by the size, not the area: a far dot still
// reads)
#include "common\common.h"

uniform float4 laser_dot_params; // x - min core diameter (px), y - intensity, z - facing the camera (0..1)
uniform float4 tracer_res; // the size of the target: xy, 1 / xy

struct v_dot
{
    float3 P : POSITION; // the hit
    float4 nc : TEXCOORD0; // xyz - the surface normal (towards the emitter), w - the corner 0..3
    float4 cr : TEXCOORD1; // rgb - HDR color, w - radius (m)
    float k : TEXCOORD2; // brightness (1 - the hit distance / the range)
};

struct v2p_dot
{
    float2 uv : TEXCOORD0; // in radii from the centre
    nointerpolation float3 color : TEXCOORD1;
    float view_z : TEXCOORD2; // the depth tested against the scene: the pixel's on the surface quad, the centre's on the facing one
    nointerpolation float tol : TEXCOORD3; // how far behind the scene it may be (m): a facing quad's glow on a slanted wall
    float4 HPos : SV_Position;
};

#define DOT_Z_NEAR 0.05f
#define DOT_EXTENT 2.5f // the quad's half size in radii: the halo fits
#define DOT_CORE 0.15f // the core's radius in radii

v2p_dot main(v_dot I)
{
    v2p_dot O;

    const float3 c_v = mul(m_V, float4(I.P, 1.f));
    if (c_v.z < DOT_Z_NEAR)
    {
        O = (v2p_dot)0;
        O.HPos = float4(0.f, 0.f, -1.f, 1.f);
        return O;
    }

    // on the surface: half way between it and the camera (a spot stretched by the surface, never a sliver on a grazing face); facing: the
    // camera
    const float facing = saturate(laser_dot_params.z);
    const float3 to_cam = normalize(-c_v);
    float3 n = normalize(mul((float3x3)m_V, I.nc.xyz));
    n = normalize(lerp(normalize(n + to_cam), to_cam, facing));
    const float3 up = abs(n.y) < 0.99f ? float3(0.f, 1.f, 0.f) : float3(1.f, 0.f, 0.f);
    const float3 t = normalize(cross(n, up));
    const float3 b = cross(n, t);

    // the core on screen against the min size
    const float px_per_m = m_P._22 * 0.5f * tracer_res.y;
    const float core_px = DOT_CORE * I.cr.w * px_per_m / c_v.z;
    const float scale = max(0.5f * laser_dot_params.x / max(core_px, 0.0001f), 1.f);

    const uint corner = (uint)I.nc.w;
    const float2 xy = float2((corner & 1) ? 1.f : -1.f, (corner & 2) ? 1.f : -1.f) * DOT_EXTENT;

    // 1 cm in front of the surface towards the camera: not lost in the depth of the surface it lies on
    const float3 p_v = c_v + to_cam * 0.01f + (t * xy.x + b * xy.y) * (I.cr.w * scale);

    O.uv = xy;
    O.color = I.cr.rgb * (I.k * laser_dot_params.y / scale);
    // a facing quad sticks out of a slanted surface on one side and into it on the other: tested at its centre, with its size as the margin
    O.view_z = lerp(p_v.z, c_v.z - 0.01f, facing);
    O.tol = 0.03f + facing * DOT_EXTENT * I.cr.w * scale;
    O.HPos = mul(m_P, float4(p_v, 1.f));

    return O;
}
