------------------------------------------------------------------------------
--  test_nakedabi — Comprehensive NakedABI v1 Runtime & Security Test Suite --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
with Ada.Text_IO;      use Ada.Text_IO;
with Interfaces;       use Interfaces;
with NakedABI;         use NakedABI;
with NakedABI_Runtime; use NakedABI_Runtime;

procedure Test_NakedABI is
   R      : Runtime_State;
   St     : Status_T;
   H1, H2 : Natural;
   H_Bad  : Natural;
   Out_B  : Bus_Data;
   Out_L  : Bus_Len;
   Now_Ns : Unsigned_64;
   Bits   : Unsigned_64;

   Msg_Hi : constant Byte_Buf (1 .. 5) :=
     (Character'Pos ('h'), Character'Pos ('e'), Character'Pos ('l'),
      Character'Pos ('l'), Character'Pos ('o'));
   Msg_Log : constant Byte_Buf (1 .. 10) :=
     (Character'Pos ('N'), Character'Pos ('a'), Character'Pos ('k'),
      Character'Pos ('e'), Character'Pos ('d'), Character'Pos ('A'),
      Character'Pos ('B'), Character'Pos ('I'), Character'Pos ('O'),
      Character'Pos ('K'));
begin
   Init (R);
   pragma Assert (R.Initialized and then Runtime_OK (R));

   --  1. ABI version negotiation
   Negotiate_Version (ABI_Version_Packed, St);
   pragma Assert (St = OK);
   Negotiate_Version (16#0002_0000#, St);
   pragma Assert (St = ERR_ABI_MISMATCH);
   Put_Line ("[PASS] ABI version negotiation (v1.0 accepted, v2.0 rejected)");

   --  2. Tenant registration + forged capability bit rejection
   Register_Tenant (R, 1, 16#8000_0000#, 1024, 1000, 10_000, St);
   pragma Assert (St = ERR_INVALID_ARG);

   Register_Tenant (R, 1, Cap_Mem or Cap_Bus or Cap_Log or Cap_Time or Cap_Event or Cap_Cap,
                    1024, 1000, 10_000, St);
   pragma Assert (St = OK);
   Register_Tenant (R, 2, Cap_Mem or Cap_Bus or Cap_Log,
                    512, 500, 10_000, St);
   pragma Assert (St = OK);
   Put_Line ("[PASS] Tenant registration & forged capability bit rejection");

   --  3. Bounded memory allocation + over-budget rejection + Tenant 2 isolation
   Mem_Alloc (R, 1, 600, H1, St);
   pragma Assert (St = OK and then H1 = 1);
   Mem_Alloc (R, 1, 500, H_Bad, St);
   pragma Assert (St = ERR_OUT_OF_MEM and then H_Bad = 0);
   --  Tenant 2 must remain unaffected
   Mem_Alloc (R, 2, 256, H2, St);
   pragma Assert (St = OK and then H2 = 1);
   Mem_Free (R, 1, Alloc_Slot (H1), St);
   pragma Assert (St = OK and then R.Tenants (1).Mem_Used = 0);
   Put_Line ("[PASS] Memory budget enforced + Tenant 2 unaffected + free/reclaim");

   --  4. CPU budget enforcement + period reset
   Charge_CPU (R, 1, 700, St);
   pragma Assert (St = OK);
   Charge_CPU (R, 1, 400, St);
   pragma Assert (St = ERR_CPU_EXHAUST);
   Reset_CPU_Period (R, 1, St);
   pragma Assert (St = OK and then R.Tenants (1).CPU_Used_Us = 0);
   Put_Line ("[PASS] CPU budget enforced & period reset");

   --  5. NakedBus SPSC channel (Tenant 1 -> Tenant 2) + unauthorized access reject
   Bus_Configure (R, 0, 1, 1, St);
   pragma Assert (St = ERR_INVALID_ARG);
   Bus_Configure (R, 0, 1, 2, St);
   pragma Assert (St = OK);
   Bus_Send (R, 0, 2, Msg_Hi, St);
   pragma Assert (St = ERR_UNAUTHORIZED); -- consumer cannot send
   Bus_Send (R, 0, 1, Msg_Hi, St);
   pragma Assert (St = OK);
   Bus_Recv (R, 0, 1, Out_B, Out_L, St);
   pragma Assert (St = ERR_UNAUTHORIZED); -- producer cannot recv
   Bus_Recv (R, 0, 2, Out_B, Out_L, St);
   pragma Assert (St = OK and then Out_L = 5 and then Out_B (1) = Character'Pos ('h'));
   Bus_Recv (R, 0, 2, Out_B, Out_L, St);
   pragma Assert (St = ERR_WOULD_BLOCK);
   --  Fill 16-slot ring and confirm bounded backpressure
   for K in 1 .. Bus_Ring_Capacity loop
      Bus_Send (R, 0, 1, Msg_Hi, St);
      pragma Assert (St = OK);
   end loop;
   Bus_Send (R, 0, 1, Msg_Hi, St);
   pragma Assert (St = ERR_WOULD_BLOCK);
   Put_Line ("[PASS] NakedBus 16x128B SPSC pub/sub + auth reject + full/empty bounds");

   --  6. Bounded log, monotonic clock, events
   Log_Write (R, 1, Msg_Log, St);
   pragma Assert (St = OK and then R.Tenants (1).Log_Count = 10);
   R.Now_Ns := 42_000;
   Clock_Now_Ns (R, 1, Now_Ns, St);
   pragma Assert (St = OK and then Now_Ns = 42_000);
   Clock_Now_Ns (R, 2, Now_Ns, St);
   pragma Assert (St = ERR_UNAUTHORIZED); -- Tenant 2 lacks Cap_Time
   Event_Post (R, 1, 16#05#, St);
   pragma Assert (St = OK);
   Event_Take (R, 1, Bits, St);
   pragma Assert (St = OK and then Bits = 16#05#);
   Put_Line ("[PASS] Bounded log, monotonic clock, event post/take, auth gating");

   --  7. Monotone capability attenuation (drop cannot be undone)
   Cap_Drop (R, 1, Cap_Log, St);
   pragma Assert (St = OK);
   Log_Write (R, 1, Msg_Log, St);
   pragma Assert (St = ERR_UNAUTHORIZED);
   Put_Line ("[PASS] Capability attenuation monotone (Cap_Drop permanently revokes)");

   Put_Line ("ALL NAKEDABI v1 TESTS PASSED");
end Test_NakedABI;
