------------------------------------------------------------------------------
--  NakedABI C-ABI Gateway Body (validates all caller pointers & bounds)    --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
with System.Storage_Elements; use System.Storage_Elements;

package body NakedABI_C is
   use type System.Address;
   Last_Exit : Status_T := OK;
   pragma Unreferenced (Last_Exit);

   procedure C_Init is
   begin
      Init (G_State);
   end C_Init;

   function Naked_App_Negotiate (Requested_Version : Unsigned_32) return Status_T is
      St : Status_T;
   begin
      Negotiate_Version (Requested_Version, St);
      return St;
   end Naked_App_Negotiate;

   procedure Naked_App_Exit (Code : Status_T) is
   begin
      Last_Exit := Code;
   end Naked_App_Exit;

   function Naked_Mem_Alloc
     (Tenant : Unsigned_32; Size : Unsigned_32; Out_Handle : access Unsigned_32)
      return Status_T
   is
      H  : Natural := 0;
      St : Status_T;
   begin
      if Out_Handle = null or else Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants)
        or else Size = 0 or else Size > Unsigned_32 (Max_Arena_Bytes)
      then
         return ERR_INVALID_ARG;
      end if;
      Mem_Alloc (G_State, Tenant_ID (Tenant), Positive (Size), H, St);
      Out_Handle.all := Unsigned_32 (H);
      return St;
   end Naked_Mem_Alloc;

   function Naked_Mem_Free
     (Tenant : Unsigned_32; Handle : Unsigned_32) return Status_T
   is
      St : Status_T;
   begin
      if Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants)
        or else Handle = 0 or else Handle > Unsigned_32 (Max_Alloc_Slots)
      then
         return ERR_INVALID_ARG;
      end if;
      Mem_Free (G_State, Tenant_ID (Tenant), Alloc_Slot (Handle), St);
      return St;
   end Naked_Mem_Free;

   function Naked_Bus_Send
     (Channel : Unsigned_32; Caller : Unsigned_32;
      Buf     : System.Address; Len : Unsigned_32) return Status_T
   is
      St : Status_T;
   begin
      if Buf = System.Null_Address
        or else Channel >= Unsigned_32 (Max_Channels)
        or else Caller = 0 or else Caller > Unsigned_32 (Max_Tenants)
        or else Len > Unsigned_32 (Bus_Payload_Bytes)
      then
         return ERR_INVALID_ARG;
      end if;
      declare
         Src : Byte_Buf (1 .. Natural (Len));
         for Src'Address use Buf;
         pragma Import (Ada, Src);
      begin
         Bus_Send (G_State, Channel_ID (Channel), Tenant_ID (Caller), Src, St);
      end;
      return St;
   end Naked_Bus_Send;

   function Naked_Bus_Recv
     (Channel : Unsigned_32; Caller : Unsigned_32;
      Out_Buf : System.Address; Cap : Unsigned_32;
      Out_Len : access Unsigned_32) return Status_T
   is
      Tmp : Bus_Data;
      L   : Bus_Len := 0;
      St  : Status_T;
   begin
      if Out_Buf = System.Null_Address or else Out_Len = null
        or else Channel >= Unsigned_32 (Max_Channels)
        or else Caller = 0 or else Caller > Unsigned_32 (Max_Tenants)
      then
         return ERR_INVALID_ARG;
      end if;
      Bus_Recv (G_State, Channel_ID (Channel), Tenant_ID (Caller), Tmp, L, St);
      if St /= OK then
         Out_Len.all := 0;
         return St;
      end if;
      if Unsigned_32 (L) > Cap then
         Out_Len.all := 0;
         return ERR_CAPACITY;
      end if;
      declare
         Dst : Byte_Buf (1 .. L);
         for Dst'Address use Out_Buf;
         pragma Import (Ada, Dst);
      begin
         for I in 1 .. L loop
            Dst (I) := Tmp (I);
         end loop;
      end;
      Out_Len.all := Unsigned_32 (L);
      return OK;
   end Naked_Bus_Recv;

   function Naked_Log_Write
     (Tenant : Unsigned_32; Msg : System.Address; Len : Unsigned_32) return Status_T
   is
      St : Status_T;
   begin
      if Msg = System.Null_Address
        or else Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants)
        or else Len > Unsigned_32 (Max_Log_Bytes)
      then
         return ERR_INVALID_ARG;
      end if;
      declare
         Src : Byte_Buf (1 .. Natural (Len));
         for Src'Address use Msg;
         pragma Import (Ada, Src);
      begin
         Log_Write (G_State, Tenant_ID (Tenant), Src, St);
         if St = OK and then Log_Sink /= null then
            Log_Sink (Src);
         end if;
      end;
      return St;
   end Naked_Log_Write;

   function Naked_Time_Now_Ns
     (Tenant : Unsigned_32; Out_Ns : access Unsigned_64) return Status_T
   is
      N  : Unsigned_64 := 0;
      St : Status_T;
   begin
      if Out_Ns = null or else Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants) then
         return ERR_INVALID_ARG;
      end if;
      Clock_Now_Ns (G_State, Tenant_ID (Tenant), N, St);
      Out_Ns.all := N;
      return St;
   end Naked_Time_Now_Ns;

   function Naked_Task_Charge_Us
     (Tenant : Unsigned_32; Used_Us : Unsigned_64) return Status_T
   is
      St : Status_T;
   begin
      if Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants) then
         return ERR_INVALID_ARG;
      end if;
      Charge_CPU (G_State, Tenant_ID (Tenant), Used_Us, St);
      return St;
   end Naked_Task_Charge_Us;

   function Naked_Cap_Drop
     (Tenant : Unsigned_32; Drop_Mask : Cap_Mask) return Status_T
   is
      St : Status_T;
   begin
      if Tenant = 0 or else Tenant > Unsigned_32 (Max_Tenants) then
         return ERR_INVALID_ARG;
      end if;
      Cap_Drop (G_State, Tenant_ID (Tenant), Drop_Mask, St);
      return St;
   end Naked_Cap_Drop;

end NakedABI_C;
