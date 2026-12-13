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

(* Fields for the checked-add example's constructed call. They must
   still be established by an actual Solo5 launch. *)
Definition mte_off rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_MTE2) = false.

Lemma core_mte : mte_off core.
Proof. vm_compute. reflexivity. Qed.

Lemma mte_preserved rs last :
  entry_state rs -> mte_off rs -> over rs -> overflow_prefix rs last -> mte_off last.
Proof.
  intros H L O (mid&A&B). apply (loaded_prefix _ _ H) in A. subst mid.
  destruct (at_restore _ H O) as (SP&U&P&E&_).
  apply (route_iff _ _ SP U P E) in B. subst last.
  unfold mte_off,before_push,redirect,at_report,fail_code,back,pc_next,restored,
    marked,reset,clear_branch. simplify_regs.
  unfold selected,after_dir. destruct (ov _);
    unfold before_dir,next,pc_next,final_regs,taken,snapped,reset;
    simplify_regs;exact L.
Qed.

Definition fields rs := direct rs /\ setup rs /\ labels rs /\ mte_off rs.
Definition usable rs := sp0 rs /\ plain rs /\ quiet rs /\ access_ok rs.

Lemma valid_fields rs : fields rs -> usable rs.
Proof.
  intros (D&S&L&M). pose proof (access_ready _ D S) as A.
  destruct S as (SP&(_&F)&I). destruct L as (_&T&_).
  split; [exact SP|]. split; [now split|].
  split; [split;[exact T|now split]|exact A].
Qed.

Lemma before_data l x y rs :
  I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (idle (begin_call l x y)) rs -> fields rs.
Proof.
  intros X Y O T.
  destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l)) as (H&M&N&_).
  pose proof (idle_entry _ H) as I.
  assert (V:over (idle (begin_call l x y))).
  { unfold over,idle,begin_call. simplify_regs. now rewrite M,N,(embed _ X),(embed _ Y). }
  destruct (proj2 (generic_report _ I V) rs T) as (_&_&D&_).
  split; [exact D|]. split.
  - destruct (preserved _ _ I V T) as (SP&Keep&Sample).
    split; [exact SP|]. split.
    + apply Keep. unfold fixed_fields,idle. simplify_regs. exact (proj1 (invoke_defaults _ _ _)).
    + rewrite Sample. unfold idle. simplify_regs. reflexivity.
  - split.
    + eapply SailGpr.labels_preserved; [exact I| |exact V|exact T].
      unfold labels,idle,invoke,start,inputs. simplify_regs. exact core_labels.
    + eapply mte_preserved; [exact I| |exact V|exact T].
      unfold mte_off,idle,invoke,start,inputs. simplify_regs. exact core_mte.
Qed.

Definition push_state rs := mark_pair 616 rs.
Definition store_state rs := site_mark (target rs).
Definition pop_state rs := mark_pair 609 (reload_state rs).

Lemma marked_fields rs :
  fields rs -> usable (push_state rs) /\ usable (store_state rs) /\ usable (pop_state rs).
Proof.
  intro H. split;[|split]; apply valid_fields;
    unfold fields,direct,user_branch,setup,fixed_fields,sp0,labels,mte_off,
      push_state,store_state,pop_state,mark_pair,site_mark,target,
      reload_state,saved,linked_back,reset; expand_site;exact H.
Qed.
Print Assumptions core_mte.
Print Assumptions mte_preserved.
Print Assumptions valid_fields.
Print Assumptions before_data.
Print Assumptions marked_fields.
