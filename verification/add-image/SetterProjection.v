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
Require Import QuietMove SetterCall SetterPath SetterPage QuietSetter.
Definition project_setup rs ram :=
  Setup (uint (register_lookup _PC rs)) (uint (register_lookup R0 rs))
    (uint (register_lookup R1 rs)) (uint (register_lookup R30 rs)) ram.

Definition page_fragment :=
  fragment (strict (page_writes (Name R1))) (Ox"D0000021").

Lemma setup_prefix a b r ram :
  setup_run 3 (option_start a b r ram) = Some (Setup 0x101d84 0 0x107000 0x101eb0 ram).
Proof. vm_compute. reflexivity. Qed.
Print Assumptions setup_prefix.

Theorem setter_projection rs ram :
  direct rs -> register_lookup _PC rs = Ox"0000000000101EA8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists mid, setter_path rs mid) /\
  forall mid, setter_path rs mid ->
    (exists last, page_fragment mid last) /\
    forall last, page_fragment mid last ->
      setup_run 3 (project_setup rs ram) = Some (project_setup last ram) /\
      setup_run 2 (project_setup last ram) = Some (option_return (QuietMemory.set_level ram 0)).
Proof.
  intros D P E. split;[exact (proj1 (setter_reached rs D P E))|].
  intros mid H. apply (setter_path_iff _ _ D P E) in H. subst mid.
  assert (PC:register_lookup _PC (quiet_called rs) = Ox"0000000000101D80")
    by (expand_quiet;reflexivity).
  assert (Enc:register_lookup __ThisInstrEnc (quiet_called rs) = __A64)
    by (expand_quiet;exact E).
  unfold page_fragment. split.
  - eexists. apply setter_page_iff;try assumption;reflexivity.
  - intros last Step. apply (setter_page_iff _ _ PC Enc) in Step. subst last.
    unfold project_setup. rewrite P.
    unfold setter_page_state,setter_reg. expand_quiet.
    split;[apply setup_prefix|vm_compute;reflexivity].
Qed.
Print Assumptions setter_projection.
