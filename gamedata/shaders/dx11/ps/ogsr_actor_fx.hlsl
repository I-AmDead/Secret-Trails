#include "common\common.h"

// Screen effects of the actor state, like in S2. The strengths are computed by CActorScreenFX (xrGame).
// x - low hp, y - the "breathing" of the low hp vignette (-1..1), z - radiation, w - bleeding
uniform float4 actor_fx_0;
// x - electro, y - fire, z - chemical, w - the seed of the electro discharge
uniform float4 actor_fx_1;
// the hits: xy - the screen side of the hit (y is up), z - strength, w - random seed of the hit
uniform float4 actor_fx_hit_0;
uniform float4 actor_fx_hit_1;
uniform float4 actor_fx_hit_2;
uniform float4 actor_fx_hit_3;
// x - r__actor_screen_fx
uniform float4 actor_fx_3;
// x - psy, y - clouding of the mind (blur), z - sleepy, w - suppression
uniform float4 actor_fx_4;
// x - gas, y - steam, z - gravity, w - emp
uniform float4 actor_fx_5;
// x - inner vision, y - psy vision (the brain), z - its first frame
uniform float4 actor_fx_6;

Texture2D s_fx_hit; // rgb - blood color, a - spots
Texture2D s_fx_hit_n; // rg - normal of the spots, b - vignette
Texture2D s_fx_bleeding; // 3 rows (strong, medium, weak): r - streaks, g - drips from the top
Texture2D s_fx_electro; // r - bolts on the edges, g - their glow
Texture2D s_fx_electro_noise; // r - noise
Texture2D s_fx_fire; // rg - fire noise
Texture2D s_fx_fire_mask; // r - bottom and sides, g - tighter
Texture2D s_fx_chemical; // top half: b - bubbles
Texture2D s_fx_chemical_mask; // bottom half: b - U-shaped vignette
Texture2D s_fx_psy; // 2x2 frames of the "pseudo brain" of S2
Texture2D s_fx_clouds; // r - smoke (S2 T_NoiseMask_114)

float value_noise(float2 p)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(hash12(i), hash12(i + float2(1, 0)), f.x), lerp(hash12(i + float2(0, 1)), hash12(i + float2(1, 1)), f.x), f.y);
}

float luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }

// two rings of taps, radius in pixels
float3 blur_disk(float2 uv, float radius_px)
{
    float2 px = screen_res.zw * radius_px;
    float3 s = 0;
    [unroll] for (int i = 0; i < 8; i++)
    {
        float a = i * 0.785398 + 0.392699;
        float2 d = float2(cos(a), sin(a)) * px;
        s += s_image.SampleLevel(smp_rtlinear, uv + d, 0).rgb;
        s += s_image.SampleLevel(smp_rtlinear, uv + d * 0.5, 0).rgb;
    }
    return s / 16.0;
}

// the taps go to the center of the screen, amount - the part of the way to the center
float3 blur_radial(float2 uv, float amount)
{
    float2 d = (uv - 0.5) * amount / 9.0;
    float3 s = 0;
    [unroll] for (int i = 0; i < 10; i++)
        s += s_image.SampleLevel(smp_rtlinear, uv - d * i, 0).rgb;
    return s / 10.0;
}

// a frame of the psy atlas: 0 - top left, 1 - top right, 2 - bottom left, 3 - bottom right
float3 psy_frame(float2 uv, float f)
{
    float2 o = float2(fmod(f, 2.0), floor(f / 2.0));
    return s_fx_psy.SampleLevel(smp_rtlinear, (clamp(uv, 0.002, 0.998) + o) * 0.5, 0).rgb;
}

// the clouds of gas or steam on the edges (S2 PP_Gas, PP_Steam), up - the speed of the clouds up
float clouds_mask(float2 c, float r, float t, float up)
{
    float2 d = (s_fx_clouds.SampleLevel(smp_linear, c + t * 0.04, 0).r - 0.5) * 0.1; // S2: Distortion speed 0.04
    float a = s_fx_clouds.SampleLevel(smp_linear, c * float2(1.0, 0.5) + float2(0.0, t * up) + d, 0).r; // S2: Cloud Tiling 2x1
    float b = s_fx_clouds.SampleLevel(smp_linear, c * float2(0.7, 0.4) + float2(0.37, t * up * 0.6) - d, 0).r;
    float cloud = saturate((a + b) * 0.6 * 2.4 - 0.7); // S2: Hight cloud intensity 2.4, Low -0.7
    float edge = smoothstep(0.25, 0.95, r); // S2: Radius 0.51, Density 4
    return saturate(cloud * edge * 1.5 + edge * 0.25);
}

