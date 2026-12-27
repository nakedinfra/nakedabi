------------------------------------------------------------------------------
--  NakedABI v1 — Minimal Language-Independent Bare-Metal ABI Contract      --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
--                                                                          --
--  Matches NakedCore.Status_Code and NakedHyper Guest ABI v1 (16-slot      --
--  128-byte SPSC NakedBus rings, page-aligned bounded memory, capabilities)--
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package NakedABI
  with Pure, SPARK_Mode => On
is
   ABI_Version_Major : constant := 1;
   ABI_Version_Minor : constant := 0;
   ABI_Version_Packed : constant Unsigned_32 := 16#0001_0000#; -- (1 << 16) | 0

   --  Architecture identifiers (little-endian C calling conventions)
   Arch_X86_64  : constant Unsigned_32 := 1;
   Arch_AArch64 : constant Unsigned_32 := 2;
   Arch_RISCV64 : constant Unsigned_32 := 3;

   --  Fixed-width status codes (1:1 aligned with NakedCore.Status_Code)
   subtype Status_T is Unsigned_32;

   OK               : constant Status_T := 0;
   ERR_NOT_INIT     : constant Status_T := 1;
   ERR_INVALID_ARG  : constant Status_T := 2;
   ERR_OUT_OF_MEM   : constant Status_T := 3;
   ERR_QUOTA_EXCEED : constant Status_T := 4;
   ERR_CAPACITY     : constant Status_T := 5;
   ERR_WOULD_BLOCK  : constant Status_T := 6;
   ERR_NOT_FOUND    : constant Status_T := 7;
   ERR_EXISTS       : constant Status_T := 8;
   ERR_INVALID_ST   : constant Status_T := 9;
   ERR_MALFORMED    : constant Status_T := 10;
   ERR_CHECKSUM     : constant Status_T := 11;
   ERR_DEVICE       : constant Status_T := 12;
   ERR_TIMEOUT      : constant Status_T := 13;
   ERR_UNAUTHORIZED : constant Status_T := 14;
   ERR_ABI_MISMATCH : constant Status_T := 15;
   ERR_CPU_EXHAUST  : constant Status_T := 16;

   --  Capability bitmask (least-privilege; forged bits always rejected)
   subtype Cap_Mask is Unsigned_64;

   Cap_None    : constant Cap_Mask := 16#0000#;
   Cap_Mem     : constant Cap_Mask := 16#0001#;
   Cap_Net     : constant Cap_Mask := 16#0002#;
   Cap_Bus     : constant Cap_Mask := 16#0004#;
   Cap_Storage : constant Cap_Mask := 16#0008#;
   Cap_Time    : constant Cap_Mask := 16#0010#;
   Cap_Task    : constant Cap_Mask := 16#0020#;
   Cap_Event   : constant Cap_Mask := 16#0040#;
   Cap_Log     : constant Cap_Mask := 16#0080#;
   Cap_Cap     : constant Cap_Mask := 16#0100#;
   Cap_All     : constant Cap_Mask := 16#01FF#;

   --  Bounded limits matching NakedHyper_Bus and NakedCore
   Max_Tenants        : constant := 8;
   Max_Channels       : constant := 8;
   Bus_Ring_Capacity  : constant := 16;
   Bus_Payload_Bytes  : constant := 128;
   Max_Log_Bytes      : constant := 2_048;
   Max_Arena_Bytes    : constant := 65_536;
   Max_Alloc_Slots    : constant := 32;
   Max_Net_Frame      : constant := 1_514;
   Max_Storage_Blocks : constant := 16;
   Storage_Block_Size : constant := 512;

   subtype Tenant_ID   is Natural range 1 .. Max_Tenants;
   subtype Channel_ID  is Natural range 0 .. Max_Channels - 1;
   subtype Bus_Len     is Natural range 0 .. Bus_Payload_Bytes;
   subtype Bus_Payload is String (1 .. Bus_Payload_Bytes);
   subtype Log_Len     is Natural range 0 .. Max_Log_Bytes;
   subtype Arena_Size  is Natural range 0 .. Max_Arena_Bytes;
   subtype Alloc_Slot  is Natural range 1 .. Max_Alloc_Slots;

   type Tenant_State is (State_Unused, State_Ready, State_Running, State_Stopped, State_Faulted);

   --  ABI descriptor passed to naked_main (mirrors C struct naked_boot_info)
   type Boot_Info is record
      ABI_Version   : Unsigned_32 := ABI_Version_Packed;
      Arch          : Unsigned_32 := Arch_X86_64;
      Tenant_Index  : Unsigned_32 := 0;
      Granted_Caps  : Cap_Mask    := Cap_None;
      Mem_Limit     : Unsigned_64 := 0;
      CPU_Budget_Us : Unsigned_64 := 0;
      CPU_Period_Us : Unsigned_64 := 0;
   end record
     with Convention => C;

end NakedABI;
