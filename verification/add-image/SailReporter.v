(* The memory boundary is explicit. The three operations save, store and
   reload below are successful byte-level summaries. Every intervening
   instruction is a register fragment with the original Sail decoder. *)
Require Import Link CheckedAdd AddFlag Image Application FrameBytes.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailCall SailTarget SailNext SailRetry SailOpening SailFetch
 SailReturnPath SailReturnSafe SailSuccess SailInvoke SailTrap SailRoute SailOverflow
 SailSite SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram SailData.
Import Defs.
Open Scope Z.

Definition sp rs := register_lookup SP_EL0 rs.
Definition saved rs := pc_next (register_set SP_EL0 (down (sp rs)) rs).
Definition save_bytes (pair:bool) m rs :=
  let p := down (sp rs) in
  let a := register_lookup R1 rs in let b := register_lookup R30 rs in
  if pair then store 16 m (bv_unsigned p) (bv_unsigned (joined_data false a b))
  else store 8 (store 8 m (bv_unsigned (add_vec_int p 0)) (bv_unsigned a))
               (bv_unsigned (add_vec_int p 8)) (bv_unsigned b).
Definition write_site m rs :=
  store 8 m (uint (add_vec (register_lookup R1 rs) (Ox"0000000000000058")))
            (uint (register_lookup R0 rs)).
Definition reloaded pair m rs :=
  let data := report_load pair m (sp rs) in
  pc_next (register_set SP_EL0 (up (sp rs))
          (register_set R30 (snd data) (register_set R1 (fst data) rs))).

Definition summarized save load m rs out last :=
  exists at_str at_ldp,
    fetched rs (at_body 8) /\
    materialize (saved rs) at_str /\
    fetched at_str (at_setter 1) /\
    out = write_site (save_bytes save m rs) at_str /\
    fragment (ranged ret_writes) (at_setter 2) (pc_next at_str) at_ldp /\
    fetched at_ldp (at_body 12) /\
    fragment (ranged ret_writes) (at_body 13) (reloaded load out at_ldp) last.

Lemma until_load rs save m :
  direct rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102AF0" ->
  let target := at_store (saved rs) in
  let resume := linked_back (clear_branch (pc_next target)) in
  (forall s,materialize (saved rs) s <-> s = target) /\
  fetched target (at_setter 1) /\
  write_site (save_bytes save m rs) target =
    report_store save m (down (sp rs)) (register_lookup R1 rs) (register_lookup R30 rs) /\
  (forall t,fragment (ranged ret_writes) (at_setter 2) (pc_next target) t <-> t = resume) /\
  fetched resume (at_body 12) /\ sp resume = down (sp rs) /\
  register_lookup _PC resume = Ox"0000000000102B00" /\
  direct resume /\ register_lookup __ThisInstrEnc resume = __A64.
Proof.
  intros D E P target resume.
  assert (A:direct (saved rs)) by (unfold direct,user_branch,saved,pc_next;simplify_regs;exact D).
  assert (B:register_lookup _PC (saved rs) = Ox"0000000000102AF4")
    by (unfold saved,pc_next;simplify_regs;rewrite P;reflexivity).
  assert (C:register_lookup __ThisInstrEnc (saved rs) = __A64)
    by (unfold saved,pc_next;simplify_regs;exact E).
  assert (M:forall s,materialize (saved rs) s <-> s = target)
    by (intro s; exact (materialize_iff _ _ A B C)).
  destruct (site_address _ A B C) as (_&H).
  destruct (H target (proj2 (M _) eq_refl)) as (PC&F&Addr&Slot&LR&S).
  assert (V:direct target) by (unfold direct,user_branch,target;expand_site;exact A).
  assert (Enc:register_lookup __ThisInstrEnc target = __A64)
    by (unfold target;expand_site;exact C).
  split; [exact M|]. split; [exact F|]. split.
  - unfold write_site. rewrite Addr,Slot. reflexivity.
  - split.
    + intro t. apply helper_fragment.
      * unfold direct,user_branch,pc_next. simplify_regs. exact V.
      * unfold pc_next. simplify_regs. exact LR.
      * unfold pc_next. simplify_regs. rewrite PC. reflexivity.
      * unfold pc_next. simplify_regs. exact Enc.
    + unfold fetched,sp,direct,user_branch,resume,linked_back,reset,clear_branch,pc_next.
      simplify_regs. rewrite S. unfold saved,pc_next. simplify_regs.
      split; [vm_compute;reflexivity|]. split; [reflexivity|]. split; [reflexivity|]. auto.
