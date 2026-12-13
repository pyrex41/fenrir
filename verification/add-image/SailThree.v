(* Join the three separate decoder prefixes on the same overflow path.
   Transitions between requests still use the byte summaries. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.
Require Import BuriArm.BuriArmDecode SailCall SailTransfer SailStackPath SailAccess SailLabels SailGpr SailStage SailIssue.
Require Import BuriArm.BuriArmSeq BuriArm.BuriArmAdds SailSingle SailDescriptor SailPrefix.
Require Import SailFirst SailStore.
Require Import SailStackRequests.

Definition three_requests l rs :=
  let r := reload_state rs in
  sp rs = frame l /\ register_lookup R1 rs = Ox"0000000000000001" /\
  register_lookup R30 rs = Ox"0000000000102A48" /\
  fetched rs (at_body 8) /\ saving rs /\ issues_location rs /\
  fetched r (at_body 12) /\ sp r = down (frame l) /\ loading r.

Theorem reporter_requests l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (idle (begin_call l x y)) in
  (exists rs,path rs) /\
  forall rs,path rs -> descriptors rs /\ three_requests l rs.
Proof.
  intros L X Y O path.
  destruct (reporter_request _ _ _ L X Y O) as (Run&All).
  split; [exact Run|]. intros rs T. destruct (All _ T) as (_&_&C&Site).
  split; [exact C|].
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&Ptr).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (begin_call l x y))).
  { unfold over,idle,begin_call. simplify_regs. now rewrite M,N,(embed _ X),(embed _ Y). }
  destruct (proj2 (generic_report _ I V) rs T) as (P&S&D&E&One&Link).
  assert (SF:sp rs = frame l) by (rewrite S;unfold sp,idle,begin_call;simplify_regs;exact Ptr).
  assert (F:labels rs).
  { eapply labels_preserved; [exact I| |exact V|exact T].
    unfold labels,idle,invoke,start,inputs. simplify_regs. exact core_labels. }
  assert (R:setup rs).
  { destruct (preserved _ _ I V T) as (SP&Keep&Sample).
    split; [exact SP|]. split.
    - apply Keep. unfold fixed_fields,idle. simplify_regs. exact (proj1 (invoke_defaults _ _ _)).
    - rewrite Sample. unfold idle. simplify_regs. reflexivity. }
  destruct (stack_checks _ _ _ L) as (A&B&_&G&_).
  destruct (until_load rs false (fun _ => 0) D E P) as (_&_&_&_&Fetch&Stack&_&Dir&_).
  assert (Back:sp (reload_state rs) = down (frame l)) by (rewrite <- SF;exact Stack).
  split; [exact SF|]. split; [exact One|]. split; [exact Link|]. split.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - split.
    + apply decoded_save; [|now rewrite SF]. split; [exact D|]. split; [exact R|].
      split; [exact F|now rewrite SF].
    + split; [exact Site|]. split; [exact Fetch|]. split; [exact Back|].
      apply decoded_load; [|now rewrite Back].
      split; [exact Dir|]. split; [now apply at_reload|]. split; [|now rewrite Back].
      unfold labels,reload_state,saved,linked_back. expand_site. exact F.
Qed.
Print Assumptions reporter_requests.
