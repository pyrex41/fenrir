(* Compiler-correctness obligation for the checked-add reporter. The
   initial register state is constructed by SailInvoke, not a boot state. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.

Definition idle rs := register_set SPESampleInFlight false rs.
Definition setup rs := sp0 rs /\ fixed_fields rs /\ register_lookup SPESampleInFlight rs = false.

Lemma idle_entry rs : entry_state rs -> entry_state (idle rs).
Proof. unfold entry_state,live,ordinary,user_branch,idle. simplify_regs. auto. Qed.

Lemma invoke_defaults a b ptr :
  fixed_fields (invoke a b ptr) /\ register_lookup SPESampleInFlight (invoke a b ptr) = true.
Proof.
  unfold fixed_fields,invoke,start,inputs. simplify_regs. split; [exact core_constants|exact initial_sample].
Qed.

Lemma preserved rs last :
  entry_state rs -> over rs -> overflow_prefix rs last ->
  sp0 last /\ (fixed_fields rs -> fixed_fields last) /\
  register_lookup SPESampleInFlight last = register_lookup SPESampleInFlight rs.
Proof.
  intros H O (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  unfold fixed_fields,sp0,before_push,redirect,at_report,fail_code,back,
    pc_next,restored,marked,reset,clear_branch. simplify_regs.
  split; [exact SP|].
  unfold selected,after_dir. destruct (ov _);
    unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
    simplify_regs;auto.
Qed.

Lemma generic_report rs : entry_state rs -> over rs ->
  (exists last,overflow_prefix rs last) /\
  forall last, overflow_prefix rs last ->
    register_lookup _PC last = Ox"0000000000102AF0" /\
    sp last = sp rs /\ direct last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup R1 last = Ox"0000000000000001" /\
    register_lookup R30 last = Ox"0000000000102A48".
Proof.
  intros H O. destruct (at_restore _ H O) as (SP&U&P&E&R&LR).
  destruct (route_result _ SP U P E) as ([z Run]&All).
  split.
  - exists z,(selected rs). split; [apply (loaded_prefix _ _ H);reflexivity|exact Run].
  - intros last (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
    destruct (All _ B) as (PC&S&V&K&_). rewrite R in S. rewrite LR in K.
    split; [exact PC|]. split; [exact S|].
    assert (G:vec_access_dec (register_lookup FeatureImpl (selected rs))
                           (num_of_Feature FEAT_GCS) = false).
    { unfold selected,after_dir. destruct (ov _);
        unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;simplify_regs;
        destruct H as (_&(_&G&_)&_);exact G. }
    apply (route_iff _ _ SP U P E) in B. subst last.
    split; [|split; [|split; [exact V|exact K]]].
    + unfold direct,user_branch,before_push,redirect,at_report,fail_code,back,
        pc_next,restored,marked,reset,clear_branch. simplify_regs. split; [exact U|exact G].
    + unfold before_push,redirect,at_report,fail_code,back,
        pc_next,restored,marked,reset,clear_branch. simplify_regs. exact E.
Qed.

Definition inputs_ok rs :=
  reads rs (fun v => v = tt) (CheckSPAlignment tt) /\
  reads rs (fun p => p = sp rs) (SP_read tt) /\
  reads rs (fun b => b = false) (HaveLSE2Ext tt) /\
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) /\
  register_lookup SPESampleInFlight rs = false.

Lemma prepare_pair rs : direct rs -> setup rs ->
  IsAligned__1 (sp rs) 16 = true -> inputs_ok rs.
Proof.
  intros (U&G) (S&(B&F)&Profile) Align.
  split; [now apply stack_check|]. split; [now apply stack_read|].
  split.
  - unfold HaveLSE2Ext,IsFeatureImplemented. apply Lookup. apply Returns. exact F.
  - split; [|exact Profile].
    rewrite <- B. exact (byte_order _ U).
Qed.

Definition reload_state rs :=
  linked_back (clear_branch (pc_next (at_store (saved rs)))).

Lemma at_reload rs : setup rs -> setup (reload_state rs).
Proof.
  unfold setup,fixed_fields,sp0,reload_state,linked_back,saved. expand_site. tauto.
Qed.

Theorem reporter_stack l x y rs :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (idle (invoke (SailJoin.word x) (SailJoin.word y) (frame l))) rs ->
  inputs_ok rs /\ inputs_ok (reload_state rs) /\
  IsAligned__1 (down (sp rs)) 8 = true /\
  IsAligned__1 (add_vec_int (down (sp rs)) 0) 8 = true /\
  IsAligned__1 (add_vec_int (down (sp rs)) 8) 8 = true.
Proof.
  intros L X Y O T.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&A&B&Ptr).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (invoke (SailJoin.word x) (SailJoin.word y) (frame l)))).
  { unfold over,idle. simplify_regs. now rewrite A,B,(embed _ X),(embed _ Y). }
  destruct (proj2 (generic_report _ I V) _ T) as (P&S&D&E&_).
  destruct (preserved _ _ I V T) as (SP&Keep&Sample).
  assert (C:setup rs).
  { split; [exact SP|]. split.
    - apply Keep. unfold fixed_fields,idle. simplify_regs. exact (proj1 (invoke_defaults _ _ _)).
    - rewrite Sample. unfold idle. simplify_regs. reflexivity. }
  assert (SF:sp rs = frame l) by (rewrite S;unfold sp,idle;simplify_regs;exact Ptr).
  clear S. rename SF into S.
  destruct (stack_checks _ _ _ L) as (F&Align&Low&G&Hi&_).
  destruct (until_load rs false (fun _ => 0) D E P) as (_&_&_&_&_&Stack&_&Dir&_).
  rewrite S. split; [apply prepare_pair;try assumption;now rewrite S|].
  split; [|auto]. apply prepare_pair.
  - exact Dir.
  - now apply at_reload.
  - unfold reload_state. now rewrite Stack,S.
Qed.
Print Assumptions idle_entry.
Print Assumptions invoke_defaults.
Print Assumptions preserved.
Print Assumptions generic_report.
Print Assumptions prepare_pair.
Print Assumptions at_reload.
Print Assumptions reporter_stack.
