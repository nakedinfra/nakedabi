------------------------------------------------------------------------------
--  NakedABI Hypercall Gateway — Untrusted Cell Trap Descriptor Contract    --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
--                                                                          --
--  Validates guest-supplied physical/virtual buffer descriptors against    --
--  cell-owned memory windows before NakedHyper ever touches guest memory.  --
--  Register convention (x86-64 VMMCALL / ARM64 HVC):                       --
--    nr   : RAX / X8   (hypercall number)                                  --
--    arg0 : RDI / X0   arg1 : RSI / X1   arg2 : RDX / X2   arg3 : R10 / X3 --
--    ret  : RAX / X0   (NakedABI.Status_T)                                 --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with NakedABI;   use NakedABI;

package NakedABI_Hypercall
  with Pure, SPARK_Mode => On
is
   --  Versioned hypercall numbers (aligned with NakedABI v1 namespaces)
   HC_App_Negotiate : constant Unsigned_64 := 16#0100#;
   HC_App_Exit      : constant Unsigned_64 := 16#0101#;
   HC_Mem_Alloc     : constant Unsigned_64 := 16#0200#;
   HC_Mem_Free      : constant Unsigned_64 := 16#0201#;
   HC_Net_Send      : constant Unsigned_64 := 16#0300#;
   HC_Net_Recv      : constant Unsigned_64 := 16#0301#;
   HC_Bus_Send      : constant Unsigned_64 := 16#0400#;
   HC_Bus_Recv      : constant Unsigned_64 := 16#0401#;
   HC_Storage_Read  : constant Unsigned_64 := 16#0500#;
   HC_Storage_Write : constant Unsigned_64 := 16#0501#;
   HC_Time_Now_Ns   : constant Unsigned_64 := 16#0600#;
   HC_Task_Yield    : constant Unsigned_64 := 16#0700#;
   HC_Event_Post    : constant Unsigned_64 := 16#0800#;
   HC_Event_Take    : constant Unsigned_64 := 16#0801#;
   HC_Log_Write     : constant Unsigned_64 := 16#0900#;
   HC_Cap_Drop      : constant Unsigned_64 := 16#0A00#;

   --  Reserved hypervisor window on x86-64 (frames 0..7, 0..16 MiB)
   Hypervisor_Reserved_End : constant Unsigned_64 := 16#0100_0000#;

   type Guest_Window is record
      Base : Unsigned_64 := 0;
      Size : Unsigned_64 := 0;
   end record;

   type Trap_Frame is record
      HC_Num : Unsigned_64 := 0;
      Arg0   : Unsigned_64 := 0;
      Arg1   : Unsigned_64 := 0;
      Arg2   : Unsigned_64 := 0;
      Arg3   : Unsigned_64 := 0;
   end record;

   --  Strictly validates a guest buffer [Ptr, Ptr + Len) lies completely
   --  inside the cell's owned window and never overlaps reserved hypervisor RAM.
   function Valid_Guest_Range
     (Win : Guest_Window;
      Ptr : Unsigned_64;
      Len : Unsigned_64) return Boolean
   is
     (Win.Base >= Hypervisor_Reserved_End
      and then Win.Size > 0
      and then Win.Base <= Unsigned_64'Last - Win.Size
      and then Ptr >= Win.Base
      and then Len <= Win.Size
      and then Ptr - Win.Base <= Win.Size - Len)
   with Global => null;

   --  Returns required capability bit for a hypercall number (or Cap_None if invalid).
   function Required_Cap (HC_Num : Unsigned_64) return Cap_Mask
   is
     (case HC_Num is
         when HC_Mem_Alloc | HC_Mem_Free         => Cap_Mem,
         when HC_Net_Send | HC_Net_Recv          => Cap_Net,
         when HC_Bus_Send | HC_Bus_Recv          => Cap_Bus,
         when HC_Storage_Read | HC_Storage_Write => Cap_Storage,
         when HC_Time_Now_Ns                     => Cap_Time,
         when HC_Task_Yield                      => Cap_Task,
         when HC_Event_Post | HC_Event_Take      => Cap_Event,
         when HC_Log_Write                       => Cap_Log,
         when HC_Cap_Drop                        => Cap_Cap,
         when others                             => Cap_None)
   with Global => null;

   --  Fail-closed gatekeeper for untrusted cell hypercalls.
   procedure Validate_Trap
     (Frame        : Trap_Frame;
      Win          : Guest_Window;
      Granted_Caps : Cap_Mask;
      Status       : out Status_T)
   with
     Global => null,
     Post   => (if Status = OK then
                   (Frame.HC_Num = HC_App_Negotiate
                    or else Frame.HC_Num = HC_App_Exit
                    or else (Required_Cap (Frame.HC_Num) /= Cap_None
                             and then (Granted_Caps and Required_Cap (Frame.HC_Num))
                                      = Required_Cap (Frame.HC_Num))));

end NakedABI_Hypercall;
