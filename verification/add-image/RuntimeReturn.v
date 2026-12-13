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

Require Import CallerWord WrapperSelect.
Definition runtime_link : mword 64 := Ox"00000000001000F0".
Definition runtime_back rs :=
  register_set __BranchTaken true
  (register_set _PC (runtime_link)
  (register_set Branchtypetaken BranchType_RET
  (register_set BTypeNext ('b"00") (register_set SEE 94 (reset rs))))).

Lemma runtime_ret pc rs s :
  direct rs -> register_lookup R30 rs = runtime_link ->
  (sexec (reset rs) (__DecodeA64 pc (at_setter 2)) s tt <-> s = runtime_back rs).
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset. unfold runtime_link in LR; split.
  1: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma runtime_safe_return pc rs :
  direct rs -> register_lookup R30 rs = runtime_link ->
  permitted (reset rs) (__DecodeA64 pc (at_setter 2)) ret_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset,ret_writes. unfold runtime_link in LR; permit.
Qed.

Print Assumptions runtime_ret.
Print Assumptions runtime_safe_return.
Definition runtime_return rs last :=
  fragment (ranged ret_writes) (wrapper_word 48) rs last.
Lemma runtime_return_iff rs last :
  direct rs -> register_lookup R30 rs = runtime_link ->
  register_lookup _PC rs = Ox"0000000000102AB8" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (runtime_return rs last <-> last = runtime_back (clear_branch rs)).
Proof.
  intros D L P E. unfold runtime_return. rewrite wrapper_return_word.
  rewrite (fragment_step _ _ _ _ (runtime_back (clear_branch rs))).
  - unfold pc_after,runtime_back. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply (runtime_safe_return); [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - intros pc s. apply runtime_ret; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - unfold runtime_back,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions runtime_return_iff.
