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

Require Import DecimalFetch DecimalWrapper.

Inductive console_site := Number | Diagnostic | Location.
Definition resume_pc (site:console_site) : mword 64 :=
  match site with
  | Number => Ox"0000000000102A98"
  | Diagnostic => Ox"0000000000102AB0"
  | Location => Ox"0000000000102AD0"
  end.

Lemma resume_addresses :
  uint (resume_pc Number) = DecimalWrapper.addr 40 /\
  uint (resume_pc Diagnostic) = DecimalWrapper.addr 46 /\
  uint (resume_pc Location) = DecimalWrapper.addr 54.
Proof. vm_compute. repeat split. Qed.

Definition console_back site rs :=
  register_set __BranchTaken true
  (register_set _PC (resume_pc site)
  (register_set Branchtypetaken BranchType_RET
  (register_set BTypeNext ('b"00") (register_set SEE 94 (reset rs))))).

Lemma console_ret site pc rs s :
  direct rs -> register_lookup R30 rs = resume_pc site ->
  (sexec (reset rs) (__DecodeA64 pc (at_setter 2)) s tt <-> s = console_back site rs).
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset. destruct site; cbn [resume_pc] in LR; split.
  1,3,5: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma console_safe_return site pc rs :
  direct rs -> register_lookup R30 rs = resume_pc site ->
  permitted (reset rs) (__DecodeA64 pc (at_setter 2)) ret_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset,ret_writes. destruct site; cbn [resume_pc] in LR; permit.
Qed.

Print Assumptions console_ret.
Print Assumptions console_safe_return.
Definition console_return rs last :=
  decimal_fragment (ranged ret_writes) (at_setter 2) rs last.
Lemma console_return_iff site rs last :
  direct rs -> register_lookup R30 rs = resume_pc site ->
  register_lookup _PC rs = Ox"0000000000102994" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (console_return rs last <-> last = console_back site (clear_branch rs)).
Proof.
  intros D L P E. unfold console_return.
  rewrite (decimal_fragment_step _ _ _ _ (console_back site (clear_branch rs))).
  - unfold pc_after,console_back. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply (console_safe_return site); [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - intros pc s. apply console_ret; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - unfold console_back,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions console_return_iff.
