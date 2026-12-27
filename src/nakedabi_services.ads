------------------------------------------------------------------------------
--  NakedABI Net & Storage Adapters — Capability-Gated Bounded Services     --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with NakedABI;   use NakedABI;

package NakedABI_Services
  with SPARK_Mode => On
is
   type Byte_Buf is array (Natural range <>) of Unsigned_8;
   subtype Net_Frame_Buf is Byte_Buf (0 .. Max_Net_Frame - 1);
   subtype Block_Buf     is Byte_Buf (0 .. Storage_Block_Size - 1);

   Max_Net_Queue : constant := 8;
   subtype Net_Slot is Natural range 0 .. Max_Net_Queue - 1;
   subtype Block_ID is Natural range 0 .. Max_Storage_Blocks - 1;

   type Net_Slot_Rec is record
      Used : Boolean       := False;
      Len  : Natural range 0 .. Max_Net_Frame := 0;
      Data : Net_Frame_Buf := [others => 0];
   end record;

   type Net_Queue_Arr is array (Net_Slot) of Net_Slot_Rec;
   type Storage_Arr   is array (Block_ID) of Block_Buf;

   type Services_State is record
      Net_Caps     : Cap_Mask      := Cap_None;
      Storage_Caps : Cap_Mask      := Cap_None;
      TX_Queue     : Net_Queue_Arr := [others => (others => <>)];
      Blocks       : Storage_Arr   := [others => [others => 0]];
   end record;

   procedure Init_Services
     (S            : in out Services_State;
      Net_Caps     : Cap_Mask;
      Storage_Caps : Cap_Mask;
      Status       : out Status_T)
   with Global => null;

   procedure Net_Send_Frame
     (S      : in out Services_State;
      Caller : Tenant_ID;
      Frame  : Byte_Buf;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Frame'Length <= Max_Net_Frame
               and then (if Frame'Length > 0 then Frame'Last < Natural'Last);

   procedure Net_Recv_Frame
     (S       : in out Services_State;
      Caller  : Tenant_ID;
      Out_Buf : out Net_Frame_Buf;
      Out_Len : out Natural;
      Status  : out Status_T)
   with Global => null;

   procedure Storage_Write_Block
     (S      : in out Services_State;
      Caller : Tenant_ID;
      Blk    : Block_ID;
      Data   : Block_Buf;
      Status : out Status_T)
   with Global => null;

   procedure Storage_Read_Block
     (S      : Services_State;
      Caller : Tenant_ID;
      Blk    : Block_ID;
      Data   : out Block_Buf;
      Status : out Status_T)
   with Global => null;

end NakedABI_Services;