// a row of the bleeding atlas, v is 0..1 inside the row
float4 bleeding_row(float2 uv, float row)
{
    float v = clamp(uv.y, 0.002, 0.998);
    return s_fx_bleeding.SampleLevel(smp_rtlinear, float2(uv.x, (row + v) / 3.0), 0);
}

// the rows of the atlas are the states of the bleeding: 2 (bottom) - weak, 1 - medium, 0 (top) - strong
float4 bleeding_state(float2 uv, float bleeding)
{
    float lev = saturate(bleeding) * 2.0;
    float4 s = lerp(bleeding_row(uv, 2), bleeding_row(uv, 1), saturate(lev));
    return lerp(s, bleeding_row(uv, 0), saturate(lev - 1.0));
}

// the amount of blood on the eyes: the drips from the top, the streaks of the state slowly run down and come again
float bleeding_mask(float2 uv, float bleeding, float t)
{
    float drips = bleeding_state(uv, bleeding).g;

    // two waves of the streaks, half a cycle apart: there are always some on the screen
    float streaks = 0;
    [unroll] for (int i = 0; i < 2; i++)
    {
        float p = frac(t / 15.0 + i * 0.5); // S2: animation speed 15 seconds
        float2 suv = float2(uv.x, uv.y / lerp(0.3, 1.15, p));
        float a = smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.75, 1.0, p));
        streaks = max(streaks, bleeding_state(suv, bleeding).r * a * step(suv.y, 1.0));
    }

    // the texture is small and stretched a lot: sharp edges from its soft values
    return smoothstep(0.06, 0.4, max(drips, streaks)) * saturate(bleeding * 4.0);
}

// one blood for the hits and the bleeding: lit from the top by its bump, with a highlight
float3 blood_shade(float3 scene, float2 bump)
{
    float3 n = normalize(float3(-bump, 1.0));
    float lit = saturate(dot(n, normalize(float3(-0.3, -0.6, 0.75))));
    return float3(0.4, 0.012, 0.008) * (0.2 + luma(scene)) * (0.55 + 0.6 * lit) + pow(lit, 24.0) * 0.3;
}

// the spots of blood of a hit, a bit blurred
float4 hit_spots_sample(float2 uv)
{
    const float d = 1.5 / 512.0;
    return 0.25 * (s_fx_hit.SampleLevel(smp_linear, uv + float2(d, d), 0) + s_fx_hit.SampleLevel(smp_linear, uv + float2(-d, d), 0) +
                   s_fx_hit.SampleLevel(smp_linear, uv + float2(d, -d), 0) + s_fx_hit.SampleLevel(smp_linear, uv + float2(-d, -d), 0));
}

