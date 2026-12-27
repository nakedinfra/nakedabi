------------------------------------------------------------------------------
--  NakedABI Runtime Body (100% SPARK_Mode => On)                           --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

package body NakedABI_Runtime
  with SPARK_Mode => On
is
   procedure Init (R : in out Runtime_State) is
   begin
      R.Initialized := True;
      R.Now_Ns      := 0;
      for T in Tenant_ID loop
         pragma Loop_Invariant
           (for all K in Tenant_ID'First .. T - 1 => Tenant_OK (R.Tenants (K)));
         R.Tenants (T).State         := State_Unused;
         R.Tenants (T).Caps          := Cap_None;
         R.Tenants (T).Mem_Limit     := 0;
         R.Tenants (T).Mem_Used      := 0;
         R.Tenants (T).Alloc_Count   := 0;
         R.Tenants (T).CPU_Budget_Us := 0;
         R.Tenants (T).CPU_Period_Us := 0;
         R.Tenants (T).CPU_Used_Us   := 0;
         R.Tenants (T).Log_Count     := 0;
         R.Tenants (T).Event_Mask    := 0;
         for S in Alloc_Slot loop
            R.Tenants (T).Allocs (S) := (In_Use => False, Offset => 0, Size => 0);
         end loop;
         for I in 1 .. Max_Log_Bytes loop
            R.Tenants (T).Log_Data (I) := 0;
         end loop;
      end loop;

      for Ch in Channel_ID loop
         pragma Loop_Invariant
           (for all K in Channel_ID'First .. Ch - 1 => Channel_OK (R.Channels (K)));
         R.Channels (Ch).Configured := False;
         R.Channels (Ch).Producer   := 0;
         R.Channels (Ch).Consumer   := 0;
         R.Channels (Ch).Epoch      := 0;
         R.Channels (Ch).Head       := 0;
         R.Channels (Ch).Tail       := 0;
         R.Channels (Ch).Count      := 0;
      end loop;
   end Init;

   procedure Negotiate_Version
     (Requested_Version : Unsigned_32;
      Status            : out Status_T)
   is
      Req_Major : constant Unsigned_32 := Requested_Version and 16#FFFF_0000#;
      Req_Minor : constant Unsigned_32 := Requested_Version and 16#0000_FFFF#;
   begin
      if Req_Major = (ABI_Version_Packed and 16#FFFF_0000#)
        and then Req_Minor <= (ABI_Version_Packed and 16#0000_FFFF#)
      then
         Status := OK;
      else
         Status := ERR_ABI_MISMATCH;
      end if;
   end Negotiate_Version;

   procedure Register_Tenant
     (R             : in out Runtime_State;
      ID            : Tenant_ID;
      Caps          : Cap_Mask;
      Mem_Limit     : Arena_Size;
      CPU_Budget_Us : Unsigned_64;
      CPU_Period_Us : Unsigned_64;
      Status        : out Status_T)
   is
   begin
      if not R.Initialized then
         Status := ERR_NOT_INIT;
         return;
      end if;
      if (Caps and (not Cap_All)) /= 0 then
         Status := ERR_INVALID_ARG;
         return;
      end if;
      if R.Tenants (ID).State /= State_Unused then
         Status := ERR_EXISTS;
         return;
      end if;
      R.Tenants (ID).State         := State_Ready;
      R.Tenants (ID).Caps          := Caps;
      R.Tenants (ID).Mem_Limit     := Mem_Limit;
      R.Tenants (ID).Mem_Used      := 0;
      R.Tenants (ID).Alloc_Count   := 0;
      R.Tenants (ID).CPU_Budget_Us := CPU_Budget_Us;
      R.Tenants (ID).CPU_Period_Us := CPU_Period_Us;
      R.Tenants (ID).CPU_Used_Us   := 0;
      R.Tenants (ID).Log_Count     := 0;
      R.Tenants (ID).Event_Mask    := 0;
      Status := OK;
   end Register_Tenant;

   procedure Mem_Alloc
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Size   : Positive;
      Handle : out Natural;
      Status : out Status_T)
   is
      Free_S : Natural := 0;
   begin
      Handle := 0;
      if not Has_Cap (R, ID, Cap_Mem) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if Size > Max_Arena_Bytes
        or else Size > R.Tenants (ID).Mem_Limit - R.Tenants (ID).Mem_Used
      then
         Status := ERR_OUT_OF_MEM;
         return;
      end if;
      for S in Alloc_Slot loop
         if not R.Tenants (ID).Allocs (S).In_Use then
            Free_S := S;
            exit;
         end if;
      end loop;
      if Free_S = 0 or else R.Tenants (ID).Alloc_Count >= Max_Alloc_Slots then
         Status := ERR_CAPACITY;
         return;
      end if;

      R.Tenants (ID).Allocs (Free_S) :=
        (In_Use => True, Offset => R.Tenants (ID).Mem_Used, Size => Size);
      R.Tenants (ID).Mem_Used    := R.Tenants (ID).Mem_Used + Size;
      R.Tenants (ID).Alloc_Count := R.Tenants (ID).Alloc_Count + 1;
      Handle := Free_S;
      Status := OK;
   end Mem_Alloc;

   procedure Mem_Free
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Handle : Alloc_Slot;
      Status : out Status_T)
   is
      Sz : Natural;
   begin
      if not Has_Cap (R, ID, Cap_Mem) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if not R.Tenants (ID).Allocs (Handle).In_Use then
         Status := ERR_NOT_FOUND;
         return;
      end if;
      Sz := R.Tenants (ID).Allocs (Handle).Size;
      R.Tenants (ID).Allocs (Handle) := (In_Use => False, Offset => 0, Size => 0);
      if Sz <= R.Tenants (ID).Mem_Used then
         R.Tenants (ID).Mem_Used := R.Tenants (ID).Mem_Used - Sz;
      else
         R.Tenants (ID).Mem_Used := 0;
      end if;
      if R.Tenants (ID).Alloc_Count > 0 then
         R.Tenants (ID).Alloc_Count := R.Tenants (ID).Alloc_Count - 1;
      end if;
      Status := OK;
   end Mem_Free;

   procedure Charge_CPU
     (R       : in out Runtime_State;
      ID      : Tenant_ID;
      Used_Us : Unsigned_64;
      Status  : out Status_T)
   is
   begin
      if not R.Initialized then
         Status := ERR_NOT_INIT;
         return;
      end if;
      if R.Tenants (ID).State not in State_Ready | State_Running then
         Status := ERR_INVALID_ST;
         return;
      end if;
      if R.Tenants (ID).CPU_Budget_Us > 0
        and then (Used_Us > R.Tenants (ID).CPU_Budget_Us
                  or else R.Tenants (ID).CPU_Used_Us > R.Tenants (ID).CPU_Budget_Us - Used_Us)
      then
         Status := ERR_CPU_EXHAUST;
         return;
      end if;
      if Used_Us <= Unsigned_64'Last - R.Tenants (ID).CPU_Used_Us then
         R.Tenants (ID).CPU_Used_Us := R.Tenants (ID).CPU_Used_Us + Used_Us;
      else
         R.Tenants (ID).CPU_Used_Us := Unsigned_64'Last;
      end if;
      Status := OK;
   end Charge_CPU;

   procedure Reset_CPU_Period
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Status : out Status_T)
   is
   begin
      if not R.Initialized then
         Status := ERR_NOT_INIT;
         return;
      end if;
      if R.Tenants (ID).State not in State_Ready | State_Running then
         Status := ERR_INVALID_ST;
         return;
      end if;
      R.Tenants (ID).CPU_Used_Us := 0;
      Status := OK;
   end Reset_CPU_Period;

   procedure Bus_Configure
     (R        : in out Runtime_State;
      Ch       : Channel_ID;
      Producer : Tenant_ID;
      Consumer : Tenant_ID;
      Status   : out Status_T)
   is
   begin
      if not R.Initialized then
         Status := ERR_NOT_INIT;
         return;
      end if;
      if Producer = Consumer then
         Status := ERR_INVALID_ARG;
         return;
      end if;
      if R.Channels (Ch).Configured then
         Status := ERR_EXISTS;
         return;
      end if;
      if not Has_Cap (R, Producer, Cap_Bus) or else not Has_Cap (R, Consumer, Cap_Bus) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      R.Channels (Ch).Configured := True;
      R.Channels (Ch).Producer   := Producer;
      R.Channels (Ch).Consumer   := Consumer;
      R.Channels (Ch).Epoch      := 1;
      R.Channels (Ch).Head       := 0;
      R.Channels (Ch).Tail       := 0;
      R.Channels (Ch).Count      := 0;
      Status := OK;
   end Bus_Configure;

   procedure Bus_Send
     (R       : in out Runtime_State;
      Ch      : Channel_ID;
      Caller  : Tenant_ID;
      Payload : Byte_Buf;
      Status  : out Status_T)
   is
      T_Idx : Ring_Index;
   begin
      if not Has_Cap (R, Caller, Cap_Bus) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if not R.Channels (Ch).Configured or else R.Channels (Ch).Producer /= Caller then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if R.Channels (Ch).Count >= Bus_Ring_Capacity then
         Status := ERR_WOULD_BLOCK;
         return;
      end if;
      T_Idx := R.Channels (Ch).Tail;
      R.Channels (Ch).Slots (T_Idx).Len := Payload'Length;
      for I in 1 .. Payload'Length loop
         R.Channels (Ch).Slots (T_Idx).Data (I) := Payload (Payload'First + I - 1);
      end loop;
      R.Channels (Ch).Tail  := (T_Idx + 1) mod Bus_Ring_Capacity;
      R.Channels (Ch).Count := R.Channels (Ch).Count + 1;
      Status := OK;
   end Bus_Send;

   procedure Bus_Recv
     (R       : in out Runtime_State;
      Ch      : Channel_ID;
      Caller  : Tenant_ID;
      Out_Buf : out Bus_Data;
      Out_Len : out Bus_Len;
      Status  : out Status_T)
   is
      H_Idx : Ring_Index;
      L     : Bus_Len;
   begin
      Out_Buf := (others => 0);
      Out_Len := 0;
      if not Has_Cap (R, Caller, Cap_Bus) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if not R.Channels (Ch).Configured or else R.Channels (Ch).Consumer /= Caller then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      if R.Channels (Ch).Count = 0 then
         Status := ERR_WOULD_BLOCK;
         return;
      end if;
      H_Idx := R.Channels (Ch).Head;
      L     := R.Channels (Ch).Slots (H_Idx).Len;
      for I in 1 .. L loop
         Out_Buf (I) := R.Channels (Ch).Slots (H_Idx).Data (I);
      end loop;
      Out_Len := L;
      R.Channels (Ch).Head  := (H_Idx + 1) mod Bus_Ring_Capacity;
      R.Channels (Ch).Count := R.Channels (Ch).Count - 1;
      Status := OK;
   end Bus_Recv;

   procedure Log_Write
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Msg    : Byte_Buf;
      Status : out Status_T)
   is
      Room : Natural;
   begin
      if not Has_Cap (R, ID, Cap_Log) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      Room := Max_Log_Bytes - R.Tenants (ID).Log_Count;
      if Msg'Length > Room then
         Status := ERR_CAPACITY;
         return;
      end if;
      for I in 1 .. Msg'Length loop
         R.Tenants (ID).Log_Data (R.Tenants (ID).Log_Count + I) :=
           Msg (Msg'First + I - 1);
      end loop;
      R.Tenants (ID).Log_Count := R.Tenants (ID).Log_Count + Msg'Length;
      Status := OK;
   end Log_Write;

   procedure Clock_Now_Ns
     (R      : Runtime_State;
      ID     : Tenant_ID;
      Now_Ns : out Unsigned_64;
      Status : out Status_T)
   is
   begin
      if not Has_Cap (R, ID, Cap_Time) then
         Now_Ns := 0;
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      Now_Ns := R.Now_Ns;
      Status := OK;
   end Clock_Now_Ns;

   procedure Event_Post
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Bits   : Unsigned_64;
      Status : out Status_T)
   is
   begin
      if not Has_Cap (R, ID, Cap_Event) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      R.Tenants (ID).Event_Mask := R.Tenants (ID).Event_Mask or Bits;
      Status := OK;
   end Event_Post;

   procedure Event_Take
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Bits   : out Unsigned_64;
      Status : out Status_T)
   is
   begin
      if not Has_Cap (R, ID, Cap_Event) then
         Bits   := 0;
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      Bits := R.Tenants (ID).Event_Mask;
      R.Tenants (ID).Event_Mask := 0;
      Status := OK;
   end Event_Take;

   procedure Cap_Drop
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Drop   : Cap_Mask;
      Status : out Status_T)
   is
   begin
      if not Has_Cap (R, ID, Cap_Cap) then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      R.Tenants (ID).Caps := R.Tenants (ID).Caps and (not Drop);
      Status := OK;
   end Cap_Drop;

end NakedABI_Runtime;
