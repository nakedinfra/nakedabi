//! Cross-language NakedBus PoC: Zig Subscriber (Channel 0 -> Tenant 2)
const abi = @import("nakedabi.zig");

export fn naked_zig_subscribe(boot: *const abi.BootInfo) callconv(.c) abi.Status {
    var buf: [abi.BUS_PAYLOAD_MAX]u8 = undefined;
    var out_len: u32 = 0;
    const st = abi.naked_bus_recv(0, boot.tenant_id, &buf, abi.BUS_PAYLOAD_MAX, &out_len);
    if (st != abi.OK) return st;
    return abi.log(boot.tenant_id, buf[0..out_len]);
}
