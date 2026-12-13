(* Physical data event for the checked-add reload. Keep both the
   ordinary reply and the model's external read error continuation. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Require Import SailReadOnly SailPrefix SailStage SailSingle SailPosted SailTranslate.
Import Defs.
Open Scope Z.

Definition data_ram a :=
  ordinary_ram a /\
  eq_vec (subrange_vec_dec (physical a) (Z.sub (length_mword (physical a)) 1) 16)
    (ZeroExtend1 (Z.add (Z.sub (Z.sub 56 1) 16) 1) GIC_BASE) = false.

Definition fetch_word a d : M (mword 64) :=
  PhysMemRead a 8 d None >>= fun '(s,v) =>
  (if IsFault__2 s then HandleExternalReadAbort s a 8 d else returnM tt) >>
  returnM v.

Inductive requested a d : Mon (mword 64) -> Prop :=
| Ask (r:Interface.ReadReq.t 8%N) k :
    Interface.ReadReq.pa r = physical a ->
    Interface.ReadReq.va r = Some (AddressDescriptor_vaddress a) ->
    Interface.ReadReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.ReadReq.translation r = None ->
    Interface.ReadReq.tag r = false ->
    (forall (v:mword 64) b, k (inl (v,b)) = returnM v) ->
    (forall e, IsFault__2 (CreatePhysMemRetStatus e) = true ->
       k (inr e) = (HandleExternalReadAbort (CreatePhysMemRetStatus e) a 8 d >> returnM (zeros 64))) ->
    requested a d (Interface.Next (Interface.MemRead 8%N r) k).

Lemma read_event a d : data_ram a -> requested a d (fetch_word a d).
Proof.
  intros (A&B). unfold fetch_word,PhysMemRead. cbv zeta. unfold ordinary_ram,physical in A.
  unfold physical in B. rewrite B,A. apply Ask;try reflexivity.
  intros e E. change (((if IsFault__2 (CreatePhysMemRetStatus e) then
    HandleExternalReadAbort (CreatePhysMemRetStatus e) a 8 d else returnM tt) >>
    returnM (zeros 64)) = (HandleExternalReadAbort (CreatePhysMemRetStatus e) a 8 d >> returnM (zeros 64))). rewrite E. reflexivity.
Qed.

Definition fetch_raw p d := AArch64_MemSingle_read__1 p 8 d true false.
Inductive translates_read p d : Mon (mword 64) -> Prop :=
| TranslateRead k :
    (forall a rs, quiet rs -> IsFault a = false ->
       reaches rs (fetch_word a d) (k a)) ->
    translates_read p d (AArch64_TranslateAddress p d true 8 >>= k).

Lemma read_translation rs p d :
  plain rs -> IsAligned__1 p 8 = true ->
  stage (fun t m => t = rs /\ translates_read p d m) rs (fetch_raw p d) nil.
Proof.
  intros (L&M) A. unfold fetch_raw,AArch64_MemSingle_read__1.
  eapply stage_bind with (P:=fun _ => True); [apply Returns;exact I|]. intros ? _.
  eapply stage_bind; [apply undef_word|]. intros ? _.
  apply Inspect. rewrite L. cbv iota beta zeta. rewrite A.
  apply Inspect. rewrite M.
  apply Stop. split; [reflexivity|]. apply TranslateRead.
  intros addr t (T&Tag&S) F.
  rewrite F. apply Consult. rewrite T. apply Consult. rewrite Tag.
  apply Consult. rewrite S.
  eapply reaches_bind; [apply undef_flag|]. intros ? _.
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; [|match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c end].
  all: eapply reaches_bind with (P:=fun b => b = true); [apply Returns;reflexivity|]; intros ? ->.
  all: eapply reaches_bind; [apply any_status|]; intros ? _; apply Here.
Qed.
Print Assumptions read_event.
Print Assumptions read_translation.
