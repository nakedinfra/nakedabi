/* NakedABI v1 Guest ABI Linker Script — x86_64 (NakedHyper cell RAM starts at 0x01000000; 0..16 MiB unmapped) */
ENTRY(_naked_start)

SECTIONS {
    . = 0x01000000;

    .text ALIGN(4096) : {
        *(.text._naked_start)
        *(.text .text.*)
    } :rx

    .rodata ALIGN(4096) : {
        *(.rodata .rodata.*)
    } :ro

    .data ALIGN(4096) : {
        *(.data .data.*)
    } :rw

    .bss ALIGN(4096) : {
        __bss_start = .;
        *(.bss .bss.* COMMON)
        __bss_end = .;
    } :rw

    /DISCARD/ : {
        *(.eh_frame .comment .note.*)
    }
}

PHDRS {
    rx PT_LOAD FLAGS(5); /* R | X (W^X enforced) */
    ro PT_LOAD FLAGS(4); /* R */
    rw PT_LOAD FLAGS(6); /* R | W */
}
