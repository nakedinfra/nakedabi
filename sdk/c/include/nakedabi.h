/*
 * NakedABI v1 — Minimal Bare-Metal Application Binary Interface
 * License: Apache-2.0
 *
 * Freestanding C/C++ header. Zero POSIX, zero libc required.
 * Calling conventions:
 *   x86-64 : System V AMD64 ABI (little-endian)
 *   ARM64  : AAPCS64 (little-endian)
 */
#ifndef NAKEDABI_H
#define NAKEDABI_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define NAKEDABI_VERSION_MAJOR 1u
#define NAKEDABI_VERSION_MINOR 0u
#define NAKEDABI_VERSION_PACKED ((NAKEDABI_VERSION_MAJOR << 16) | NAKEDABI_VERSION_MINOR)

#define NAKEDABI_ARCH_X86_64  1u
#define NAKEDABI_ARCH_AARCH64 2u
#define NAKEDABI_ARCH_RISCV64 3u

/* Status codes (1:1 aligned with NakedCore.Status_Code) */
typedef uint32_t naked_status_t;
enum {
    NAKED_OK              = 0u,
    NAKED_ERR_NOT_INIT    = 1u,
    NAKED_ERR_INVALID_ARG = 2u,
    NAKED_ERR_OUT_OF_MEM  = 3u,
    NAKED_ERR_QUOTA       = 4u,
    NAKED_ERR_CAPACITY    = 5u,
    NAKED_ERR_WOULD_BLOCK = 6u,
    NAKED_ERR_NOT_FOUND   = 7u,
    NAKED_ERR_EXISTS      = 8u,
    NAKED_ERR_INVALID_ST  = 9u,
    NAKED_ERR_MALFORMED   = 10u,
    NAKED_ERR_CHECKSUM    = 11u,
    NAKED_ERR_DEVICE      = 12u,
    NAKED_ERR_TIMEOUT     = 13u,
    NAKED_ERR_UNAUTH      = 14u,
    NAKED_ERR_ABI_MISMATCH= 15u,
    NAKED_ERR_CPU_EXHAUST = 16u
};

/* Capability bitmask */
typedef uint64_t naked_cap_t;
enum {
    NAKED_CAP_NONE    = 0x0000ULL,
    NAKED_CAP_MEM     = 0x0001ULL,
    NAKED_CAP_NET     = 0x0002ULL,
    NAKED_CAP_BUS     = 0x0004ULL,
    NAKED_CAP_STORAGE = 0x0008ULL,
    NAKED_CAP_TIME    = 0x0010ULL,
    NAKED_CAP_TASK    = 0x0020ULL,
    NAKED_CAP_EVENT   = 0x0040ULL,
    NAKED_CAP_LOG     = 0x0080ULL,
    NAKED_CAP_CAP     = 0x0100ULL
};

#define NAKED_BUS_PAYLOAD_MAX 128u
#define NAKED_BUS_RING_CAP    16u
#define NAKED_NET_FRAME_MAX   1514u
#define NAKED_STORAGE_BLK_SZ  512u

/* Boot descriptor passed to naked_main() */
typedef struct naked_boot_info {
    uint32_t    abi_version;
    uint32_t    arch;
    uint32_t    tenant_id;
    uint32_t    _pad0;
    naked_cap_t granted_caps;
    uint64_t    mem_limit_bytes;
    uint64_t    cpu_budget_us;
    uint64_t    cpu_period_us;
} naked_boot_info_t;

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(sizeof(naked_boot_info_t) == 48, "naked_boot_info_t must be 48 bytes");
_Static_assert(offsetof(naked_boot_info_t, granted_caps) == 16, "granted_caps offset");
#endif

/* Application entry point implemented by guest application */
naked_status_t naked_main(const naked_boot_info_t *boot);

/* Core ABI surface (implemented by NakedABI runtime / NakedHyper gateway) */
naked_status_t naked_app_negotiate(uint32_t requested_version);
void           naked_app_exit(naked_status_t code);

naked_status_t naked_mem_alloc(uint32_t tenant_id, uint32_t size, uint32_t *out_handle);
naked_status_t naked_mem_free(uint32_t tenant_id, uint32_t handle);

naked_status_t naked_bus_send(uint32_t channel_id, uint32_t caller_id,
                              const uint8_t *buf, uint32_t len);
naked_status_t naked_bus_recv(uint32_t channel_id, uint32_t caller_id,
                              uint8_t *out_buf, uint32_t cap, uint32_t *out_len);

naked_status_t naked_log_write(uint32_t tenant_id, const uint8_t *msg, uint32_t len);
naked_status_t naked_time_now_ns(uint32_t tenant_id, uint64_t *out_ns);
naked_status_t naked_task_charge_us(uint32_t tenant_id, uint64_t used_us);
naked_status_t naked_event_post(uint32_t tenant_id, uint64_t bits);
naked_status_t naked_event_take(uint32_t tenant_id, uint64_t *out_bits);
naked_status_t naked_cap_drop(uint32_t tenant_id, naked_cap_t drop_mask);

#ifdef __cplusplus
}
#endif

#endif /* NAKEDABI_H */
