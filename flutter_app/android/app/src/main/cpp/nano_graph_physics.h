#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Ejecuta un paso de simulación física 3D in-place sobre grafos MCP.
///
/// Parámetros en [params]: [0]=dt, [1]=width, [2]=height, [3]=free_mode,
/// [4]=time_sec, [5]=live_energy. Flags por nodo: bit 0=pinned, bit 1=core.
/// Retorna la energía cinética total resultante.
__attribute__((visibility("default")))
float nano_graph_step_3d(
    int32_t node_count,
    float* pos_xyz,
    float* vel_xyz,
    const float* anchor_xyz,
    const float* mass,
    const uint8_t* flags,
    int32_t edge_count,
    const int32_t* edge_from,
    const int32_t* edge_to,
    const float* params
);

#ifdef __cplusplus
}
#endif
