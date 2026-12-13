(* After the spill and before the store. No memory event is summarized by
   the register policy. Both endpoints remain separate proof obligations. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailCall SailTarget SailNext SailRetry SailOpening SailGuarded
  SailFetch SailSuccess SailRoute SailSite.
Import Defs.
Open Scope Z.

Definition materialize rs last :=
  exists s t u,
    fragment (strict (page_writes (Name R0))) (at_body 9) rs s /\
    fragment (strict (page_writes (Name R0))) (at_body 10) s t /\
    fragment (strict call_writes) (at_body 11) t u /\
    fragment (strict (page_writes (Name R1))) (at_setter 0) u last.

Definition src rs := pc_next (page0 (clear_branch rs)).
Definition label rs := pc_next (label0 (clear_branch (src rs))).
Definition helper rs := called (clear_branch (label rs)).
Definition at_store rs := pc_next (page1 (clear_branch (helper rs))).

Ltac expand_site :=
  unfold at_store,helper,label,src,pc_next,called,page0,page1,label0,reset,clear_branch;
  simplify_regs.

Theorem materialize_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AF4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (materialize rs last <-> last = at_store rs).
Proof.
  intros D P E.
  assert (A:forall s,fragment (strict (page_writes (Name R0))) (at_body 9) rs s
           <-> s = src rs).
  { intro s. rewrite (fragment_step _ _ _ _ (page0 (clear_branch rs))).
    - unfold pc_after. expand_site. reflexivity.
    - unfold fetched. rewrite P. vm_compute. reflexivity.
    - intro pc. apply page0_safe. expand_site. exact P.
    - intros pc u. apply page0_step. expand_site. exact P.
    - expand_site. exact E. }
  assert (B:forall t,fragment (strict (page_writes (Name R0))) (at_body 10) (src rs) t
           <-> t = label rs).
  { intro t. rewrite (fragment_step _ _ _ _ (label0 (clear_branch (src rs)))).
    - unfold pc_after. expand_site. reflexivity.
    - unfold fetched. expand_site. rewrite P. vm_compute. reflexivity.
    - intro pc. apply label_safe.
    - intros pc u. apply label_step. expand_site. reflexivity.
    - expand_site. exact E. }
  assert (C:forall u,fragment (strict call_writes) (at_body 11) (label rs) u
           <-> u = helper rs).
  { intro u. rewrite (fragment_step _ _ _ _ (called (clear_branch (label rs)))).
    - unfold pc_after. expand_site. reflexivity.
    - unfold fetched. expand_site. rewrite P. vm_compute. reflexivity.
    - intro pc. apply call_safe; [unfold direct,user_branch;expand_site;exact D|expand_site;rewrite P;reflexivity].
    - intros pc t. apply call_step; [unfold direct,user_branch;expand_site;exact D|expand_site;rewrite P;reflexivity].
    - expand_site. exact E. }
  assert (F:fragment (strict (page_writes (Name R1))) (at_setter 0) (helper rs) last
           <-> last = at_store rs).
  { rewrite (fragment_step _ _ _ _ (page1 (clear_branch (helper rs)))).
    - unfold pc_after. expand_site. reflexivity.
    - unfold fetched. expand_site. vm_compute. reflexivity.
    - intro pc. apply page1_safe. expand_site. reflexivity.
    - intros pc u. apply page1_step. expand_site. reflexivity.
    - expand_site. exact E. }
  split.
  - intros (s&t&u&H&J&K&L). apply A in H. subst s. apply B in J. subst t.
    apply C in K. subst u. now apply F.
  - intro R. exists (src rs),(label rs),(helper rs).
    split; [apply A;reflexivity|]. split; [apply B;reflexivity|].
    split; [apply C;reflexivity|now apply F].
Qed.

Theorem site_address rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AF4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (exists last, materialize rs last) /\
  forall last, materialize rs last ->
    register_lookup _PC last = Ox"00000000001039F0" /\
    fetched last (at_setter 1) /\
    uint (register_lookup R0 last) = Image.message /\
    uint (add_vec (register_lookup R1 last) (Ox"0000000000000058")) = Image.slot /\
    register_lookup R30 last = Ox"0000000000102B00" /\
    register_lookup SP_EL0 last = register_lookup SP_EL0 rs.
Proof.
  intros D P E. split.
  - exists (at_store rs). apply (materialize_iff _ _ D P E). reflexivity.
  - intros last H. apply (materialize_iff _ _ D P E) in H. subst last.
    unfold fetched. expand_site. vm_compute. repeat split.
Qed.
Print Assumptions materialize_iff.
Print Assumptions site_address.
