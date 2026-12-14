Require Import Link DecimalImage DecimalCall DecimalLoaded.
Open Scope Z_scope.

Definition wrapper :=
  [0xf81f0ffe;0xf9400002;0xd2800046;0xd2800000;0xaa0003e1;0xd2800000;
   0xd2800803;0x39400044;0x5100c084;0x7100049f;0x54000588;0xaa000480;
   0x91000442;0xf1000463;0x54ffff21;0xf10004c6;0x54fffe81;0x39400044;
   0x35000484;0x9400002b;0xb50002e1;0xd10083ff;0x910083e5;0xd2800144;
   0xaa0003e6;0xf100001f;0xda80a402;0x9ac40843;0x9b048861;0x9100c021;
   0x381ffca1;0xaa0303e2;0xb5ffff62;0xb6f80066;0xd28005a1;0x381ffca1;
   0x910083e1;0xcb050021;0xaa0503e0;0x97fffe03;0x910083ff;0xd2800000;
   0x1400000d;0x100001c0;0xd28001e1;0x97fffdfd;0xd0000020;0xf9402c00;
   0xd2800001;0x38616802;0x91000421;0x35ffffc2;0xd1000421;0x97fffdf5;
   0xd2800020;0xf84107fe;0xd65f03c0].

Definition addr (i:nat) := app + 4*Z.of_nat i.
Definition at_op i := nth i wrapper 0.
Definition target19 i := addr i + 4*signed (2^19) (field (at_op i) 32 (2^19)).
Definition adr i := addr i + signed (2^21)
    (field (at_op i) (2^29) 4 + 4 * field (at_op i) 32 (2^19)).

Theorem decimal_wrapper_loaded :
  code app 57 = Some wrapper /\
  target19 10 = addr 54 /\ target19 14 = addr 7 /\ target19 16 = addr 4 /\
  target19 18 = addr 54 /\ decode (addr 19) (at_op 19) = Call entry /\
  addr 20 = caller /\ target19 20 = addr 43 /\ target19 32 = addr 27 /\
  addr 33 + 4 * signed (2^14) (field (at_op 33) 32 (2^14)) = addr 36 /\
  decode (addr 39) (at_op 39) = Call console /\
  decode (addr 42) (at_op 42) = Jump (addr 55) /\ adr 43 = app+228 /\
  decode (addr 45) (at_op 45) = Call console /\
  page (addr 46) (at_op 46) + 8 * field (at_op 47) 1024 4096 = slot /\
  target19 51 = addr 49 /\ decode (addr 53) (at_op 53) = Call console /\
  decode (console+12) 0x140001b8 = Jump syscall.
Proof. vm_compute. repeat split. Qed.
Print Assumptions decimal_wrapper_loaded.
