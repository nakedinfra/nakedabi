//! NakedABI v1 — Freestanding Zig bindings (Apache-2.0).

pub const ABI_VERSION_MAJOR: u32 = 1;
pub const ABI_VERSION_MINOR: u32 = 0;
pub const ABI_VERSION_PACKED: u32 = (ABI_VERSION_MAJOR << 16) | ABI_VERSION_MINOR;

pub const BUS_PAYLOAD_MAX: usize = 128;
pub const BUS_RING_CAP: usize = 16;

pub const Status = u32;
pub const OK: Status = 0;
pub const ERR_OUT_OF_MEM: Status = 3;
pub const ERR_WOULD_BLOCK: Status = 6;
pub const ERR_UNAUTHORIZED: Status = 14;
pub const ERR_ABI_MISMATCH: Status = 15;
pub const ERR_CPU_EXHAUST: Status = 16;

pub const CapMask = u64;
pub const CAP_MEM: CapMask = 0x0001;
pub const CAP_NET: CapMask = 0x0002;
pub const CAP_BUS: CapMask = 0x0004;
pub const CAP_STORAGE: CapMask = 0x0008;
pub const CAP_TIME: CapMask = 0x0010;
pub const CAP_TASK: CapMask = 0x0020;
pub const CAP_EVENT: CapMask = 0x0040;
pub const CAP_LOG: CapMask = 0x0080;
pub const CAP_CAP: CapMask = 0x0100;

pub const BootInfo = extern struct {
    abi_version: u32,
    arch: u32,
    tenant_id: u32,
    _pad0: u32,
    granted_caps: CapMask,
    mem_limit_bytes: u64,
    cpu_budget_us: u64,
    cpu_period_us: u64,
};

pub extern "C" fn naked_app_negotiate(requested_version: u32) callconv(.c) Status;
pub extern "C" fn naked_app_exit(code: Status) callconv(.c) void;
pub extern "C" fn naked_mem_alloc(tenant_id: u32, size: u32, out_handle: *u32) callconv(.c) Status;
pub extern "C" fn naked_mem_free(tenant_id: u32, handle: u32) callconv(.c) Status;
pub extern "C" fn naked_bus_send(channel_id: u32, caller_id: u32, buf: [*]const u8, len: u32) callconv(.c) Status;
pub extern "C" fn naked_bus_recv(channel_id: u32, caller_id: u32, out_buf: [*]u8, cap: u32, out_len: *u32) callconv(.c) Status;
pub extern "C" fn naked_log_write(tenant_id: u32, msg: [*]const u8, len: u32) callconv(.c) Status;
pub extern "C" fn naked_time_now_ns(tenant_id: u32, out_ns: *u64) callconv(.c) Status;
pub extern "C" fn naked_task_charge_us(tenant_id: u32, used_us: u64) callconv(.c) Status;
pub extern "C" fn naked_cap_drop(tenant_id: u32, drop_mask: CapMask) callconv(.c) Status;

pub fn log(tenant_id: u32, msg: []const u8) Status {
    return naked_log_write(tenant_id, msg.ptr, @intCast(msg.len));
}
