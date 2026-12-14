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
Require Import Link CheckedAdd AddFlag DecimalDigits DecimalFrame DecimalFormatted
  DecimalSend DecimalWriteRequest DecimalHostReply DecimalSendPayload DecimalReturn
  SiteReady SiteWalk CallerRead SailReporter DecimalLoop DecimalInduction DecimalEntry.
Require DecimalApplication.

Require Import DecimalHeaderPointer DecimalHeaderLength DecimalHeaderCall DecimalHeaderEntry
  DecimalSiteCall DecimalStrings DecimalConsoleRound DecimalFailureExit DecimalOne Segment FrameBytes RuntimeReturn ResultFrame.
Require DecimalLoaded DecimalImage.

Require Import DecimalReport DecimalLocationPage DecimalLocationFinish DecimalLocationDecode
  DecimalScanEntry DecimalScanStart DecimalFetch DecimalWords SailSite SailStage.

Require Import DecimalAfterHeader DecimalScanInputs DecimalScanFetch DecimalScanIteration
  DecimalScanLength DecimalScanComplete ScanTotal ScanTrace SailParameters SailStackRequests SailWordStep SailGuarded.
Require DecimalGraduation.

(* The second call receives exactly the count before the NUL. The two
   chunks are joined only at the observation boundary. *)
Definition complete_diagnostic write ram first rs :=
  (exists t, trim rs t) /\ forall t, trim rs t ->
    (exists last out chunk, location_sent write ram t last out chunk) /\
    forall last out chunk, location_sent write ram t last out chunk ->
      out = ram /\ List.app first chunk = DecimalGraduation.diagnostic /\
      progresses regstate (cons decimal_one_instr nil) (decimal_failure_exit out) last.

Lemma finish_diagnostic write ram first rs :
  DecimalApplication.full_write write -> decimal_strings ram ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  first = DecimalLoaded.prefix -> scan_finished caller_slot rs ->
  complete_diagnostic write ram first rs.
Proof.
  intros W M Link -> (_&Step&All).
  split;[exact Step|]. intros t T.
  destruct (All _ T) as ((R&E&S&B&I&P)&Fetch).
  assert (Ptr:uint (register_lookup R0 t) = DecimalImage.message)
    by (rewrite B;reflexivity).
  destruct (report_location write ram t W M R P E Ptr I S Link) as (Run&Every).
  split;[exact Run|]. intros last out chunk H.
  destruct (Every _ _ _ H) as (Mem&Bytes&Release).
  split;[exact Mem|]. split;[rewrite Bytes;reflexivity|exact Release].
Qed.

Definition scan_report write ram first page :=
  decimal_fetch page (decimal_word 47) /\
  (exists z, sexec page (write_reg __BranchTaken false) z tt) /\
  forall z, sexec page (write_reg __BranchTaken false) z tt ->
    stage (fun s m => source_read ram (mark_pair 630 z) s m /\ scan_entry caller_slot s /\
      forall u, increment (source_loaded s) u ->
      forall last, start_count u last ->
        all_scans regstate (iteration ram) (complete_diagnostic write ram first)
          last (List.app DecimalApplication.site (cons 0 nil)))
      (reset z) (__DecodeA64 (uint (register_lookup _PC page)) (decimal_word 47))
      (cons (Name SEE) nil).

Definition overflow_report write ram rs :=
  (exists last out first, reported write ram rs last out first) /\
  forall last out first, reported write ram rs last out first ->
    out = ram /\ progresses regstate (cons page_step nil) (scan_report write out first) last.

Theorem decimal_overflow write ram rs :
  DecimalApplication.full_write write -> decimal_strings ram ->
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102AA4" ->
  register_lookup __ThisInstrEnc rs = __A64 -> sp rs = caller_slot ->
  load 8 ram DecimalImage.slot = DecimalImage.message ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  overflow_report write ram rs.
Proof.
  intros W M R P E SP Slot Link.
  destruct (after_header write ram rs W M R P E SP Slot) as (Start&All).
  split;[exact Start|]. intros last out first Run.
  destruct (All _ _ _ Run) as (Header&Mem&Step&Every).
  subst out. split;[reflexivity|]. split;[exact Step|].
  intros page H. pose proof (Every _ H) as Entry.
  split;[exact (proj1 Entry)|]. split;[exact (proj1 (proj2 Entry))|].
  intros z Clear.
  eapply refine_stage;[exact (scan_from_entry _ _ _ (inputs_from_strings ram M) Entry z Clear)|].
  intros s m (Read&Begin&Count). split;[exact Read|]. split;[exact Begin|].
  intros u Advance t Init. eapply scan_postcondition;[exact (Count _ Advance _ Init)|].
  intros final Done. exact (finish_diagnostic write ram first final W M Link Header Done).
Qed.
Print Assumptions decimal_overflow.
