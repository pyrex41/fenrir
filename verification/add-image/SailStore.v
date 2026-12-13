(* Fenrir compiler correctness. Decode the location store in pair.fen.
   The preceding stack spill is still summarized. *)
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

Definition site_mark rs := register_set SEE 648 (reset rs).

Lemma decoded_store rs pc :
  direct rs -> setup rs -> labels rs -> uint (dest rs) = slot ->
  stage (site_request (site_mark rs)) (reset rs)
    (__DecodeA64 pc (at_setter 1)) (cons (Name SEE) nil).
Proof.
  intros D S L A. rewrite site_transfer. apply Inspect.
  assert (R:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite R. apply Update. apply serve.
  - unfold user_branch,reset. simplify_regs. exact (proj1 D).
  - unfold labels,reset. simplify_regs. exact L.
  - apply can_store.
    + apply access_ready.
      * unfold direct,user_branch,reset. simplify_regs. exact D.
      * unfold setup,fixed_fields,sp0,reset. simplify_regs. exact S.
    + apply aligned_iff; [lia|]. unfold dest,reset. simplify_regs. fold (dest rs). rewrite A. reflexivity.
Qed.
Print Assumptions decoded_store.

Definition issues_location rs :=
  let t := target rs in
  materialize (saved rs) t /\ fetched t (at_setter 1) /\
  uint (dest (site_mark t)) = slot /\
  uint (register_lookup R0 (site_mark t)) = Image.message /\
  stage (site_request (site_mark t)) (reset t)
    (__DecodeA64 (uint (register_lookup _PC t)) (at_setter 1)) (cons (Name SEE) nil).

Lemma issue_from_spill rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AF0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  setup rs -> labels rs -> issues_location rs.
Proof.
  intros D P E S L.
  assert (A:direct (saved rs)) by (unfold direct,user_branch,saved,pc_next;simplify_regs;exact D).
  assert (B:register_lookup _PC (saved rs) = Ox"0000000000102AF4")
    by (unfold saved,pc_next;simplify_regs;rewrite P;reflexivity).
  assert (C:register_lookup __ThisInstrEnc (saved rs) = __A64)
    by (unfold saved,pc_next;simplify_regs;exact E).
  assert (M:materialize (saved rs) (target rs))
    by (apply (materialize_iff _ _ A B C); reflexivity).
  destruct (proj2 (site_address _ A B C) _ M) as (_&F&Addr&Slot&_).
  split; [exact M|]. split; [exact F|]. split.
  - unfold dest,site_mark,reset. simplify_regs. exact Slot.
  - split.
    + unfold site_mark,reset. simplify_regs. exact Addr.
    + apply decoded_store; [| | |exact Slot].
      * unfold direct,user_branch,target. expand_site. exact A.
      * unfold setup,fixed_fields,sp0,target,saved. expand_site. exact S.
      * unfold labels,target,saved. expand_site. exact L.
Qed.

Theorem reporter_request l x y :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  let path := overflow_prefix (idle (begin_call l x y)) in
  (exists rs,path rs) /\
  forall rs,path rs -> inputs_ok rs /\ inputs_ok (reload_state rs) /\
    descriptors rs /\ issues_location rs.
Proof.
  intros L X Y O path.
  destruct (checked_descriptors _ _ _ L X Y O) as (Run&All).
  split; [exact Run|]. intros rs T. destruct (All _ T) as (A&B&C).
  split; [exact A|]. split; [exact B|]. split; [exact C|].
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&_).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (begin_call l x y))).
  { unfold over,idle,begin_call. simplify_regs. now rewrite M,N,(embed _ X),(embed _ Y). }
  destruct (proj2 (generic_report _ I V) rs T) as (P&_&D&E&_).
  apply issue_from_spill;try assumption.
  - destruct (preserved _ _ I V T) as (SP&Keep&Sample).
    split; [exact SP|]. split.
    + apply Keep. unfold fixed_fields,idle. simplify_regs. exact (proj1 (invoke_defaults _ _ _)).
    + rewrite Sample. unfold idle. simplify_regs. reflexivity.
  - eapply labels_preserved; [exact I| |exact V|exact T].
    unfold labels,idle,invoke,start,inputs. simplify_regs. exact core_labels.
Qed.
Print Assumptions issue_from_spill.
Print Assumptions reporter_request.