float4 main(float2 Tex0 : TEXCOORD0) : SV_Target
{
    float2 uv = Tex0;
    float S = actor_fx_3.x;
    float t = timers.x;

    // the center is 0, the corners of 16:9 are ~1
    float aspect = screen_res.x * screen_res.w;
    float2 c = (uv - 0.5) * float2(aspect, 1.0);
    float r = length(c);

    // the animated noise: a new set 30 times per second (wrapped, the hash does not like big numbers)
    float frame = fmod(floor(t * 30.0), 1024.0);

    float low_hp = actor_fx_0.x * S;
    float rad = (actor_fx_0.z * S) * 0.8;
    float bleeding = actor_fx_0.w * S;
    float electro = actor_fx_1.x * S;
    float fire = actor_fx_1.y * S;
    float chem = actor_fx_1.z * S;
    float4 hits[4] = {actor_fx_hit_0, actor_fx_hit_1, actor_fx_hit_2, actor_fx_hit_3};
    float hit = max(max(hits[0].z, hits[1].z), max(hits[2].z, hits[3].z)) * S;
    float psy = actor_fx_4.x * S;
    float clouding = actor_fx_4.y * S;
    float sleepy = actor_fx_4.z * S;
    float suppression = actor_fx_4.w * S;
    float gas = actor_fx_5.x * S;
    float steam = actor_fx_5.y * S;
    float gravity = actor_fx_5.z * S;
    float emp = actor_fx_5.w * S;
    float inner_vision = actor_fx_6.x * S;
    float psy_brain = actor_fx_6.y * S;

    //////////////////////////////////////////////////////////////////////////
    // The distortions of the picture: they are all summed and the scene is read once

    float2 offset = 0;

    // hits: the spots of blood, they bend the picture like lenses. A few hits at once, every one from its side with its spots
    float hit_spots = 0;
    float2 hit_bump = 0;
    float hit_dark = 0;
    [branch] if (hit > 0.001)
    {
        float vignette = saturate(s_fx_hit_n.SampleLevel(smp_rtlinear, uv, 0).b * 1.3);
        float2 dir = c / max(r, 1e-4);

        [unroll] for (int i = 0; i < 4; i++)
        {
            float h = hits[i].z * S;
            [branch] if (h > 0.001)
            {
                float2 side = normalize(float2(hits[i].x, -hits[i].y) + 1e-5);
                float hit_side = vignette * pow(saturate(dot(dir, side) * 0.5 + 0.5), 2.0);

                float2 spot_uv = c * 0.9 + hits[i].w * float2(7.13, 3.71);
                float4 spot = hit_spots_sample(spot_uv);
                float2 n = s_fx_hit_n.SampleLevel(smp_linear, spot_uv, 0).rg * 2.0 - 1.0;

                // the small spots go away first, the edges are soft
                float m = smoothstep(0.0, 0.5, spot.a - (1.0 - h * hit_side * 1.4));
                hit_bump = lerp(hit_bump, n * 1.5, m / max(hit_spots + m, 1e-4));
                hit_spots = max(hit_spots, m);
                hit_dark = max(hit_dark, hit_side * h);
                offset += n * 0.012 * m;
            }
        }
    }

    // bleeding: the drips bend the picture too
    float blood = 0;
    float2 blood_grad = 0;
    [branch] if (bleeding > 0.001)
    {
        blood = bleeding_mask(uv, bleeding, t);
        float bx = bleeding_mask(uv + float2(screen_res.z * 3.0, 0), bleeding, t);
        float by = bleeding_mask(uv + float2(0, screen_res.w * 3.0), bleeding, t);
        blood_grad = float2(bx - blood, by - blood);
        offset += blood_grad * 0.012;
    }

    // electro: the picture is bent a bit by the discharge
    float2 electro_seed = float2(actor_fx_1.w, frac(actor_fx_1.w * 7.31));
    [branch] if (electro > 0.001)
    {
        float n = s_fx_electro_noise.SampleLevel(smp_linear, uv * 1.5 + electro_seed + t * 0.02, 0).r;
        offset += (n - 0.5) * 0.008 * electro;
    }

    // fire: the hot air trembles near the fire
    float fire_mask = 0;
    float2 fire_uv = 0;
    [branch] if (fire > 0.001)
    {
        float ragged = value_noise(c * 3.0 + float2(0.0, t * 0.5));
        fire_mask = saturate((s_fx_fire_mask.SampleLevel(smp_rtlinear, uv, 0).r * 1.3 + smoothstep(0.5, 1.1, r) * 0.6) * (0.6 + 0.8 * ragged));
        float d = s_fx_fire.SampleLevel(smp_linear, c * 0.75 + float2(0.0, t * 0.3), 0).g - 0.5;
        fire_uv = c * 0.5 + float2(0.0, t * 0.25) + d * 0.1; // big soft spots, not tongues
        offset += float2(d, -abs(d)) * 0.012 * fire_mask * fire;
    }

    // chemical: the edges float
    float chem_mask = 0;
    [branch] if (chem > 0.001)
    {
        float u_shape = s_fx_chemical_mask.SampleLevel(smp_rtlinear, float2(uv.x, 0.5 + uv.y * 0.5), 0).b;
        float ragged = value_noise(c * 5.0 + float2(t * 0.15, -t * 0.1));
        chem_mask = saturate((u_shape * 1.5 + smoothstep(0.45, 1.05, r)) * (0.6 + 0.8 * ragged));
        float2 wobble = float2(value_noise(c * 3.0 + t * 0.4), value_noise(c * 3.0 - t * 0.35)) - 0.5;
        offset += wobble * 0.03 * chem_mask * chem; // S2: vignette distortion intensity 0.03
    }

    // psy: the edges float
    [branch] if (psy > 0.001)
        offset += (float2(value_noise(c * 2.5 + t * 0.5), value_noise(c * 2.5 - t * 0.45)) - 0.5) * 0.02 * psy * smoothstep(0.2, 0.9, r);

    // clouding of the mind: slow waves
    [branch] if (clouding > 0.001)
        offset += float2(sin(uv.y * 9.0 + t * 1.3), cos(uv.x * 7.0 + t * 1.1)) * 0.004 * clouding;

    // gas and steam: the air trembles in the clouds
    float gas_mask = 0;
    float steam_mask = 0;
    [branch] if (gas > 0.001)
        gas_mask = clouds_mask(c, r, t, 0.0);
    [branch] if (steam > 0.001)
        steam_mask = clouds_mask(c + 0.5, r, t, -0.006); // S2: Cloud speed Y -0.006
    offset += (gas_mask * gas + steam_mask * steam) * float2(sin(t * 1.7 + uv.y * 10.0), cos(t * 1.3 + uv.x * 8.0)) * 0.004;

    // emp: some lines of the picture jump to the sides
    [branch] if (emp > 0.001)
    {
        float band = floor(uv.y * 45.0);
        float tick = floor(t * 14.0);
        offset.x += step(1.0 - 0.18 * emp, hash12(float2(band, tick))) * (hash12(float2(band, tick + 5.3)) - 0.5) * 0.06 * emp;
    }

    // inner vision: the picture slowly floats (S2: DistortionSpeed -0.025)
    [branch] if (inner_vision > 0.001)
        offset += (float2(value_noise(c * 3.0 - t * 0.25), value_noise(c * 3.0 + 7.1 - t * 0.25)) - 0.5) * 0.015 * inner_vision;

    float2 suv = uv + offset;

    // gravity: the edges are pulled out (S2 expulsion), inner vision zooms in
    [branch] if (gravity + inner_vision > 0.001)
    {
        float2 d = suv - 0.5;
        float r2 = dot(d * float2(aspect, 1.0), d * float2(aspect, 1.0));
        d *= 1.0 - inner_vision * 0.08; // S2: ZoomLength
        d *= 1.0 - gravity * 0.3 * r2;
        suv = saturate(0.5 + d);
    }

    float3 col = s_image.SampleLevel(smp_rtlinear, suv, 0).rgb;

    // emp: the colors go apart (S2: Shift 0.01, Mult 3)
    [branch] if (emp > 0.001)
    {
        float sh = 0.03 * emp * (0.6 + 0.8 * hash12(float2(floor(t * 12.0), 3.1)));
        col.r = s_image.SampleLevel(smp_rtlinear, suv + float2(sh, sh * 0.3), 0).r;
        col.b = s_image.SampleLevel(smp_rtlinear, suv - float2(sh, -sh * 0.2), 0).b;
    }

    //////////////////////////////////////////////////////////////////////////
    // Low hp: the world loses colors, the edges are blurred, dark and red, the vignette slowly breathes
    [branch] if (low_hp > 0.001)
    {
        float inner = lerp(0.8, 0.25, saturate(low_hp)) - actor_fx_0.y * 0.025;
        float edge = smoothstep(inner, inner + 0.6, r + (value_noise(c * 4.0) - 0.5) * 0.15);
        float k = saturate(edge * (0.5 + 0.5 * low_hp));

        col = lerp(col, blur_disk(suv, 14.0 * k), saturate(k * 1.5));

        float g = luma(col);
        col = lerp(col, g.xxx, saturate(low_hp * 0.55 + k * 0.4));
        col = lerp(col, float3(0.566, 0.0, 0.0) * (0.25 + g * 1.3), k * 0.8); // BloodTint of S2
        col *= 1.0 - k * 0.4;
    }

    //////////////////////////////////////////////////////////////////////////
    // Electro: bolts on the edges, a cold flash, the picture is blurred
    [branch] if (electro > 0.001)
    {
        float k = electro;
        col = lerp(col, blur_disk(suv, 6.0), 0.4 * electro);

        // every discharge has its own set of bolts
        float2 buv = uv;
        buv.x = electro_seed.x > 0.5 ? 1.0 - buv.x : buv.x;
        buv.y = electro_seed.y > 0.5 ? 1.0 - buv.y : buv.y;
        float2 bolts = s_fx_electro.SampleLevel(smp_rtlinear, buv, 0).rg;

        float3 light = float3(1.33, 1.4, 2.0); // Light Color of S2
        col = lerp(col, luma(col) * float3(0.41, 0.48, 0.56) * 2.2, k * 0.35); // BackgraundLight of S2
        col += (bolts.r + bolts.g * 0.35) * light * 0.6 * k;

        float n = s_fx_electro_noise.SampleLevel(smp_linear, uv * 1.5 + electro_seed + t * 0.02, 0).r;
        col += pow(n, 4.0) * smoothstep(0.5, 1.0, r) * light * 0.4 * k;
    }

    //////////////////////////////////////////////////////////////////////////
    // Fire: tongues of fire from the bottom and the sides
    [branch] if (fire > 0.001)
    {
        // soft heat on the edges, it flickers with the slow fire noise (S2: Fire Pulsation Speed)
        float n = s_fx_fire.SampleLevel(smp_linear, fire_uv, 0).r;
        float k = saturate(fire_mask * fire * (0.55 + 0.7 * n) * (0.9 + 0.1 * sin(t * 3.8)));

        col = lerp(col, blur_disk(suv, 10.0), k * 0.6);
        col = lerp(col, col * float3(1.35, 0.8, 0.55) + float3(0.5, 0.14, 0.03) * 0.5, k * 0.75);
        col += float3(1.0, 0.42, 0.1) * k * k * 0.35;
    }

    //////////////////////////////////////////////////////////////////////////
    // Chemical: yellow-green edges with bubbles going up
    [branch] if (chem > 0.001)
    {
        float k = chem_mask * chem;

        float2 buv = c * 2.5 + float2(0.0, t * 0.4); // S2: bubbles tiling 5, speed 0.4
        float bubbles = s_fx_chemical.SampleLevel(smp_linear, float2(frac(buv.x), frac(buv.y) * 0.5), 0).b;

        col = lerp(col, luma(col) * float3(0.9, 1.0, 0.6), chem * 0.2);
        col = lerp(col, col * float3(1.1, 1.15, 0.35) + float3(0.5, 0.36, 0.0) * 0.35, k * 0.7); // S2: color, Vignette opacity 0.7
        col += bubbles * float3(0.88, 1.0, 0.29) * 0.8 * k * k; // S2: bubbles color, gradient bubbles power 2
    }

    //////////////////////////////////////////////////////////////////////////
    // Bleeding: blood runs down from the top, the edges are red
    [branch] if (bleeding > 0.001)
    {
        // the blood is a thick liquid: it is lit from the top and has a highlight (the bump from the gradient of the blood)
        col = lerp(col, blood_shade(col, blood_grad * 15.0), blood * 0.92);
        col = lerp(col, col * float3(0.65, 0.0, 0.0), smoothstep(0.55, 1.1, r) * bleeding * 0.5); // Vignette color of S2
    }

    //////////////////////////////////////////////////////////////////////////
    // Hit: spots of blood and a dark vignette on the side the hit came from
    [branch] if (hit > 0.001)
    {
        col *= 1.0 - hit_dark * 0.75; // S2: VignetteOpacity 0.75
        col = lerp(col, blur_disk(suv, 4.0), hit_spots * 0.6);
        col = lerp(col, blood_shade(col, hit_bump), hit_spots * 0.85);
    }

    //////////////////////////////////////////////////////////////////////////
    // Gravity: the edges are stretched to the center and back
    [branch] if (gravity > 0.001)
        col = lerp(col, blur_radial(suv, 0.25 * gravity), saturate(smoothstep(0.1, 0.8, r) * gravity * 1.5));

    //////////////////////////////////////////////////////////////////////////
    // Inner vision: cyan edges, blurred to the center
    [branch] if (inner_vision > 0.001)
    {
        float m = smoothstep(0.3, 1.0, r); // S2: MaskRadius 1, MaskDensity 3
        col = lerp(col, blur_radial(suv, 0.08 * inner_vision), m * inner_vision);
        col = lerp(col, col * float3(0.42, 0.91, 2.0) * 0.8 + float3(0.03, 0.08, 0.14), saturate(m * inner_vision * 0.75 + inner_vision * 0.15)); // S2: TintColor
    }

    //////////////////////////////////////////////////////////////////////////
    // Clouding of the mind (S2 drunkenness): double vision, blur, the colors and the light float
    [branch] if (clouding > 0.001)
    {
        float2 dv = float2(sin(t * 0.9), cos(t * 0.7)) * 0.012 * clouding;
        col = lerp(col, s_image.SampleLevel(smp_rtlinear, suv + dv, 0).rgb, 0.45 * clouding);
        col = lerp(col, blur_disk(suv, 10.0 * clouding), saturate(clouding * (0.25 + 0.6 * smoothstep(0.2, 0.9, r))));
        col = lerp(luma(col).xxx, col, 1.0 - clouding * (0.35 + 0.25 * sin(t * 0.5))); // S2: Saturation min/max
        col *= 1.0 + 0.12 * clouding * sin(t * 0.8); // S2: Lightness min/max
        col = lerp(col, col * float3(0.92, 1.05, 0.8), clouding * 0.35); // S2: Background color (green)
        col *= 1.0 - smoothstep(0.4, 1.1, r) * clouding * 0.5; // S2: Vignette 20..40
    }

    //////////////////////////////////////////////////////////////////////////
    // Psy field (S2 PsySepia, PsyBlur): the picture echoes to the center, yellow overlay, blurred dark edges, it slowly pulses
    [branch] if (psy > 0.001)
    {
        float k = psy * (0.85 + 0.15 * sin(t * 1.7));
        float m = saturate(r * 1.15); // S2: Radius 1.5, Density 1

        // the cell blur: smaller copies of the picture to the center (S2: NumberIteration 4, UVScale 0.95, Cell_Blur_Scale 1.2)
        float2 wob = (float2(value_noise(c * 1.5 + t * 0.4), value_noise(c * 1.5 - t * 0.35)) - 0.5) * 0.006;
        float3 echo = 0;
        float wsum = 0;
        [unroll] for (int i = 1; i <= 4; i++)
        {
            float w = 1.0 / i;
            echo += s_image.SampleLevel(smp_rtlinear, 0.5 + (suv - 0.5) * pow(0.95, i * 1.2) + wob * i, 0).rgb * w;
            wsum += w;
        }
        col = lerp(col, echo / wsum, saturate(k * (0.3 + 0.5 * m)));

        // the edges are blurred and darker (S2 PsyBlur: BlurStrength 4, Multipy 0.688, Add -0.072, Power 0.82)
        col = lerp(col, blur_radial(suv, 0.08 * k), saturate(m * m * k * 1.2));
        col = lerp(col, pow(saturate(col * 0.688 + 0.02), 0.82), m * k);

        // the yellow filter: overlay + a bit of sepia, more contrast (S2: FiltrColor, ColorCorrect_Overlay 0.3, Contrast Power)
        const float3 filtr = float3(0.984, 0.916, 0.476);
        float3 ov = col < 0.5 ? 2.0 * col * filtr : 1.0 - 2.0 * (1.0 - col) * (1.0 - filtr);
        col = lerp(col, ov, saturate(k * 0.6));
        col = lerp(col, luma(col) * filtr * 1.1, k * 0.3);
        col = saturate((col - 0.5) * (1.0 + 0.35 * k) + 0.5);

        col += (hash12(uv * screen_res.xy + frame) - 0.5) * 0.05 * k; // S2: NoiseInt 0.05
    }

    //////////////////////////////////////////////////////////////////////////
    // Psy vision (S2 PseudoBrain): the brain shows through, the world around is blurred. For the scenes
    [branch] if (psy_brain > 0.001)
    {
        float k = psy_brain;
        // S2: MaskRadius 0.55, MaskSoftness 0.65, MaskDensity 3
        float mask = 1.0 - smoothstep(0.55 - 0.325, 0.55 + 0.325, r);
        col = lerp(col, blur_radial(suv, 0.12 * k), (1.0 - mask) * k); // S2: BlurIntensity 1, VignetteBlurDistortion 1
        col = lerp(col, luma(col).xxx * 0.8, k * 0.4);

        // a frame of the atlas, then the next ones, they float a bit
        float ph = t * 0.35;
        float f0 = fmod(actor_fx_6.z + floor(ph), 4.0);
        float2 buv = uv + (float2(value_noise(c * 2.0 + t * 0.3), value_noise(c * 2.0 - t * 0.3)) - 0.5) * 0.03;
        float3 brain = lerp(psy_frame(buv, f0), psy_frame(buv, fmod(f0 + 1.0, 4.0)), smoothstep(0.7, 1.0, frac(ph)));
        brain = pow(saturate(brain), 1.5) * 1.15; // S2: Contrast 1.5, ImageIntensity 1.15

        float flicker = 0.85 + 0.15 * sin(t * 2.1) * sin(t * 0.77 + 1.3);
        col = 1.0 - (1.0 - col) * (1.0 - saturate(brain * k * flicker * lerp(0.3, 1.0, mask))); // screen blend
    }

    //////////////////////////////////////////////////////////////////////////
    // Gas: rusty clouds on the edges
    [branch] if (gas > 0.001)
    {
        float k = gas_mask * gas;
        col = lerp(col, blur_disk(suv, 10.0), k * 0.6);
        col = lerp(col, float3(0.53, 0.08, 0.011) * (0.35 + luma(col) * 1.2) + 0.03, k * 0.8); // S2: Cloud color
    }

    //////////////////////////////////////////////////////////////////////////
    // Steam: white clouds on the edges
    [branch] if (steam > 0.001)
    {
        float k = steam_mask * steam;
        col = lerp(col, blur_disk(suv, 12.0), k * 0.7);
        col = lerp(col, float3(0.92, 0.86, 0.81) * (0.55 + 0.45 * luma(col)), k * 0.85); // S2: Cloud color
    }

    //////////////////////////////////////////////////////////////////////////
    // Suppression: the sides and the top are blurred and dark
    [branch] if (suppression > 0.001)
    {
        float hor = pow(saturate(abs(uv.x - 0.5) * 2.0), 5.73) * 0.9; // S2: Horizontal intencity 0.45, power 5.73
        float top = pow(saturate(1.0 - uv.y), 10.0) * 0.9; // S2: Top intencity 0.45, power 10
        float m = saturate(hor + top + smoothstep(0.5, 1.1, r) * 0.5) * suppression;
        col = lerp(col, blur_disk(suv, 12.0), saturate(m * 1.3)); // S2: blur intensity 1.3
        float3 lv = pow(saturate(col * 0.432 + 0.016), 0.662); // S2: Multipy 0.432, Add 0.016, Power 0.662
        col = lerp(col, lerp(lv, luma(lv).xxx, 0.376), m); // S2: Contrast 0.376
        col *= 1.0 - suppression * 0.1;
    }

    //////////////////////////////////////////////////////////////////////////
    // Radiation: single gray pixels here and there, close to the edges only
    [branch] if (rad > 0.001)
    {
        // S2 has the day and the night settings: at night the effect is smaller
        float night = 1.0 - saturate(luma(L_sun_color.rgb) * 2.0);
        float pulsation = 0.8 + 0.2 * sin(t * 2.3);

        float inner = lerp(1.0, 0.15, saturate(rad)) + night * 0.1;
        float edge = smoothstep(inner, inner + 0.5, r);
        // the edge is not a circle, the noise eats it (S2: edges noise tiling 7)
        edge = saturate(edge * (0.5 + value_noise(c * 7.0 + t * 0.3)));

        // the grain cells of 2x2 px
        float2 cell = floor(uv * screen_res.xy * 0.5);
        float n = hash12(cell + frame * float2(17.13, 7.31));
        float density = rad * 0.05 * edge * pulsation; // the part of the cells that shine
        float spark = smoothstep(1.0 - density, 1.0 - density * 0.5, n);

        // every pixel has its own gray: from dark to light
        float g = lerp(0.12, 0.75, pow(hash12(cell * 1.7 + frame), 1.5));
        float3 rad_col = float3(g * 0.25, g, g * 0.2);
        col = lerp(col, rad_col, spark * 0.85);

        // a fine grain under the pixels
        col += (hash12(uv * screen_res.xy + frame * 3.1) - 0.5) * 0.05 * rad * edge;

        // desaturation and the cold vignette (Color vignette of S2)
        col = lerp(col, luma(col).xxx, rad * edge * 0.4);
        col = lerp(col, col * float3(0.205, 0.221, 0.292) * 3.0, rad * edge * 0.25);
    }

    //////////////////////////////////////////////////////////////////////////
    // Sleepy: blurred, dark. The eyelids are drawn over the final picture (ogsr_actor_fx_lids.ps): the bloom is added
    // after this pass, the closed eyes would show the glow of the scene
    [branch] if (sleepy > 0.001)
    {
        col = lerp(col, blur_radial(suv, 0.06 * sleepy), sleepy * 0.5); // S2: RadialBlur IntensityMultiplier 0.4
        col *= 1.0 - smoothstep(0.3, 1.1, r) * sleepy * 0.6; // S2: Sleepiness vignette 0.6
    }

    return float4(col, 1.0);
}
