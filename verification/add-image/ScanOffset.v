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
Require Import WrapperSelect SailSite SailCheckMark.
Require Import SailRegime SailReadOnly SailPrefix SailIssue.
Lemma append_no_bits (x:mword 64) : concat_vec x (Zeros 0) = x.
Proof.
  change (bv_concat 64 x (Zeros 0) = x). apply bv_eq.
  rewrite bv_concat_unsigned by reflexivity.
  change (Z.lor (Z.shiftl (bv_unsigned x) 0) 0 = bv_unsigned x).
  rewrite Z.shiftl_0_r, Z.lor_0_r. reflexivity.
Qed.

Lemma scan_offset rs :
  reads rs (fun v => v = register_lookup R1 rs) (ExtendReg 1 ExtendType_UXTX 0 64).
Proof.
  unfold ExtendReg.
  eapply reads_bind with (P:=fun _ => True);[apply Returns;exact I|]. intros ? _.
  eapply reads_bind;[apply base_read|]. intros v ->.
  eapply reads_bind;[apply undef_flag|]. intros ? _.
  eapply reads_bind;[apply any_int|]. intros ? _.
  apply Returns.
  change (zero_extend (concat_vec (autocast (T:=mword) (subrange_vec_dec (register_lookup R1 rs) (64-1) 0) : mword 64)
    (Zeros 0)) 64 = register_lookup R1 rs).
  rewrite subrange_full_64,append_no_bits,zero_extend_64. reflexivity.
Qed.
Print Assumptions append_no_bits.
Print Assumptions scan_offset.
