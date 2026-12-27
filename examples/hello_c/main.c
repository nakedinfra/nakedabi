/* PoC 1: Freestanding Hello World in C using NakedABI v1 */
#include "nakedabi.h"

naked_status_t naked_main(const naked_boot_info_t *boot) {
    static const uint8_t msg[] = "hello from C over NakedABI v1\n";
    if ((boot->granted_caps & NAKED_CAP_LOG) == 0) {
        return NAKED_ERR_UNAUTH;
    }
    return naked_log_write(boot->tenant_id, msg, (uint32_t)(sizeof(msg) - 1));
}
