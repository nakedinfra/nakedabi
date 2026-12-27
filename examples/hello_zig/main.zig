//! PoC 3: Freestanding Hello World in Zig using NakedABI v1.
const abi = @import("nakedabi.zig");

export fn naked_main(boot: *const abi.BootInfo) callconv(.c) abi.Status {
    if ((boot.granted_caps & abi.CAP_LOG) == 0) {
        return abi.ERR_UNAUTHORIZED;
    }
    return abi.log(boot.tenant_id, "hello from Zig over NakedABI v1\n");
}
