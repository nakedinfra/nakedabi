/* Minimal freestanding C startup stub for NakedABI v1 Guest ABI cells */
#include "nakedabi.h"

void _naked_start(const naked_boot_info_t *boot) {
    if (!boot || naked_app_negotiate(NAKEDABI_VERSION_PACKED) != NAKED_OK) {
        naked_app_exit(NAKED_ERR_ABI_MISMATCH);
        for (;;) {}
    }
    naked_status_t rc = naked_main(boot);
    naked_app_exit(rc);
    for (;;) {}
}
