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

Require Import DecimalCallEntry DecimalBodyRoute DecimalRestore.

Require Import DecimalToReporter DecimalEndPath DecimalInputAdvance EntryBuffer EntryMemory.

Definition arithmetic_paths write x y ram rs :=
  (I64 (x+y) ->
    progresses regstate (List.app call_steps (cons normal_path (cons dispatch nil)))
      (returned_outcome write x y ram 0 (cons (decimal_output (x+y)) nil)) rs) /\
  (~ I64 (x+y) ->
    progresses regstate (List.app call_steps (cons overflow_prefix nil)) report_start rs).

Theorem parsed_arithmetic write x y ram rs :
  I64 x -> I64 y -> DecimalApplication.full_write write ->
  request_buffer x y ram -> command_ready rs ->
  progresses regstate (parse_checked (link_ram ram))
    (arithmetic_paths write x y (link_ram ram)) rs.
Proof.
  intros X Y W Req Ready.
  pose proof (proj1 (preserved_request x y ram X Y Req)) as Buffer.
  eapply segment_map;[exact (checked_request x y (link_ram ram) rs X Y Ready Buffer)|].
  intros t (R&E&S&A&B&P&_).
  assert (Call:pair_call_ready x y t)
    by exact (conj R (conj E (conj S (conj A (conj B P))))).
  split.
  - intro Sum. exact (success_from_call write x y t (link_ram ram) X Y Sum W Call
      (proj1 (saved_link_bytes ram))).
  - intro Bad. exact (overflow_from_call x y t X Y Bad Call).
Qed.
Print Assumptions parsed_arithmetic.