Qed.
Print Assumptions until_load.

Definition exit_state rs last :=
  register_lookup _PC last = Ox"0000000000102A48" /\
  register_lookup R30 last = register_lookup R30 rs /\
  register_lookup R1 last = register_lookup R1 rs /\
  sp last = sp rs /\ uint (register_lookup R0 last) = message.

Theorem reporter_result l x y m save load rs :
  valid l x y -> I64 x -> I64 y -> overflow_bit x y = true ->
  overflow_prefix (invoke (SailJoin.word x) (SailJoin.word y) (frame l)) rs ->
  (exists out last,summarized save load m rs out last) /\
  forall out last, summarized save load m rs out last ->
    out = reporter_bytes l m /\ exit_state rs last.
Proof.
  intros L X Y O T.
  assert (V:overflow_bit (sint (SailJoin.word x)) (sint (SailJoin.word y)) = true)
    by (now rewrite (embed _ X),(embed _ Y)).
  destruct (report_config _ _ _ _ V T) as (D&E).
  destruct (proj2 (report_entry _ _ _ V) _ T) as (P&_&_&LR&F).
  destruct (proj2 (spill_layout _ _ _ m save load L X Y O) _ T)
    as (_&_&_&Bytes&Read&Up).
  destruct (until_load rs save m D E P) as (M&Str&Write&H&Ldp&Stack&PC&Dir&Enc).
  set (target := at_store (saved rs)) in *.
  set (resume := linked_back (clear_branch (pc_next target))) in *.
  unfold sp in Write. rewrite Bytes in Write. rewrite Bytes in Read.
  pose (r := reloaded load (reporter_bytes l m) resume).
  assert (Result:r = pc_next (register_set SP_EL0 (sp rs)
             (register_set R30 (register_lookup R30 rs)
               (register_set R1 (register_lookup R1 rs) resume)))).
  { unfold r,reloaded. rewrite Stack. unfold sp. rewrite Read,Up. reflexivity. }
  assert (K:forall last, fragment (ranged ret_writes) (at_body 13) r last <->
                         last = returned (clear_branch r)).
  { intro last. apply final_fragment.
    - unfold ordinary. rewrite Result. unfold user_branch,pc_next. simplify_regs.
      destruct Dir as (A&B). auto.
    - rewrite Result. unfold pc_next. simplify_regs. rewrite PC. reflexivity.
    - rewrite Result. unfold pc_next. simplify_regs. exact Enc. }
  split.
  - exists (reporter_bytes l m),(returned (clear_branch r)),target,resume.
    split; [exact F|]. split; [apply M;reflexivity|]. split; [exact Str|].
    split; [symmetry;exact Write|]. split; [apply H;reflexivity|].
    split; [exact Ldp|]. apply K. reflexivity.
  - intros out last (s&t&_&A&_&B&C&_&G).
    apply M in A. subst s. rewrite Write in B. subst out.
    apply H in C. subst t. apply K in G. subst last.
    split; [reflexivity|].
    assert (Addr:uint (register_lookup R0 target) = message).
    { unfold target. expand_site. reflexivity. }
    unfold exit_state. rewrite Result. unfold sp,resume,returned,linked_back,
      clear_branch,reset,pc_next. simplify_regs. auto.
Qed.
Print Assumptions reporter_result.
