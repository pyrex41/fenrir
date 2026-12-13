Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailChoice.
Import Defs.
Open Scope Z.
From stdpp.bitvector Require Import definitions tactics.
(* stdpp marks its bitvector operations Opaque (for its own automation).
   Making them transparent in this file lets head reduction evaluate the
   model's closed bit comparisons; it changes no definition. *)
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Definition user_branch (rs : regstate) : Prop :=
  let fi := register_lookup FeatureImpl rs in
  let p := register_lookup PSTATE rs in
  vec_access_dec fi (num_of_Feature FEAT_AA64EL0) = true /\
  vec_access_dec fi (num_of_Feature FEAT_VHE) = false /\
  vec_access_dec fi (num_of_Feature FEAT_BRBE) = false /\
  vec_access_dec fi (num_of_Feature FEAT_SPE) = false /\
  vec_access_dec fi (num_of_Feature FEAT_PAuth) = false /\
  eq_vec (ProcState_nRW p) ('b"1") = false /\
  ProcState_EL p = 'b"00" /\
  eq_vec (_get_TCR_EL1_Type_TBI0 (register_lookup TCR_EL1 rs)) ('b"1") = false.

Definition taken (rs:regstate) :=
  register_set __BranchTaken true
    (register_set _PC (Ox"0000000000102AE8")
      (register_set Branchtypetaken BranchType_DIR rs)).

Lemma dir_user (b:bool) rs rs' a :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AD8" ->
  (sexec rs (dir b) rs' a <-> rs' = (if b then taken rs else rs) /\ a = tt).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  destruct b; cbn [dir]; split.
  - intro H. sx_bwd H.
    destruct H as [-> ->]. split; reflexivity.
  - intros [-> ->]. eapply sexec_eq; [sx_fwd|reflexivity].
  - intro H. sx_bwd H. destruct H as [-> ->]. split; reflexivity.
  - intros [-> ->]. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Print Assumptions dir_user.
