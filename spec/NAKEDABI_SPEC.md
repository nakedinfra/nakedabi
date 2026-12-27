# NakedABI v1 Specification

- **Version:** `1.0` (`NAKEDABI_VERSION_PACKED = 0x0001_0000`)
- **Endianness:** Little-endian on `x86_64` and `aarch64`.
- **Calling Conventions:**
  - `x86_64`: System V AMD64 ABI.
  - `aarch64`: AAPCS64.
- **Entry Point:** `_naked_start(const naked_boot_info_t *boot)` negotiates ABI version and calls `naked_main(boot)`.
- **Struct Layout:** `naked_boot_info_t` is 48 bytes, explicitly padded (`_Static_assert` enforced in `sdk/c/include/nakedabi.h`).
- **Status Codes:** 1:1 aligned with `NakedCore.Status_Code` (`0 = OK` .. `14 = ERR_UNAUTHORIZED`, plus `15 = ERR_ABI_MISMATCH`, `16 = ERR_CPU_EXHAUST`).
- **Capabilities:** 64-bit bitmask (`CAP_MEM`, `CAP_NET`, `CAP_BUS`, `CAP_STORAGE`, `CAP_TIME`, `CAP_TASK`, `CAP_EVENT`, `CAP_LOG`, `CAP_CAP`). Unknown/forged bits are rejected. `naked_cap_drop` is monotone (never escalates).
- **NakedBus:** 16-slot unidirectional `128 B` SPSC rings matching `NakedHyper_Bus`, with explicit producer/consumer authorization and epoch tracking.
- **Loader / W^X:** Guest ELF linker scripts (`sdk/linker/x86_64_guest.ld`, `sdk/linker/aarch64_guest.ld`) separate `RX` / `RO` / `RW` `PT_LOAD` segments and leave `0..16 MiB` unmapped on `x86_64`.
