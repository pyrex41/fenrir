Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailCall SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Definition ret_writes := cons (Name SEE) (cons (Name BTypeNext)
  (cons (Name Branchtypetaken) (cons (Name _PC) (cons (Name __BranchTaken) nil)))).

Theorem ret_safe pc rs :
  ordinary rs ->
  permitted (reset rs) (__DecodeA64 pc (at_body 7)) ret_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS&LR).
  rewrite (proj1 (returns pc)). unfold ret_tree,reset,ret_writes. permit.
Qed.
Print Assumptions mark_ok.
Print Assumptions mark_fail.
Print Assumptions returns_ok.
Print Assumptions ret_safe.
