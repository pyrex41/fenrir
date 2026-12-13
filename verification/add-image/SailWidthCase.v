Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs. Open Scope Z.
Require Import BuriArm.BuriArmSeq SailStackPath SailAccess SailLabels SailGpr SailStackRequests
  SailRegime SailContext SailBeginTranslation SailWidth SailInitWidth SailStage SailDescriptor.
Require Import SailEntryWidth.

Definition old_call l x y := idle (begin_call l x y).

Lemma input_profile l x y : profile 1 (old_call l x y).
Proof.
  unfold profile, old_call, begin_call, idle, invoke, start, inputs.
  split; [unfold translation_fields; simplify_regs; exact translation_defaults|].
  split; [unfold width; simplify_regs; exact core_width|].
  split; [unfold labels; simplify_regs; exact core_labels|].
  split; [unfold fixed_fields; simplify_regs; exact core_constants|].
  simplify_regs. reflexivity.
Qed.

Lemma change_width rs :
  entry_state rs -> profile 1 rs -> entry_state (with_width rs) /\ profile 56 (with_width rs).
Proof.
  intros H (F&_&L&C&S). split.
  - unfold entry_state,live,ordinary,user_branch,with_width. simplify_regs. exact H.
  - unfold profile,with_width.
    split; [unfold translation_fields; simplify_regs;exact F|].
    split; [unfold width;now rewrite register_lookup_set|].
    split; [unfold labels; simplify_regs; exact L|].
    split; [unfold fixed_fields; simplify_regs; exact C|].
    simplify_regs. exact S.
Qed.

Lemma both_states l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  reaches_save 1 (old_call l x y) /\ reaches_save 56 (with_width (old_call l x y)).
Proof.
  intros L X Y O.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&SP).
  pose proof (idle_entry _ H) as I. pose proof (input_profile l x y) as P.
  change (entry_state (old_call l x y)) in I.
  assert (V:over (old_call l x y)).
  { unfold over,old_call,idle,begin_call. simplify_regs. now rewrite M,N,(embed _ X),(embed _ Y). }
  assert (B:sp (old_call l x y)=frame l).
  { unfold sp,old_call,idle,begin_call. simplify_regs. exact SP. }
  destruct (change_width _ I P) as (E&F).
  split; [exact (to_save _ _ _ _ _ L I V B P)|]. eapply to_save;[exact L|exact E| | |exact F].
  - unfold over,with_width. simplify_regs. exact V.
  - unfold sp,with_width. simplify_regs. exact B.
Qed.

(* At the first decoded save, compare the actual address size helper.
   No claim that FullTranslate has executed, nor that boot gave this state. *)
Theorem width_contrast l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let rs:=old_call l x y in
  (exists t,overflow_prefix rs t) /\ (exists t,overflow_prefix (with_width rs) t) /\
  (forall t,overflow_prefix rs t -> forall s n, ~sexec (mark_pair 616 t) (AArch64_PAMax tt) s n) /\
  (forall t,overflow_prefix (with_width rs) t ->
    reads (mark_pair 616 t) (fun n => n = 56) (AArch64_PAMax tt)).
Proof.
  intros L X Y O. cbv zeta. destruct (both_states _ _ _ L X Y O) as ((A&B)&(C&D)).
  split;[exact A|]. split;[exact C|]. split.
  - intros t T s n. destruct (B t T) as (_&_&W&_). exact (width_one _ _ _ W).
  - intros t T. destruct (D t T) as (_&_&W&_). exact (width_56 _ W).
Qed.

Print Assumptions input_profile.
Print Assumptions change_width.
Print Assumptions both_states.
Print Assumptions width_contrast.
