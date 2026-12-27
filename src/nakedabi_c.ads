------------------------------------------------------------------------------
--  NakedABI C-ABI Gateway — Exports naked_* symbols to C / Rust / Zig      --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
with Interfaces;       use Interfaces;
with System;
with NakedABI;         use NakedABI;
with NakedABI_Runtime; use NakedABI_Runtime;

package NakedABI_C is
   G_State : Runtime_State;

   type Log_Sink_Proc is access procedure (Msg : Byte_Buf);
   Log_Sink : Log_Sink_Proc := null;

   procedure C_Init;

   function Naked_App_Negotiate (Requested_Version : Unsigned_32) return Status_T
     with Export, Convention => C, External_Name => "naked_app_negotiate";

   procedure Naked_App_Exit (Code : Status_T)
     with Export, Convention => C, External_Name => "naked_app_exit";

   function Naked_Mem_Alloc
     (Tenant : Unsigned_32; Size : Unsigned_32; Out_Handle : access Unsigned_32)
      return Status_T
     with Export, Convention => C, External_Name => "naked_mem_alloc";

   function Naked_Mem_Free
     (Tenant : Unsigned_32; Handle : Unsigned_32) return Status_T
     with Export, Convention => C, External_Name => "naked_mem_free";

   function Naked_Bus_Send
     (Channel : Unsigned_32; Caller : Unsigned_32;
      Buf     : System.Address; Len : Unsigned_32) return Status_T
     with Export, Convention => C, External_Name => "naked_bus_send";

   function Naked_Bus_Recv
     (Channel : Unsigned_32; Caller : Unsigned_32;
      Out_Buf : System.Address; Cap : Unsigned_32;
      Out_Len : access Unsigned_32) return Status_T
     with Export, Convention => C, External_Name => "naked_bus_recv";

   function Naked_Log_Write
     (Tenant : Unsigned_32; Msg : System.Address; Len : Unsigned_32) return Status_T
     with Export, Convention => C, External_Name => "naked_log_write";

   function Naked_Time_Now_Ns
     (Tenant : Unsigned_32; Out_Ns : access Unsigned_64) return Status_T
     with Export, Convention => C, External_Name => "naked_time_now_ns";

   function Naked_Task_Charge_Us
     (Tenant : Unsigned_32; Used_Us : Unsigned_64) return Status_T
     with Export, Convention => C, External_Name => "naked_task_charge_us";

   function Naked_Cap_Drop
     (Tenant : Unsigned_32; Drop_Mask : Cap_Mask) return Status_T
     with Export, Convention => C, External_Name => "naked_cap_drop";

end NakedABI_C;
