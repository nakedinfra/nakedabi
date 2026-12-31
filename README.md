<p align="center">
  <img src="assets/logo.svg" alt="NakedABI logo" width="128" height="128" />
</p>

# NakedABI (`v1.0`)

**One formally verifiable infrastructure core. Multiple programming languages. Zero conventional operating system dependency.**

`NakedABI` is a minimal, versioned, language-independent Application Binary Interface for the [NakedInfra](https://github.com/nakedinfra) ecosystem (`NakedCore`, `NakedHyper`, `NakedBus`).

```text
C / C++ / Rust (no_std) / Zig / Ada-SPARK / TinyGo
                     |
                  NakedSDK
                     |
                  NakedABI (v1.0)
                     |
           NakedCore / NakedBus
                     |
                 NakedHyper
                     |
             Physical Hardware
```

## Status (Honest Engineering Summary)

| Component | Status | Evidence |
| --- | --- | --- |
| SPARK core (`src/nakedabi*.ad[sb]`) | **Implemented & Proved** | **`gnatprove --level=2`: 96/96 checks proved** (44 Flow, 52 Provers, 0 errors, 0 warnings, 0 `pragma Assume`) |
| Host unit & security tests (`tests/test_nakedabi.adb`) | **Verified** | **7/7 PASS** (version negotiation, forged cap reject, mem/CPU budget, Tenant 2 isolation, 16×128 B `NakedBus`, clock/event/log, monotone `Cap_Drop`) |
| C freestanding SDK & PoC (`sdk/c/`, `examples/hello_c/`) | **Verified** | Compiles cleanly with `clang -std=c11 -ffreestanding -Wall -Wextra -Werror` |
| Rust `#![no_std]` SDK & PoC (`sdk/rust/`, `examples/hello_rust/`) | **Verified** | Compiles cleanly with `rustc -C panic=abort` |
| Zig freestanding SDK & PoC (`sdk/zig/`, `examples/hello_zig/`) | **Verified** | Compiles cleanly with Zig `0.17.1` (`callconv(.c)`) |
| TLA+ model (`specs/NakedABI.tla`) | **Authored** | Safety invariants modeled (TLC run pending CI) |
| Live bare-metal QEMU multi-language runner (`nakedabi_kernel.elf`, **50 KB**) | **Verified live in QEMU** | `x86_64` zero OS/libc/POSIX: **C + Rust `#![no_std]` + Zig `0.17.1` + SPARK/Ada**, **C → Zig `NakedBus` pub/sub**, live `ERR_OUT_OF_MEM`, `ERR_CPU_EXHAUST`, `ERR_UNAUTHORIZED` enforcement |
| Live `NakedHyper` hypercall gateway (hardware-isolated untrusted cells) | **Planned (next milestone)** | Guest linker scripts (`x86_64`, `aarch64`) ready; hypercall trap wiring into `NakedHyper` pending |
| `naked_net` / `naked_storage` full ABI shims | **Planned** | Constants and capability bits (`CAP_NET`, `CAP_STORAGE`) defined; reusing `NakedCore.Networking` & `NakedCore.Storage` |

## License

Apache License 2.0 (`LICENSE`).
