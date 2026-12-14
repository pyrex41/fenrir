(* RET at the end of the compiled heap initializer. *)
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

Require Import DecimalFetch SiteWalk SiteReady SailReporter DecimalBootJoin.
Definition heap_link : mword 64 := Ox"00000000001000E8".
Definition heap_back rs :=
  register_set __BranchTaken true
  (register_set _PC (heap_link)
  (register_set Branchtypetaken BranchType_RET
  (register_set BTypeNext ('b"00") (register_set SEE 94 (reset rs))))).

Lemma heap_ret pc rs s :
  direct rs -> register_lookup R30 rs = heap_link ->
  (sexec (reset rs) (__DecodeA64 pc (at_setter 2)) s tt <-> s = heap_back rs).
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset. unfold heap_link in LR; split.
  1: intro H; sx_bwd H; destruct H as [-> _]; reflexivity.
  all: intro E; subst s; eapply sexec_eq; [sx_fwd|reflexivity].
Qed.

Lemma heap_safe_return pc rs :
  direct rs -> register_lookup R30 rs = heap_link ->
  permitted (reset rs) (__DecodeA64 pc (at_setter 2)) ret_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) LR.
  rewrite (proj2 (proj2 (returns pc))). unfold ret_tree,reset,ret_writes. unfold heap_link in LR; permit.
Qed.

Print Assumptions heap_ret.
Print Assumptions heap_safe_return.
Definition heap_ret_instr rs last :=
  decimal_fragment (ranged ret_writes) (at_setter 2) rs last.
Lemma heap_ret_instr_iff rs last :
  direct rs -> register_lookup R30 rs = heap_link ->
  register_lookup _PC rs = Ox"0000000000101A48" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (heap_ret_instr rs last <-> last = heap_back (clear_branch rs)).
Proof.
  intros D L P E. unfold heap_ret_instr.
  rewrite (decimal_fragment_step _ _ _ _ (heap_back (clear_branch rs))).
  - unfold pc_after,heap_back. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply (heap_safe_return); [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - intros pc s. apply heap_ret; [unfold direct,user_branch|]; unfold clear_branch;simplify_regs;assumption.
  - unfold heap_back,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions heap_ret_instr_iff.

Definition heap_restored rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  sp rs = Ox"0000000000140000" /\
  register_lookup _PC rs = Ox"0000000000101A48" /\
  register_lookup R20 rs = Ox"0000000000108000" /\
  register_lookup R30 rs = heap_link.

Theorem return_from_heap rs :
  heap_restored rs ->
  (exists before, heap_ret_instr rs before) /\
  forall before, heap_ret_instr rs before -> heap_return before.
Proof.
  intros (R&E&S&P&I&L).
  pose proof (heap_ret_instr_iff rs) as K.
  split.
  - exists (heap_back (clear_branch rs)).
    exact (proj2 (K _ (proj1 (proj1 R)) L P E) eq_refl).
  - intros before Step. apply (K before (proj1 (proj1 R)) L P E) in Step.
    subst before. unfold heap_return,heap_back,clear_branch,reset.
    split;[preserve_ready;exact R|].
    unfold sp in S |- *. simplify_regs.
    exact (conj E (conj S (conj eq_refl I))).
Qed.
Print Assumptions return_from_heap.
