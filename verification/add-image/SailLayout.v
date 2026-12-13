Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs. Open Scope Z.
Require Import SailStackPath SailGpr FrameBytes SailArithmetic SailLabels SailStage SailAccess SailTranslate SailWordStep
  SailActions SailFinish SailStackRequests SailIssue SailStore SailThree.
Require Import SailFields SailRam.

Definition locations l rs :=
  let s := push_state rs in let t := store_state rs in let r := pop_state rs in
  sp s = frame l /\ sp r = down (frame l) /\
  uint (register_lookup R1 s) = 1 /\ uint (register_lookup R30 s) = caller /\
  uint (dest t) = slot /\ uint (register_lookup R0 t) = Image.message /\
  uint (low_at (down (frame l))) = spill l /\
  uint (high_at (down (frame l))) = spill l + 8.

Lemma mark_sp k rs : sp (mark_pair k rs) = sp rs.
Proof. unfold sp,mark_pair,reset. simplify_regs. reflexivity. Qed.

Lemma where_words l x y rs :
  valid l x y -> three_requests l rs -> locations l rs.
Proof.
  intros L (SP&X&Y&_&_&(_&_&Addr&Ptr&_)&_&R&_).
  destruct (pointers _ _ _ L) as (_&_&Lo&Hi&_).
  split;[unfold push_state;rewrite mark_sp;exact SP|].
  split;[unfold pop_state;rewrite mark_sp;exact R|].
  split;[unfold push_state,mark_pair,reset;simplify_regs;rewrite X;reflexivity|].
  split;[unfold push_state,mark_pair,reset;simplify_regs;rewrite Y;reflexivity|].
  split; [exact Addr|]. split; [exact Ptr|].
  split;rewrite word_unsigned; [exact Lo|exact Hi].
Qed.

Lemma aligned_word l (p v:mword 64) :
  word_ok l (uint p) (uint v) -> IsAligned__1 p 8 = true.
Proof. intros (_&_&A&_). apply aligned_iff; [lia|exact A]. Qed.

Lemma prepare_save l mapping rs :
  usable rs ->
  word_ok l (uint (low_at (down (sp rs)))) (uint (register_lookup R1 rs)) ->
  word_ok l (uint (high_at (down (sp rs)))) (uint (register_lookup R30 rs)) ->
  save_contract l mapping rs.
Proof.
  intros (SP&P&Q&A) W1 W2.
  split; [exact SP|]. split; [exact (proj2 (proj2 Q))|].
  split; [apply can_store;[exact A|exact (aligned_word _ _ _ W2)]|].
  split;intros d D;apply store_path; [exact P|exact Q| |exact W1|exact P|exact Q| |exact W2].
  - exact (aligned_word _ _ _ W1).
  - exact (aligned_word _ _ _ W2).
Qed.

Lemma prepare_site l mapping rs :
  usable rs -> word_ok l (uint (dest rs)) (uint (register_lookup R0 rs)) ->
  site_contract l mapping rs.
Proof.
  intros (_&P&Q&_) W. split; [exact (proj2 (proj2 Q))|].
  intros d D. apply store_path;[exact P|exact Q| |exact W]. exact (aligned_word _ _ _ W).
Qed.

Lemma prepare_load mapping rs :
  usable rs -> IsAligned__1 (low_at (sp rs)) 8 = true ->
  IsAligned__1 (high_at (sp rs)) 8 = true -> load_contract mapping rs.
Proof.
  intros (SP&P&Q&A) L H.
  split; [exact SP|]. split; [exact (proj2 (proj2 Q))|].
  split; [exact (proj1 (proj2 A))|]. split; [now apply can_load|].
  split;intros d D;apply load_path;[exact P|exact Q|exact L|exact P|exact Q|exact H].
Qed.

Definition contracts l mapping rs :=
  save_contract l mapping (push_state rs) /\ site_contract l mapping (store_state rs) /\
  load_contract mapping (pop_state rs).

Theorem data_paths l x y rs :
  valid l x y -> fields rs -> three_requests l rs -> forall mapping, contracts l mapping rs.
Proof.
  intros L F R mapping.
  destruct (where_words _ _ _ _ L R) as (S&B&X&Y&D&V&Lo&Hi).
  destruct (marked_fields _ F) as (U&T&K).
  destruct (report_frame _ _ _ (fun _ => 0) L) as (W1&W2&W3&_).
  split.
  - apply prepare_save;[exact U|rewrite S,Lo,X|rewrite S,Hi,Y];assumption.
  - split.
    + apply prepare_site;[exact T|now rewrite D,V].
    + apply prepare_load;[exact K|rewrite B|rewrite B].
      * apply aligned_iff;[lia|rewrite Lo;exact (proj1 (proj2 (proj2 W1)))].
      * apply aligned_iff;[lia|rewrite Hi;exact (proj1 (proj2 (proj2 W2)))].
Qed.
Print Assumptions mark_sp.
Print Assumptions where_words.
Print Assumptions aligned_word.
Print Assumptions prepare_save.
Print Assumptions prepare_site.
Print Assumptions prepare_load.
Print Assumptions data_paths.
