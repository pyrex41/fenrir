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
Lemma selected_ready rs : ready_at rs -> ready_at (selected rs).
Proof.
  intro R. unfold selected,after_dir.
  assert (F:ready_at (final_regs (reset (SailOpening.next rs)))).
  { apply ready_add_flags. unfold reset,SailOpening.next,pc_next,snapped,reset. preserve_ready. exact R. }
  destruct (ov (reset (SailOpening.next rs)));unfold taken,before_dir,pc_next;preserve_ready;exact F.
Qed.
Print Assumptions selected_ready.

Lemma successful_ready rs last :
  ready_at rs -> entry_state rs -> no_overflow rs -> normal_path rs last ->
  ready_at last /\ register_lookup __ThisInstrEnc last = __A64.
Proof.
  intros R Entry N (mid&Open&End).
  apply (loaded_prefix _ _ Entry) in Open. subst mid.
  destruct (in_range _ Entry N) as (O&P&E&_).
  apply (suffix_iff _ _ O P E) in End. subst last.
  pose proof (selected_ready _ R) as Mid.
  unfold finish,returned,pc_next,zeroed,marked,reset,clear_branch.
  split;[preserve_ready;exact Mid|simplify_regs;exact E].
Qed.
Print Assumptions successful_ready.

Definition entered_pair x y rs :=
  ready_at rs /\ entry_state rs /\ sp rs = caller_slot /\
  sint (register_lookup R1 rs) = x /\ sint (register_lookup R0 rs) = y.

Theorem in_range_to_dispatch x y rs ram :
  I64 x -> I64 y -> I64 (x+y) -> entered_pair x y rs ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses regstate (cons normal_path nil) (fun t => returned_pair x y t ram) rs.
Proof.
  intros X Y Sum (R&Entry&Stack&A&B) Link.
  destruct (AddFlag.flag_correct x y X Y) as (Bad&Low).
  assert (Flag:AddFlag.overflow_bit x y = false).
  { destruct (AddFlag.overflow_bit x y) eqn:F;[exfalso;apply (proj1 Bad eq_refl);exact Sum|reflexivity]. }
  assert (N:no_overflow rs) by (unfold no_overflow;now rewrite A,B).
  destruct (normal_return rs Entry N) as (Run&All). split;[exact Run|].
  intros t H. destruct (successful_ready _ _ R Entry N H) as (Ready&Enc).
  destruct (All t H) as (PC&Status&_&SP&Val).
  rewrite A,B,(Low Flag) in Val.
  unfold returned_pair. rewrite Flag.
  split;[exact Ready|]. split;[exact Enc|]. split;[exact PC|].
  split;[exact (eq_trans SP Stack)|]. split;[exact Link|]. split;[exact Status|].
  now rewrite signed_residue,Val.
Qed.
Print Assumptions in_range_to_dispatch.
