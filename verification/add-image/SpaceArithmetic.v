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
Require Import SpaceDecode.

Definition flag_writes := cons (Name SEE) (cons (Name PSTATE) (cons (Name PSTATE)
  (cons (Name PSTATE) (cons (Name PSTATE) nil)))).
Definition write_flags (r:regstate) (bits:mword 4) :=
  let p := register_lookup PSTATE r in
  let n := {[ p with ProcState_N := subrange_vec_dec bits 3 3 ]} in
  let nz := {[ n with ProcState_Z := subrange_vec_dec bits 2 2 ]} in
  let nzc := {[ nz with ProcState_C := subrange_vec_dec bits 1 1 ]} in
  let nzcv := {[ nzc with ProcState_V := subrange_vec_dec bits 0 0 ]} in
  register_set PSTATE nzcv (register_set PSTATE nzc
    (register_set PSTATE nz (register_set PSTATE n r))).
Definition cmp_space rs := write_flags (register_set SEE 21 (reset rs)) (Ox"6").
Definition sub_space rs :=
  register_set R0 (Ox"0000000000000017") (register_set SEE 20 (reset rs)).

Ltac reduce_nzcv bits :=
  simplify_regs;
  match goal with
  | |- context [subrange_vec_dec ?f 3 3] =>
    let E := fresh in assert (E:f = bits) by (apply bv_eq; vm_compute; reflexivity);
    rewrite E
  end; reflexivity.

Lemma cmp_effect pc rs s :
  register_lookup R0 rs = Ox"0000000000000020" ->
  (sexec (reset rs) (__DecodeA64 pc (Ox"7100801F" : mword 32)) s tt <-> s = cmp_space rs).
Proof.
  intro X. rewrite space_cmp. unfold cmp_space,write_flags,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reduce_nzcv (Ox"6" : mword 4).
  - intro E. subst s. eapply sexec_eq; [sx_fwd|]. reduce_nzcv (Ox"6" : mword 4).
Qed.
Print Assumptions cmp_effect.
Lemma cmp_policy pc rs :
  register_lookup R0 rs = Ox"0000000000000020" ->
  permitted (reset rs) (__DecodeA64 pc (Ox"7100801F" : mword 32)) flag_writes.
Proof. intro X. rewrite space_cmp. unfold reset,flag_writes. permit. Qed.
Print Assumptions cmp_policy.

Lemma sub_effect pc rs s :
  register_lookup R0 rs = Ox"0000000000000020" ->
  (sexec (reset rs) (__DecodeA64 pc (Ox"51002400" : mword 32)) s tt <-> s = sub_space rs).
Proof.
  intro X. rewrite space_sub. unfold sub_space,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|]. reflexivity.
Qed.
Print Assumptions sub_effect.
Lemma sub_policy pc rs :
  register_lookup R0 rs = Ox"0000000000000020" ->
  permitted (reset rs) (__DecodeA64 pc (Ox"51002400" : mword 32)) (page_writes (Name R0)).
Proof. intro X. rewrite space_sub. unfold reset,page_writes. permit. Qed.
Print Assumptions sub_policy.
