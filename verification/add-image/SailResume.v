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
Require Import SailGuarded SailFetch SailReturnSafe SailSuccess SailRoute SailSite.

Require Import SailLinkReturn.
Lemma helper_fragment rs last :
  direct rs -> register_lookup R30 rs = Ox"0000000000102B00" ->
  register_lookup _PC rs = Ox"00000000001039F4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (ranged ret_writes) (at_setter 2) rs last <-> last = linked_back (clear_branch rs)).
Proof.
  intros D L P E. rewrite (fragment_step _ _ _ _ (linked_back (clear_branch rs))).
  - unfold pc_after,linked_back. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply helper_safe; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - intros pc s. apply helper_ret; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - unfold linked_back,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma final_fragment rs last :
  ordinary rs -> register_lookup _PC rs = Ox"0000000000102B04" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (fragment (ranged ret_writes) (at_body 13) rs last <-> last = returned (clear_branch rs)).
Proof.
  intros D P E.
  assert (O:ordinary (clear_branch rs)) by
    (unfold ordinary,user_branch,clear_branch;simplify_regs;exact D).
  assert (R:at_body 13 = at_body 7) by reflexivity.
  rewrite R. rewrite (fragment_step _ _ _ _ (returned (clear_branch rs))).
  - unfold pc_after,returned. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. now apply ret_safe.
  - intros pc s. now apply returns_ok.
  - unfold returned,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions helper_fragment.
Print Assumptions final_fragment.
