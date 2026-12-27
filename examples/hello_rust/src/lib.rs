//! PoC 2: Freestanding `#![no_std]` Hello World in Rust using NakedABI v1.
#![no_std]

use core::panic::PanicInfo;
use nakedabi::{BootInfo, Status, CAP_LOG, ERR_UNAUTHORIZED};

#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    loop {}
}

#[no_mangle]
pub extern "C" fn naked_rust_main(boot: *const BootInfo) -> Status {
    if boot.is_null() {
        return ERR_UNAUTHORIZED;
    }
    let info = unsafe { &*boot };
    if (info.granted_caps & CAP_LOG) == 0 {
        return ERR_UNAUTHORIZED;
    }
    nakedabi::log(info.tenant_id, b"hello from Rust no_std over NakedABI v1\n")
}
