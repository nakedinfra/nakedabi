------------------------------------------------------------------------------
--  NakedABI Net & Storage Adapters Body (100% SPARK_Mode => On)            --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

package body NakedABI_Services
  with SPARK_Mode => On
is
   procedure Init_Services
     (S            : in out Services_State;
      Net_Caps     : Cap_Mask;
      Storage_Caps : Cap_Mask;
      Status       : out Status_T)
   is
   begin
      if (Net_Caps and (not Cap_All)) /= 0
        or else (Storage_Caps and (not Cap_All)) /= 0
      then
         Status := ERR_INVALID_ARG;
         return;
      end if;
      S.Net_Caps     := Net_Caps;
      S.Storage_Caps := Storage_Caps;
      for I in Net_Slot loop
         S.TX_Queue (I).Used := False;
         S.TX_Queue (I).Len  := 0;
      end loop;
      for B in Block_ID loop
         for K in 0 .. Storage_Block_Size - 1 loop
            S.Blocks (B) (K) := 0;
         end loop;
      end loop;
      Status := OK;
   end Init_Services;

   procedure Net_Send_Frame
     (S      : in out Services_State;
      Caller : Tenant_ID;
      Frame  : Byte_Buf;
      Status : out Status_T)
   is
      pragma Unreferenced (Caller);
   begin
      if (S.Net_Caps and Cap_Net) = 0 then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      for I in Net_Slot loop
         if not S.TX_Queue (I).Used then
            S.TX_Queue (I).Used := True;
            S.TX_Queue (I).Len  := Frame'Length;
            for K in 0 .. Frame'Length - 1 loop
               S.TX_Queue (I).Data (K) := Frame (Frame'First + K);
            end loop;
            Status := OK;
            return;
         end if;
      end loop;
      Status := ERR_WOULD_BLOCK;
   end Net_Send_Frame;

   procedure Net_Recv_Frame
     (S       : in out Services_State;
      Caller  : Tenant_ID;
      Out_Buf : out Net_Frame_Buf;
      Out_Len : out Natural;
      Status  : out Status_T)
   is
      pragma Unreferenced (Caller);
   begin
      Out_Buf := [others => 0];
      Out_Len := 0;
      if (S.Net_Caps and Cap_Net) = 0 then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      for I in Net_Slot loop
         if S.TX_Queue (I).Used then
            Out_Len := S.TX_Queue (I).Len;
            for K in 0 .. Out_Len - 1 loop
               Out_Buf (K) := S.TX_Queue (I).Data (K);
            end loop;
            S.TX_Queue (I).Used := False;
            S.TX_Queue (I).Len  := 0;
            Status := OK;
            return;
         end if;
      end loop;
      Status := ERR_WOULD_BLOCK;
   end Net_Recv_Frame;

   procedure Storage_Write_Block
     (S      : in out Services_State;
      Caller : Tenant_ID;
      Blk    : Block_ID;
      Data   : Block_Buf;
      Status : out Status_T)
   is
      pragma Unreferenced (Caller);
   begin
      if (S.Storage_Caps and Cap_Storage) = 0 then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      S.Blocks (Blk) := Data;
      Status := OK;
   end Storage_Write_Block;

   procedure Storage_Read_Block
     (S      : Services_State;
      Caller : Tenant_ID;
      Blk    : Block_ID;
      Data   : out Block_Buf;
      Status : out Status_T)
   is
      pragma Unreferenced (Caller);
   begin
      if (S.Storage_Caps and Cap_Storage) = 0 then
         Data   := [others => 0];
         Status := ERR_UNAUTHORIZED;
         return;
      end if;
      Data   := S.Blocks (Blk);
      Status := OK;
   end Storage_Read_Block;

end NakedABI_Services;
