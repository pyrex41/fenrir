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
Require Loaded.
Require Import WrapperSelect SailSite SailCheckMark.
Lemma decode_QuietMove pc : __DecodeA64 pc (Ox"52800000" : mword 32) =
  SEE_guard 698 (undefined_MoveWideOp tt >>= fun _ : MoveWideOp =>
    execute_aarch64_instrs_integer_ins_ext_insert_movewide 0 32 (Ox"0000") MoveWideOp_Z 0).
Proof. chain. Qed.

Definition set_QuietMove rs :=
  register_set R0 (Ox"0000000000000000") (register_set SEE 698 (reset rs)).
Lemma step_QuietMove pc rs s :
  sexec (reset rs) (__DecodeA64 pc (Ox"52800000" : mword 32)) s tt <-> s = set_QuietMove rs.
Proof.
  rewrite decode_QuietMove. unfold set_QuietMove,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma safe_QuietMove pc rs :
  permitted (reset rs) (__DecodeA64 pc (Ox"52800000" : mword 32)) (page_writes (Name R0)).
Proof. rewrite decode_QuietMove. unfold reset,page_writes. permit. Qed.
Print Assumptions decode_QuietMove.
Print Assumptions step_QuietMove.
Print Assumptions safe_QuietMove.
Lemma quiet_move_fetched :
  Loaded.read_at 5 0x101ea8 4 = Some (uint (Ox"52800000" : mword 32)).
Proof. vm_compute. reflexivity. Qed.
Print Assumptions quiet_move_fetched.
