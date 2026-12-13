Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Application.
Require Import SailSite SailCheckMark.
Require Loaded.
Definition write_number : mword 32 := Ox"D2800808".
Definition write_boundary : mword 32 := Ox"D4000001".
Lemma write_loaded :
  fetch Loaded.syscall = Some write_number /\
  fetch (Loaded.syscall+4) = Some write_boundary.
Proof. vm_compute. now split. Qed.
Definition set_number :=
  undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
   execute_aarch64_instrs_integer_ins_ext_insert_movewide 8 64 (Ox"0040") MoveWideOp_Z 0.
Lemma decode_number pc :
  __DecodeA64 pc write_number = SEE_guard 698 set_number.
Proof. unfold write_number. chain. Qed.
Definition numbered rs :=
  register_set R8 (Ox"0000000000000040") (register_set SEE 698 (reset rs)).
Lemma number_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc write_number) s tt <-> s = numbered rs.
Proof.
  rewrite decode_number. unfold set_number,numbered,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma number_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc write_number) (page_writes (Name R8)).
Proof. rewrite decode_number. unfold set_number,reset,page_writes. permit. Qed.
Print Assumptions write_loaded.
Print Assumptions decode_number.
Print Assumptions number_step.
Print Assumptions number_safe.
