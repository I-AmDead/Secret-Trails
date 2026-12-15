// The glow of hot weapon parts (material models\weapon_heat, its emissive pass; agent/game_PLAN_tarkov_overheat.md O5): Tarkov's USEHEAT
// term of its weapon shader, from the disassembly. CSkeletonX fills m_heat_glow per draw from the model's boxes (Tarkov's HotObject):
//   [0] x intensity ((celsius - 30) x 0.1)^2, y box count; [1] the boxes' VisibleHeatAlpha; [2 + 3i ..] the rows of box i's matrix from
//   the vertex shader's object space to the unit box
#ifndef MODEL_HEAT_H
#define MODEL_HEAT_H

struct v2p_heat
{
    float4 hpos : SV_Position;
    float3 P : TEXCOORD0; // the skinned object space (the boxes' matrices start here)
    float3 N : TEXCOORD1; // view space
    float3 Pe : TEXCOORD2; // view space
};

#endif
