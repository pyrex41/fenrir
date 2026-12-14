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
Require Import ConsoleReturn.
(* All three wrapper call sites use the same console return. *)
Inductive destination := SumOutput | Diagnostic (location:bool).
Definition destination_pc dest : mword 64 :=
  match dest with
  | SumOutput => Ox"0000000000102A78"
  | Diagnostic location => resume_pc location
  end.
Definition sum_back rs :=
  register_set __BranchTaken true
  (register_set _PC (destination_pc SumOutput)
  (register_set Branchtypetaken BranchType_RET
  (register_set BTypeNext ('b"00") (register_set SEE 94 (reset rs))))).
Definition back_to dest :=
  match dest with SumOutput => sum_back | Diagnostic location => console_back location end.
Lemma sum_ret pc rs s :
  direct rs -> register_lookup R30 rs = destination_pc SumOutput ->
  (sexec (reset rs) (__DecodeA64 pc (at_setter 2)) s tt <-> s = sum_back rs).
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset. cbn [destination_pc] in LR; split.
  1: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma sum_safe_return pc rs :
  direct rs -> register_lookup R30 rs = destination_pc SumOutput ->
  permitted (reset rs) (__DecodeA64 pc (at_setter 2)) ret_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset,ret_writes. cbn [destination_pc] in LR; permit.
Qed.

Print Assumptions sum_ret.
Print Assumptions sum_safe_return.
Lemma return_to_wrapper dest rs last :
  direct rs -> register_lookup R30 rs = destination_pc dest ->
  register_lookup _PC rs = Ox"0000000000102994" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (console_return rs last <-> last = back_to dest (clear_branch rs)).
Proof.
  destruct dest as [|loc];[|apply console_return_iff]. intros D L P E. unfold console_return. cbn [back_to].
  rewrite (fragment_step _ _ _ _ (sum_back (clear_branch rs))).
  - unfold pc_after,sum_back. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply sum_safe_return; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - intros pc s. apply sum_ret; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - unfold sum_back,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions return_to_wrapper.
