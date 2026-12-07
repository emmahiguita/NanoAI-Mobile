#include "nano_graph_physics.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace {

constexpr int32_t kStackNodeLimit = 256;
constexpr float kMinRestLen = 90.0f;
constexpr float kMaxRestLen = 380.0f;
constexpr float kCoulombQ = 65000.0f;
constexpr float kSoftening = 2400.0f;
constexpr float kCutoffSq = 155.0f * 155.0f;
constexpr float kMaxSpeed = 720.0f;
constexpr float kPadX = 72.0f;
constexpr float kPadY = 72.0f;
constexpr float kMinZ = -150.0f;
constexpr float kMaxZ = 150.0f;

inline void accumulate_springs(
    int32_t node_count,
    const float* pos_xyz,
    const float* anchor_xyz,
    float* forces,
    int32_t edge_count,
    const int32_t* edge_from,
    const int32_t* edge_to,
    bool free_mode
) {
    const float k_spring = free_mode ? 2.4f : 1.8f;
    for (int32_t e = 0; e < edge_count; ++e) {
        const int32_t a = edge_from[e];
        const int32_t b = edge_to[e];
        if (a < 0 || a >= node_count || b < 0 || b >= node_count) continue;
        const int32_t ia = a * 3;
        const int32_t ib = b * 3;

        const float dx = pos_xyz[ib] - pos_xyz[ia];
        const float dy = pos_xyz[ib + 1] - pos_xyz[ia + 1];
        const float dz = pos_xyz[ib + 2] - pos_xyz[ia + 2];
        const float dist = std::sqrt(dx * dx + dy * dy + dz * dz);
        if (dist < 0.001f) continue;

        // Longitud natural derivada de la distancia 3D entre anclas para equilibrio sereno
        const float adx = anchor_xyz[ib] - anchor_xyz[ia];
        const float ady = anchor_xyz[ib + 1] - anchor_xyz[ia + 1];
        const float adz = anchor_xyz[ib + 2] - anchor_xyz[ia + 2];
        const float rest_len = std::clamp(
            std::sqrt(adx * adx + ady * ady + adz * adz),
            kMinRestLen,
            kMaxRestLen
        );

        const float mag = k_spring * (dist - rest_len) / dist;
        const float fx = dx * mag;
        const float fy = dy * mag;
        const float fz = dz * mag;
        forces[ia] += fx;
        forces[ia + 1] += fy;
        forces[ia + 2] += fz;
        forces[ib] -= fx;
        forces[ib + 1] -= fy;
        forces[ib + 2] -= fz;
    }
}

inline void accumulate_coulomb(int32_t n, const float* pos_xyz, float* forces) {
    for (int32_t i = 0; i < n; ++i) {
        const int32_t ii = i * 3;
        for (int32_t j = i + 1; j < n; ++j) {
            const int32_t jj = j * 3;
            const float dx = pos_xyz[ii] - pos_xyz[jj];
            const float dy = pos_xyz[ii + 1] - pos_xyz[jj + 1];
            const float dz = pos_xyz[ii + 2] - pos_xyz[jj + 2];
            const float d2 = dx * dx + dy * dy + dz * dz;
            if (d2 > kCutoffSq) continue;

            const float mag = kCoulombQ / (d2 + kSoftening);
            const float dist = std::sqrt(d2);
            const float inv = dist > 0.001f ? (1.0f / dist) : 0.0f;
            const float nx = inv > 0.0f ? dx * inv : 0.85f;
            const float ny = inv > 0.0f ? dy * inv : 0.42f;
            const float nz = inv > 0.0f ? dz * inv : 0.30f;

            const float fx = nx * mag;
            const float fy = ny * mag;
            const float fz = nz * mag;
            forces[ii] += fx;
            forces[ii + 1] += fy;
            forces[ii + 2] += fz;
            forces[jj] -= fx;
            forces[jj + 1] -= fy;
            forces[jj + 2] -= fz;
        }
    }
}

}  // namespace

