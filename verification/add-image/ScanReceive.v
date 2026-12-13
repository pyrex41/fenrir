(* One-byte read for the source-location loop. Retain the model's
   external read error continuation as well as ordinary replies. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Require Import SailReadOnly SailPrefix SailStage SailSingle SailPosted SailTranslate.
Import Defs.
Open Scope Z.

Require Import SailReceive.

Definition fetch_octet a d : M (mword 8) :=
  PhysMemRead a 1 d None >>= fun '(s,v) =>
  (if IsFault__2 s then HandleExternalReadAbort s a 1 d else returnM tt) >>
  returnM v.

Inductive octet_request a d : Mon (mword 8) -> Prop :=
| AskOctet (r:Interface.ReadReq.t 1%N) k :
    Interface.ReadReq.pa r = physical a ->
    Interface.ReadReq.va r = Some (AddressDescriptor_vaddress a) ->
    Interface.ReadReq.access_kind r = AccessDescriptor_to_Access_kind d ->
    Interface.ReadReq.translation r = None ->
    Interface.ReadReq.tag r = false ->
    (forall (v:mword 8) b, k (inl (v,b)) = returnM v) ->
    (forall e, IsFault__2 (CreatePhysMemRetStatus e) = true ->
       k (inr e) = (HandleExternalReadAbort (CreatePhysMemRetStatus e) a 1 d >> returnM (zeros 8))) ->
    octet_request a d (Interface.Next (Interface.MemRead 1%N r) k).

Lemma octet_event a d : data_ram a -> octet_request a d (fetch_octet a d).
Proof.
  intros (A&B). unfold fetch_octet,PhysMemRead. cbv zeta. unfold ordinary_ram,physical in A.
  unfold physical in B. rewrite B,A. apply AskOctet;try reflexivity.
  intros e E. change (((if IsFault__2 (CreatePhysMemRetStatus e) then
    HandleExternalReadAbort (CreatePhysMemRetStatus e) a 1 d else returnM tt) >>
    returnM (zeros 8)) = (HandleExternalReadAbort (CreatePhysMemRetStatus e) a 1 d >> returnM (zeros 8))). rewrite E. reflexivity.
Qed.

Definition octet_raw p d := AArch64_MemSingle_read__1 p 1 d true false.
Inductive translates_octet p d : Mon (mword 8) -> Prop :=
| TranslateOctet k :
    (forall a rs, quiet rs -> IsFault a = false ->
       reaches rs (fetch_octet a d) (k a)) ->
    translates_octet p d (AArch64_TranslateAddress p d true 1 >>= k).

Lemma undef_octet rs : reads rs (fun _ => True) (undefined_bitvector 8).
Proof. read_tree. exact I. Qed.
Print Assumptions undef_octet.
Lemma octet_translation rs p d :
  plain rs -> IsAligned__1 p 1 = true ->
  stage (fun t m => t = rs /\ translates_octet p d m) rs (octet_raw p d) nil.
Proof.
  intros (L&M) A. unfold octet_raw,AArch64_MemSingle_read__1.
  eapply stage_bind with (P:=fun _ => True); [apply Returns;exact I|]. intros ? _.
  eapply stage_bind; [apply undef_octet|]. intros ? _.
  apply Inspect. rewrite L. cbv iota beta zeta. rewrite A.
  apply Inspect. rewrite M.
  apply Stop. split; [reflexivity|]. apply TranslateOctet.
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
Print Assumptions octet_event.
Print Assumptions octet_translation.
