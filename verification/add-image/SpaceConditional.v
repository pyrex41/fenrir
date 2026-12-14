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
Require Import SpaceArithmetic.

Definition ccmp_space rs := write_flags (register_set SEE 122 (reset rs)) (Ox"0").
Definition cset_space rs := register_set R0 (Ox"0000000000000001")
  (register_set SEE 188 (reset rs)).

Lemma ccmp_effect pc rs s :
  ProcState_Z (register_lookup PSTATE rs) = 'b"1" ->
  register_lookup SPESampleInFlight rs = false ->
  (sexec (reset rs) (__DecodeA64 pc (Ox"7A441800" : mword 32)) s tt <-> s = ccmp_space rs).
Proof.
  intros Zed Idle. rewrite space_ccmp. unfold ccmp_space,write_flags,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reduce_nzcv (Ox"0" : mword 4).
  - intro E. subst s. eapply sexec_eq; [sx_fwd|]. reduce_nzcv (Ox"0" : mword 4).
Qed.
Print Assumptions ccmp_effect.
Lemma ccmp_policy pc rs :
  ProcState_Z (register_lookup PSTATE rs) = 'b"1" ->
  register_lookup SPESampleInFlight rs = false ->
  permitted (reset rs) (__DecodeA64 pc (Ox"7A441800" : mword 32)) flag_writes.
Proof. intros Zed Idle. rewrite space_ccmp. unfold reset,flag_writes. permit. Qed.
Print Assumptions ccmp_policy.

Lemma cset_effect pc rs s :
  ProcState_C (register_lookup PSTATE rs) = 'b"0" ->
  register_lookup SPESampleInFlight rs = false ->
  (sexec (reset rs) (__DecodeA64 pc (Ox"1A9F87E0" : mword 32)) s tt <-> s = cset_space rs).
Proof.
  intros Carry Idle. rewrite space_cset. unfold cset_space,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions cset_effect.
Lemma cset_policy pc rs :
  ProcState_C (register_lookup PSTATE rs) = 'b"0" ->
  register_lookup SPESampleInFlight rs = false ->
  permitted (reset rs) (__DecodeA64 pc (Ox"1A9F87E0" : mword 32)) (page_writes (Name R0)).
Proof. intros Carry Idle. rewrite space_cset. unfold reset,page_writes. permit. Qed.
Print Assumptions cset_policy.