extern "C" float nano_graph_step_3d(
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
) {
    if (node_count <= 0 || !pos_xyz || !vel_xyz || !anchor_xyz || !mass || !flags || !params) {
        return 0.0f;
    }

    const float dt = std::clamp(params[0], 0.001f, 0.033f);
    const float max_x = std::max(kPadX, params[1] - kPadX);
    const float max_y = std::max(kPadY, params[2] - kPadY);
    const bool free_mode = params[3] > 0.5f;
    const float time_sec = params[4];
    const float live_energy = std::clamp(params[5], 0.0f, 1.0f);

    float stack_forces[kStackNodeLimit * 3] = {};
    std::vector<float> heap_forces;
    float* forces = stack_forces;
    if (node_count > kStackNodeLimit) {
        heap_forces.assign(static_cast<size_t>(node_count) * 3, 0.0f);
        forces = heap_forces.data();
    }

    if (edge_count > 0 && edge_from && edge_to) {
        accumulate_springs(
            node_count, pos_xyz, anchor_xyz, forces,
            edge_count, edge_from, edge_to, free_mode
        );
    }
    accumulate_coulomb(node_count, pos_xyz, forces);

    const float damping = std::powf(0.89f, dt * 60.0f);
    const float turb_amp = 18.0f * live_energy;
    float total_kinetic = 0.0f;

    for (int32_t i = 0; i < node_count; ++i) {
        const int32_t idx = i * 3;
        const bool pinned = (flags[i] & 1u) != 0;
        const bool is_core = (flags[i] & 2u) != 0;
        const float m = std::max(0.2f, mass[i]);
        const float inv_m = 1.0f / m;

        const float z_accel = (anchor_xyz[idx + 2] - pos_xyz[idx + 2]) * 10.0f;
        const float z_force = pinned ? 0.0f : (forces[idx + 2] * inv_m);
        vel_xyz[idx + 2] = (vel_xyz[idx + 2] + (z_accel + z_force) * dt) * damping;
        pos_xyz[idx + 2] = std::clamp(pos_xyz[idx + 2] + vel_xyz[idx + 2] * dt, kMinZ, kMaxZ);

        if (pinned) continue;

        float fx = forces[idx];
        float fy = forces[idx + 1];
        if (turb_amp > 0.35f) {
            fx += turb_amp * std::cosf(pos_xyz[idx + 1] * 0.011f + time_sec * 1.3f);
            fy += turb_amp * std::sinf(pos_xyz[idx] * 0.011f + time_sec * 1.1f);
        }

        const float k_home = is_core ? 5.5f : (free_mode ? 0.35f : 2.6f);
        fx += (anchor_xyz[idx] - pos_xyz[idx]) * k_home;
        fy += (anchor_xyz[idx + 1] - pos_xyz[idx + 1]) * k_home;

        float vx = (vel_xyz[idx] + fx * inv_m * dt) * damping;
        float vy = (vel_xyz[idx + 1] + fy * inv_m * dt) * damping;
        const float vz = vel_xyz[idx + 2];
        const float speed = std::sqrt(vx * vx + vy * vy);
        if (speed > kMaxSpeed) {
            const float scale = kMaxSpeed / speed;
            vx *= scale;
            vy *= scale;
        }

        const float next_x = pos_xyz[idx] + vx * dt;
        const float next_y = pos_xyz[idx + 1] + vy * dt;
        const float clamped_x = std::clamp(next_x, kPadX, max_x);
        const float clamped_y = std::clamp(next_y, kPadY, max_y);
        if (clamped_x != next_x) vx = -vx * 0.30f;
        if (clamped_y != next_y) vy = -vy * 0.30f;

        pos_xyz[idx] = clamped_x;
        pos_xyz[idx + 1] = clamped_y;
        vel_xyz[idx] = vx;
        vel_xyz[idx + 1] = vy;

        total_kinetic += 0.5f * m * (vx * vx + vy * vy + vz * vz);
    }

    return total_kinetic;
}
