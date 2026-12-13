(* Generalize a fixed residual tree to a postcondition over trees so
   that descriptors can depend on the model's choices. The proof tracks
   the complete ordered prefix of writes to architectural registers. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq SailOpening SailLegal SailReadOnly SailPrefix.
Import Defs.
Open Scope Z.

Inductive stage {A} (P:regstate -> Mon A -> Prop) : regstate -> Mon A -> list reg_name -> Prop :=
| Stop rs m : P rs m -> stage P rs m nil
| Inspect rs T (r:register T) ak k ws :
    stage P rs (k (register_lookup r rs)) ws ->
    stage P rs (Interface.Next (Interface.RegRead r ak) k) ws
| Update rs T (r:register T) ak v k ws :
    stage P (register_set r v rs) (k tt) ws ->
    stage P rs (Interface.Next (Interface.RegWrite r ak v) k) (cons (Name r) ws)
| Resolve rs ty k ws :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> stage P rs (k v) ws) ->
    stage P rs (Interface.Next (Interface.Choose ty) k) ws.

Lemma stage_bind A B rs P Q (m:Mon A) (k:A -> Mon B) ws :
  reads rs P m -> (forall a,P a -> stage Q rs (k a) ws) ->
  stage Q rs (m >>= k) ws.
Proof.
  intros H K. induction H; [now apply K|now apply Inspect|now apply Resolve].
Qed.

Lemma stage_tail A B rs (Q:regstate -> Mon B -> Prop) (m goal:Mon A) (k:A -> Mon B) :
  reaches rs goal m -> Q rs (goal >>= k) ->
  stage Q rs (m >>= k) nil.
Proof.
  intros H K. induction H; [now apply Stop|now apply Inspect|now apply Resolve].
Qed.

Lemma stage_progress A rs P (m:Mon A) ws :
  stage P rs m ws ->
  (forall state rest,P state rest -> exists s v, sexec state rest s v) ->
  exists s v, sexec rs m s v.
Proof.
  intros H K. induction H as [rs m E|rs T r ak k ws S [s [a E]]|
                          rs T r ak v k ws S [s [a E]]|rs ty k ws [v V] All IH].
  - now apply K.
  - exists s,a. now apply SRead.
  - exists s,a. now apply SWrite.
  - destruct (IH v V) as (s&a&E). exists s,a. eapply SChoose;exact E.
Qed.

Lemma stage_permitted A rs P (m:Mon A) ws suffix :
  stage P rs m ws ->
  (forall state rest,P state rest -> permitted state rest suffix) ->
  permitted rs m (List.app ws suffix).
Proof.
  intros H K. induction H.
  - now apply K.
  - now apply Get.
  - now apply Put.
  - now apply Pick.
Qed.
Print Assumptions stage_bind.
Print Assumptions stage_tail.
Print Assumptions stage_progress.
Print Assumptions stage_permitted.
