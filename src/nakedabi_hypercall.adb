------------------------------------------------------------------------------
--  NakedABI Hypercall Gateway Body (100% SPARK_Mode => On)                 --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

package body NakedABI_Hypercall
  with SPARK_Mode => On
is
   procedure Validate_Trap
     (Frame        : Trap_Frame;
      Win          : Guest_Window;
      Granted_Caps : Cap_Mask;
      Status       : out Status_T)
   is
      Need : constant Cap_Mask := Required_Cap (Frame.HC_Num);
   begin
      if (Granted_Caps and (not Cap_All)) /= 0 then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;

      if Frame.HC_Num = HC_App_Negotiate or else Frame.HC_Num = HC_App_Exit then
         Status := OK;
         return;
      end if;

      if Need = Cap_None or else (Granted_Caps and Need) /= Need then
         Status := ERR_UNAUTHORIZED;
         return;
      end if;

      --  Hypercalls carrying guest buffer pointers [Arg1, Arg1 + Arg2)
      case Frame.HC_Num is
         when HC_Log_Write =>
            if Frame.Arg2 > Unsigned_64 (Max_Log_Bytes)
              or else not Valid_Guest_Range (Win, Frame.Arg1, Frame.Arg2)
            then
               Status := ERR_INVALID_ARG;
               return;
            end if;
         when HC_Bus_Send | HC_Bus_Recv =>
            if Frame.Arg2 > Unsigned_64 (Bus_Payload_Bytes)
              or else not Valid_Guest_Range (Win, Frame.Arg1, Frame.Arg2)
            then
               Status := ERR_INVALID_ARG;
               return;
            end if;
         when HC_Net_Send | HC_Net_Recv =>
            if Frame.Arg2 > Unsigned_64 (Max_Net_Frame)
              or else not Valid_Guest_Range (Win, Frame.Arg1, Frame.Arg2)
            then
               Status := ERR_INVALID_ARG;
               return;
            end if;
         when HC_Storage_Read | HC_Storage_Write =>
            if Frame.Arg2 /= Unsigned_64 (Storage_Block_Size)
              or else not Valid_Guest_Range (Win, Frame.Arg1, Frame.Arg2)
            then
               Status := ERR_INVALID_ARG;
               return;
            end if;
         when others =>
            null;
      end case;

      Status := OK;
   end Validate_Trap;

end NakedABI_Hypercall;
