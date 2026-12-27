------------------------------------------------------------------------------
--  NakedABI Runtime — Formally Verified Capability & Resource Enforcer     --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
--                                                                          --
--  Enforces per-tenant memory budgets, CPU budgets, capability bitmasks,   --
--  bounded NakedBus SPSC rings (16 x 128 B), and bounded logging.          --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with NakedABI;   use NakedABI;

package NakedABI_Runtime
  with SPARK_Mode => On
is
   type Byte_Buf is array (Positive range <>) of Unsigned_8;
   subtype Bus_Data is Byte_Buf (1 .. Bus_Payload_Bytes);
   subtype Log_Buf  is Byte_Buf (1 .. Max_Log_Bytes);
   subtype Block_Buf is Byte_Buf (1 .. Storage_Block_Size);

   type Alloc_Entry is record
      In_Use : Boolean := False;
      Offset : Natural := 0;
      Size   : Natural := 0;
   end record;

   type Alloc_Table is array (Alloc_Slot) of Alloc_Entry;

   type Tenant_Record is record
      State         : Tenant_State := State_Unused;
      Caps          : Cap_Mask     := Cap_None;
      Mem_Limit     : Arena_Size   := 0;
      Mem_Used      : Arena_Size   := 0;
      Alloc_Count   : Natural      := 0;
      Allocs        : Alloc_Table  := (others => (others => <>));
      CPU_Budget_Us : Unsigned_64  := 0;
      CPU_Period_Us : Unsigned_64  := 0;
      CPU_Used_Us   : Unsigned_64  := 0;
      Log_Count     : Log_Len      := 0;
      Log_Data      : Log_Buf      := (others => 0);
      Event_Mask    : Unsigned_64  := 0;
   end record;

   type Tenant_Array is array (Tenant_ID) of Tenant_Record;

   subtype Ring_Index is Natural range 0 .. Bus_Ring_Capacity - 1;
   subtype Ring_Count is Natural range 0 .. Bus_Ring_Capacity;

   type Bus_Slot is record
      Len  : Bus_Len  := 0;
      Data : Bus_Data := (others => 0);
   end record;

   type Bus_Slot_Array is array (Ring_Index) of Bus_Slot;

   type Bus_Channel is record
      Configured : Boolean        := False;
      Producer   : Natural        := 0;
      Consumer   : Natural        := 0;
      Epoch      : Unsigned_64    := 0;
      Head       : Ring_Index     := 0;
      Tail       : Ring_Index     := 0;
      Count      : Ring_Count     := 0;
      Slots      : Bus_Slot_Array := (others => (others => <>));
   end record;

   type Channel_Array is array (Channel_ID) of Bus_Channel;

   type Runtime_State is record
      Initialized : Boolean       := False;
      Now_Ns      : Unsigned_64   := 0;
      Tenants     : Tenant_Array  := (others => (others => <>));
      Channels    : Channel_Array := (others => (others => <>));
   end record;

   function Channel_OK (C : Bus_Channel) return Boolean is
     ((if not C.Configured then
          C.Producer = 0 and then C.Consumer = 0
          and then C.Count = 0 and then C.Head = 0 and then C.Tail = 0
       else
          C.Producer in Tenant_ID and then C.Consumer in Tenant_ID
          and then C.Producer /= C.Consumer
          and then C.Epoch >= 1
          and then C.Tail = (C.Head + C.Count) mod Bus_Ring_Capacity));

   function Tenant_OK (T : Tenant_Record) return Boolean is
     (T.Mem_Used <= T.Mem_Limit
      and then T.CPU_Used_Us <= Unsigned_64'Last
      and then (T.Caps and (not Cap_All)) = 0
      and then T.Log_Count <= Max_Log_Bytes
      and then T.Alloc_Count <= Max_Alloc_Slots);

   function Runtime_OK (R : Runtime_State) return Boolean is
     ((for all T in Tenant_ID => Tenant_OK (R.Tenants (T)))
      and then (for all Ch in Channel_ID => Channel_OK (R.Channels (Ch))));

   procedure Init (R : in out Runtime_State)
   with
     Global => null,
     Post   => Runtime_OK (R) and then R.Initialized;

   procedure Negotiate_Version
     (Requested_Version : Unsigned_32;
      Status            : out Status_T)
   with
     Global => null,
     Post   => (if (Requested_Version and 16#FFFF_0000#) = (ABI_Version_Packed and 16#FFFF_0000#)
                  and then (Requested_Version and 16#0000_FFFF#) <= (ABI_Version_Packed and 16#0000_FFFF#)
                then Status = OK
                else Status = ERR_ABI_MISMATCH);

   procedure Register_Tenant
     (R             : in out Runtime_State;
      ID            : Tenant_ID;
      Caps          : Cap_Mask;
      Mem_Limit     : Arena_Size;
      CPU_Budget_Us : Unsigned_64;
      CPU_Period_Us : Unsigned_64;
      Status        : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R)
               and then (if Status = OK then
                            R.Tenants (ID).State = State_Ready
                            and then R.Tenants (ID).Caps = Caps
                            and then R.Tenants (ID).Mem_Limit = Mem_Limit
                            and then R.Tenants (ID).Mem_Used = 0);

   --  Cap check helper (rejects forged capability bits and inactive tenants)
   function Has_Cap
     (R   : Runtime_State;
      ID  : Tenant_ID;
      Cap : Cap_Mask) return Boolean
   is
     (R.Initialized
      and then (R.Tenants (ID).State = State_Ready or else R.Tenants (ID).State = State_Running)
      and then Cap /= Cap_None
      and then (Cap and (not Cap_All)) = 0
      and then (R.Tenants (ID).Caps and Cap) = Cap)
   with Global => null;

   --  naked_mem: bounded per-tenant allocation with strict byte budget
   procedure Mem_Alloc
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Size   : Positive;
      Handle : out Natural;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R)
               and then R.Tenants (ID).Mem_Used <= R.Tenants (ID).Mem_Limit
               and then (if Status = OK then Handle in Alloc_Slot else Handle = 0);

   procedure Mem_Free
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Handle : Alloc_Slot;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R)
               and then R.Tenants (ID).Mem_Used <= R.Tenants (ID).Mem_Limit;

   --  naked_task: CPU budget enforcement
   procedure Charge_CPU
     (R       : in out Runtime_State;
      ID      : Tenant_ID;
      Used_Us : Unsigned_64;
      Status  : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R);

   procedure Reset_CPU_Period
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R)
               and then (if Status = OK then R.Tenants (ID).CPU_Used_Us = 0);

   --  naked_bus: 16-slot 128-byte unidirectional SPSC shared-memory ring
   procedure Bus_Configure
     (R        : in out Runtime_State;
      Ch       : Channel_ID;
      Producer : Tenant_ID;
      Consumer : Tenant_ID;
      Status   : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R);

   procedure Bus_Send
     (R       : in out Runtime_State;
      Ch      : Channel_ID;
      Caller  : Tenant_ID;
      Payload : Byte_Buf;
      Status  : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R) and then Payload'Length <= Bus_Payload_Bytes
               and then (if Payload'Length > 0 then Payload'First <= Positive'Last - Payload'Length),
     Post   => Runtime_OK (R);

   procedure Bus_Recv
     (R       : in out Runtime_State;
      Ch      : Channel_ID;
      Caller  : Tenant_ID;
      Out_Buf : out Bus_Data;
      Out_Len : out Bus_Len;
      Status  : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R);

   --  naked_log: bounded per-tenant structured log ring
   procedure Log_Write
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Msg    : Byte_Buf;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R) and then Msg'Length <= Max_Log_Bytes
               and then (if Msg'Length > 0 then Msg'First <= Positive'Last - Msg'Length),
     Post   => Runtime_OK (R);

   --  naked_time: monotonic nanosecond clock
   procedure Clock_Now_Ns
     (R      : Runtime_State;
      ID     : Tenant_ID;
      Now_Ns : out Unsigned_64;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R);

   --  naked_event: bounded bitmask event signaling
   procedure Event_Post
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Bits   : Unsigned_64;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R);

   procedure Event_Take
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Bits   : out Unsigned_64;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R);

   --  naked_cap: capability drop (monotone attenuation — never escalates!)
   procedure Cap_Drop
     (R      : in out Runtime_State;
      ID     : Tenant_ID;
      Drop   : Cap_Mask;
      Status : out Status_T)
   with
     Global => null,
     Pre    => Runtime_OK (R),
     Post   => Runtime_OK (R)
               and then (if Status = OK then
                            (R.Tenants (ID).Caps and (not R.Tenants'Old (ID).Caps)) = 0);

end NakedABI_Runtime;
