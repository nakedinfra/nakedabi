------------------------------------------------------------------------------
--  NakedABI Bare-Metal QEMU Kernel — Runs C + Zig (+ Rust) on NakedCore    --
--  License: Apache-2.0 | Zero OS | Zero Libc | Zero POSIX                  --
------------------------------------------------------------------------------
with Interfaces;       use Interfaces;
with NakedCore.Boot;
with NakedCore.Drivers.Serial;
with NakedABI;         use NakedABI;
with NakedABI_Runtime; use NakedABI_Runtime;
with NakedABI_C;       use NakedABI_C;

procedure NakedABI_Kernel_Main is
   package Ser renames NakedCore.Drivers.Serial;

   procedure Serial_Log_Sink (Msg : Byte_Buf) is
   begin
      for I in Msg'Range loop
         Ser.Put_Char (Character'Val (Msg (I)));
      end loop;
   end Serial_Log_Sink;

   function C_Hello_Main (Boot : access constant Boot_Info) return Status_T
     with Import, Convention => C, External_Name => "naked_main";

   function C_Bus_Pub (Boot : access constant Boot_Info) return Status_T
     with Import, Convention => C, External_Name => "naked_c_publish";

   function Zig_Bus_Sub (Boot : access constant Boot_Info) return Status_T
     with Import, Convention => C, External_Name => "naked_zig_subscribe";

   function Rust_Hello_Main (Boot : access constant Boot_Info) return Status_T
     with Import, Convention => C, External_Name => "naked_rust_main";

   Boot_C   : aliased Boot_Info;
   Boot_Zig : aliased Boot_Info;
   St       : Status_T;
   H1       : aliased Unsigned_32 := 0;
begin
   NakedCore.Boot.Initialize (Emit_Banner => True);
   Ser.Put_Line ("[NakedABI] Booting multi-language bare-metal runner (zero OS/libc)...");

   C_Init;
   Log_Sink := Serial_Log_Sink'Unrestricted_Access;

   Register_Tenant (G_State, 1, Cap_Mem or Cap_Bus or Cap_Log or Cap_Time or Cap_Cap,
                    1024, 1000, 10_000, St);
   Register_Tenant (G_State, 2, Cap_Mem or Cap_Bus or Cap_Log,
                    512, 500, 10_000, St);
   Bus_Configure (G_State, 0, 1, 2, St);

   Boot_C := (ABI_Version => ABI_Version_Packed, Arch => Arch_X86_64,
              Tenant_Index => 1, Granted_Caps => G_State.Tenants (1).Caps,
              Mem_Limit => 1024, CPU_Budget_Us => 1000, CPU_Period_Us => 10_000);
   Boot_Zig := (ABI_Version => ABI_Version_Packed, Arch => Arch_X86_64,
                Tenant_Index => 2, Granted_Caps => G_State.Tenants (2).Caps,
                Mem_Limit => 512, CPU_Budget_Us => 500, CPU_Period_Us => 10_000);

   --  1. Run C freestanding PoC
   Ser.Put_String ("[T1/C]   ");
   St := C_Hello_Main (Boot_C'Access);
   if St /= OK then
      NakedCore.Boot.Panic ("C PoC failed");
   end if;

   --  1b. Run Rust no_std PoC
   Ser.Put_String ("[T1/Rs]  ");
   St := Rust_Hello_Main (Boot_C'Access);
   if St /= OK then
      NakedCore.Boot.Panic ("Rust no_std PoC failed");
   end if;

   --  2. Cross-language NakedBus: C publisher (T1) -> Zig subscriber (T2)
   St := C_Bus_Pub (Boot_C'Access);
   if St /= OK then
      NakedCore.Boot.Panic ("C bus publish failed");
   end if;
   Ser.Put_String ("[T2/Zig] ");
   St := Zig_Bus_Sub (Boot_Zig'Access);
   if St /= OK then
      NakedCore.Boot.Panic ("Zig bus subscribe failed");
   end if;

   --  3. Live resource & capability enforcement checks
   St := Naked_Mem_Alloc (1, 2048, H1'Access);
   if St /= ERR_OUT_OF_MEM then
      NakedCore.Boot.Panic ("Memory limit NOT enforced");
   end if;
   Ser.Put_Line ("[PASS]   T1 over-budget mem alloc rejected (ERR_OUT_OF_MEM)");

   St := Naked_Task_Charge_Us (1, 1500);
   if St /= ERR_CPU_EXHAUST then
      NakedCore.Boot.Panic ("CPU budget NOT enforced");
   end if;
   Ser.Put_Line ("[PASS]   T1 over-budget CPU charge rejected (ERR_CPU_EXHAUST)");

   St := Naked_Bus_Send (0, 2, Boot_C'Address, 4);
   if St /= ERR_UNAUTHORIZED then
      NakedCore.Boot.Panic ("Unauthorized bus send NOT rejected");
   end if;
   Ser.Put_Line ("[PASS]   T2 unauthorized NakedBus send rejected (ERR_UNAUTHORIZED)");

   Ser.Put_Line ("[NakedABI] ALL BARE-METAL MULTI-LANGUAGE POCS PASSED");
   loop
      null;
   end loop;
end NakedABI_Kernel_Main;
