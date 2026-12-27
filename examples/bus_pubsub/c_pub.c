/* Cross-language NakedBus PoC: C Publisher (Tenant 1 -> Channel 0) */
#include "nakedabi.h"

naked_status_t naked_c_publish(const naked_boot_info_t *boot) {
    static const uint8_t msg[] = "NakedBus msg from C publisher -> Zig subscriber\n";
    return naked_bus_send(0, boot->tenant_id, msg, (uint32_t)(sizeof(msg) - 1));
}
