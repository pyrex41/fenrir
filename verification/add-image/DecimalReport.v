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

Definition reported write ram rs last out chunk :=
  exists c, decimal_header_path rs c /\ console_round write c ram last out chunk.

Theorem report_header write ram rs :
  DecimalApplication.full_write write -> decimal_strings ram ->
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102AA4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last out chunk, reported write ram rs last out chunk) /\
  forall last out chunk, reported write ram rs last out chunk ->
    resumed Diagnostic rs last /\ out = ram /\ chunk = DecimalLoaded.prefix.
Proof.
  intros W M R P E.
  pose proof (fun t => decimal_header_entry_iff rs t (proj1 (proj1 R)) P E) as K.
  set (c := decimal_header_entry rs).
  assert (Payload:payload_ready ram DecimalLoaded.prefix c).
  { unfold payload_ready,c,decimal_header_entry,decimal_header_sized,decimal_header_buffer,
      decimal_header_call_state,header_reg,marked,pc_next,clear_branch,reset.
    split;[preserve_ready;exact R|]. simplify_regs.
    split;[reflexivity|]. split;[exact E|]. exact (proj1 (decimal_loaded_strings ram M)). }
  assert (Stack:sp c = sp rs).
  { unfold sp,c,decimal_header_entry,decimal_header_sized,decimal_header_buffer,
      decimal_header_call_state,header_reg,marked,pc_next,clear_branch,reset.
    simplify_regs. reflexivity. }
  destruct (round_exact write Diagnostic ram DecimalLoaded.prefix c W Payload
    ltac:(cbv;lia) ltac:(unfold c,decimal_header_entry,decimal_header_call_state; simplify_regs;reflexivity)) as ((last&out&chunk&H)&All).
  split.
  - exists last,out,chunk,c. split;[apply K;reflexivity|exact H].
  - intros t m bs (a&A&B). apply K in A. subst a.
    destruct (All _ _ _ B) as ((Rt&Et&Pt&St)&Rest).
    split;[|exact Rest]. unfold resumed. rewrite <- Stack. exact (conj Rt (conj Et (conj Pt St))).
Qed.
Print Assumptions report_header.

Definition location_sent write ram rs last out chunk :=
  exists c, decimal_site_call_instr rs c /\ console_round write c ram last out chunk.

Theorem report_location write ram rs :
  DecimalApplication.full_write write -> decimal_strings ram ->
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102ACC" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  uint (register_lookup R0 rs) = DecimalImage.message ->
  uint (register_lookup R1 rs) = Z.of_nat (List.length DecimalApplication.site) ->
  sp rs = caller_slot -> load 8 ram (uint caller_slot) = uint runtime_link ->
  (exists last out chunk, location_sent write ram rs last out chunk) /\
  forall last out chunk, location_sent write ram rs last out chunk ->
    out = ram /\ chunk = DecimalApplication.site /\
    progresses regstate (cons decimal_one_instr nil) (decimal_failure_exit out) last.
Proof.
  intros W M R P E Ptr Len SP Link.
  pose proof (fun t => decimal_site_call_loaded rs t (proj1 (proj1 R)) P E) as K.
  set (c := decimal_site_call_state (clear_branch rs)).
  assert (Payload:payload_ready ram DecimalApplication.site c).
  { unfold payload_ready,c,decimal_site_call_state,clear_branch,reset.
    split;[preserve_ready;exact R|]. simplify_regs. rewrite Ptr,Len,Nat2Z.id.
    split;[reflexivity|]. split;[exact E|]. exact (proj2 (proj2 (decimal_loaded_strings ram M))). }
  assert (Stack:sp c = caller_slot).
  { unfold sp,c,decimal_site_call_state,clear_branch,reset. simplify_regs. exact SP. }
  destruct (round_exact write Location ram DecimalApplication.site c W Payload
    ltac:(cbv;lia) ltac:(unfold c,decimal_site_call_state; simplify_regs;reflexivity)) as ((last&out&chunk&H)&All).
  split.
  - exists last,out,chunk,c. split;[apply K;reflexivity|exact H].
  - intros t m bs (a&A&B). apply K in A. subst a.
    destruct (All _ _ _ B) as ((Rt&Et&Pt&St)&Mem&Bytes).
    subst m. split;[reflexivity|]. split;[exact Bytes|].
    apply decimal_failure_release;try assumption. now rewrite St.
Qed.
Print Assumptions report_location.
