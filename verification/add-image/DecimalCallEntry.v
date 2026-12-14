(* Connect both dispatch branches to the mathematical checked sum. *)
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
Require Import Link CheckedAdd AddFlag DecimalDigits FrameBytes CallerRead SailReporter
  RuntimeReturn ResultFrame Segment SegmentBind SiteReady SiteWalk ClearValue
  DecimalCursor DecimalCount DecimalLoop DecimalInduction DecimalSelect DecimalEntry
  DecimalFormatted DecimalReturn DecimalObserve DecimalReleaseSteps DecimalReleasePath
  DecimalQuietWrapper.
Require DecimalApplication.

Require Import SailSite DecimalDispatch DecimalSuccess.

Open Scope Z.

Require Import DecimalSuccessDispatch DecimalOverflow DecimalStrings DecimalFailureDispatch.
Require DecimalImage DecimalLoaded DecimalGraduation.

Require Import SailDecode SailHandler SailCycle SailGuarded SailCheckMark SailBranch
  SuccessReady ParsedReady DecimalBodyTarget DecimalBodyBranch DecimalBodyInvoke DecimalOutcome.
Require Import DecimalInRange DecimalAddCall DecimalWords DecimalFetch DecimalWrapper
  SailWitness RunningFields SailProfile.

Definition pair_call_ready x y rs :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\ sp rs = caller_slot /\
  sint (register_lookup R1 rs) = x /\ sint (register_lookup R0 rs) = y /\
  register_lookup _PC rs = Ox"0000000000102A44".

Definition call_add := decimal_fragment (strict call_writes) (decimal_word 19).
Lemma call_add_exact x y rs t :
  pair_call_ready x y rs -> (call_add rs t <-> t = addition_state (clear_branch rs)).
Proof.
  intros (R&E&S&A&B&P). pose proof (proj1 (proj1 R)) as D.
  unfold call_add. rewrite (decimal_fragment_step _ _ _ _ (addition_state (clear_branch rs))).
  - unfold pc_after,addition_state. simplify_regs. reflexivity.
  - unfold decimal_fetch. rewrite P. vm_compute. reflexivity.
  - intro pc. apply addition_safe;unfold direct,user_branch,clear_branch in *;simplify_regs;assumption.
  - intros pc s. apply addition_step;unfold direct,user_branch,clear_branch in *;simplify_regs;assumption.
  - unfold addition_state,reset,clear_branch. simplify_regs. exact E.
Qed.
Lemma ready_entry rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102AF0" ->
  register_lookup R30 rs = Ox"0000000000102A48" ->
  register_lookup __BranchTaken rs = false -> entry_state rs.
Proof.
  intros (((U&G)&(SP&_)&_)&_&(ED&M&_)&_) E P L B.
  unfold entry_state. split.
  - unfold live. rewrite ED,M. vm_compute. reflexivity.
  - exact (conj (conj U (conj G L)) (conj P (conj E (conj B SP)))).
Qed.
Print Assumptions ready_entry.

Definition call_steps := cons call_add
  (cons (fun rs t => sexec rs (write_reg __BranchTaken false) t tt) nil).

Theorem pair_call x y rs :
  pair_call_ready x y rs -> progresses regstate call_steps (entered_pair x y) rs.
Proof.
  intro H. eapply segment_step;[intro t;exact (call_add_exact x y rs t H)|].
  eapply segment_step;[intro u;apply clear_step|].
  destruct H as (Ready&E&S&A&B&P).
  cbn [progresses]. unfold entered_pair,addition_state,clear_branch,reset.
  split;[preserve_ready;exact Ready|]. split.
  - apply ready_entry;[preserve_ready;exact Ready|..];simplify_regs;first [exact E|reflexivity].
  - unfold sp. simplify_regs. exact (conj S (conj A B)).
Qed.

Theorem success_from_call write x y rs ram :
  I64 x -> I64 y -> I64 (x+y) -> DecimalApplication.full_write write ->
  pair_call_ready x y rs -> load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses regstate (List.app call_steps (cons normal_path (cons dispatch nil)))
    (returned_outcome write x y ram 0 (cons (decimal_output (x+y)) nil)) rs.
Proof.
  intros X Y Sum W H Link.
  eapply segment_bind;[exact (pair_call x y rs H)|].
  intros t Entry.
  destruct (in_range_to_dispatch x y t ram X Y Sum Entry Link) as (Run&All).
  split;[exact Run|]. intros last Path.
  pose proof (decimal_returned_pair write x y last ram X Y W (All last Path)) as Out.
  destruct (overflow_bit x y) eqn:Flag;[|exact Out].
  exfalso. exact (proj1 (proj1 (flag_correct _ _ X Y)) Flag Sum).
Qed.
Print Assumptions success_from_call.
