(* Structural framing laws for FKL v1. Fuel bounds tree height. *)
From Coq Require Import Lia.
Require Import Link CaptureWire.
Open Scope N_scope.

Lemma text_suffix ctor s tail :
  read_text ctor (N.of_nat (List.length s)) (s ++ tail)%list =
  Some (ctor s,tail).
Proof.
  unfold read_text. rewrite Nat2N.id, firstn_app, firstn_all, Nat.sub_diag.
  rewrite skipn_app, skipn_all, Nat.sub_diag. simpl.
  rewrite app_nil_r,Nat.eqb_refl. reflexivity.
Qed.

Lemma text_prefix ctor n xs v rest :
  read_text ctor n xs = Some (v,rest) ->
  exists s, v = ctor s /\ n = N.of_nat (List.length s) /\ xs = (s ++ rest)%list.
Proof.
  unfold read_text. destruct (Nat.eqb _ _) eqn:E;[|discriminate].
  apply Nat.eqb_eq in E. intro R. inversion R; subst.
  eexists. split;[reflexivity|]. rewrite E,N2Nat.id. split;[reflexivity|].
  symmetry. apply firstn_skipn.
Qed.

Lemma read_prefix fuel xs v rest :
  read_raw fuel xs = Some (v,rest) -> xs = emit_raw v rest.
Proof.
  revert xs v rest. induction fuel as [|k IH]; intros xs v rest; [discriminate|].
  destruct xs as [|tag xs]; [discriminate|].
  destruct tag as [|[[[p|p|]|[p|p|]|]|[[p|p|]|[p|p|]|]|]];
    cbn [read_raw]; try discriminate.
  all: try (intro R; inversion R; subst; reflexivity).
  all: try (destruct xs as [|n xs]; [discriminate|];
    intro R; apply text_prefix in R; destruct R as (s&->&->&->); reflexivity).
  all: try (destruct (read_raw k xs) as [[a r]|] eqn:A; [|discriminate];
    destruct (read_raw k r) as [[b t]|] eqn:B; [|discriminate];
    intro R; inversion R; subst; cbn [emit_raw]; rewrite (IH _ _ _ A),(IH _ _ _ B); reflexivity).
  destruct xs as [|n xs]; [discriminate|]. intro R. inversion R; subst.
  cbn [emit_raw]. destruct (Z.leb _ _) eqn:E.
  - f_equal. f_equal. lia.
  - apply Z.leb_gt in E. lia.
Qed.
Print Assumptions read_prefix.

Fixpoint fits (fuel:nat) (v:value) : Prop :=
  match fuel with
  | O => False
  | S k =>
    match v with
    | VNil | VBool _ => True
    | VSym s | VStr s => N.of_nat (List.length s) <= 255 /\ Forall (fun n => n <= 255) s
    | VNum (NInt z) => (-128 <= z <= 127)%Z
    | VCons a b => fits k a /\ fits k b
    | _ => False
    end
  end.

Theorem read_suffix fuel v tail :
  fits fuel v -> read_raw fuel (emit_raw v tail) = Some (v,tail).
Proof.
  revert v tail. induction fuel as [|k IH]; intros v tail H; [contradiction|].
  destruct v as [[z|bits]|s|b|s| |a d| | | | | | ]; cbn [fits] in H; try contradiction.
  - cbn [emit_raw]. destruct (Z.leb _ _) eqn:E.
    + cbn [read_raw]. replace (Z.of_N (Z.to_N (z+128)) - 128)%Z with z by lia. reflexivity.
    + apply Z.leb_gt in E. lia.
  - apply text_suffix.
  - destruct b;reflexivity.
  - apply text_suffix.
  - reflexivity.
  - cbn [emit_raw read_raw]. rewrite (IH a _ (proj1 H)),(IH d _ (proj2 H)). reflexivity.
Qed.


Theorem unique_frame fuel xs ys v :
  read_raw fuel xs = Some (v,[]) ->
  read_raw fuel ys = Some (v,[]) -> xs = ys.
Proof. intros A B. rewrite (read_prefix _ _ _ _ A),(read_prefix _ _ _ _ B). reflexivity. Qed.
Print Assumptions read_suffix.
Print Assumptions unique_frame.

Theorem canonical_capture payload v :
  decode_capture (header ++ payload)%list = Some v ->
  payload = emit_raw v [].
Proof.
  unfold decode_capture. destruct (forallb _ _); [|discriminate].
  change (match read_raw 512%nat payload with
          | Some (w,[]) => Some w | _ => None end = Some v -> payload = emit_raw v []).
  destruct (read_raw 512%nat payload) as [[w [|b tail]]|] eqn:R; try discriminate.
  intro E. inversion E; subst. exact (read_prefix _ _ _ _ R).
Qed.

Theorem reject_suffix v tail :
  fits 512%nat v -> tail <> [] ->
  decode_capture (header ++ emit_raw v tail)%list = None.
Proof.
  intros F T. unfold decode_capture. destruct (forallb _ _);[|reflexivity].
  change (match read_raw 512%nat (emit_raw v tail) with
          | Some (w,[]) => Some w | _ => None end = None).
  rewrite (read_suffix _ _ _ F). destruct tail;congruence.
Qed.
Print Assumptions canonical_capture.
Print Assumptions reject_suffix.

Require Import Raw.
(* A well-framed packet can encode a different program. *)
Lemma wrong_store other :
  decode_capture (header ++ emit_raw other [])%list = Some other ->
  other <> bundle ->
  accept_store (header ++ emit_raw other [])%list = false.
Proof.
  intros R D. destruct (accept_store _) eqn:A;[|reflexivity].
  apply exact_packet in A. rewrite A,roundtrip_store in R. congruence.
Qed.

Definition swap_driver :=
  VCons (values raw_base) (values (extra1 :: extra0 :: List.skipn 2 raw_extra)).
Definition rename_driver :=
  match extra0 with
  | VCons tag (VCons fn (VCons (VCons _ args) body)) =>
    VCons tag (VCons fn (VCons (VCons (VSym (t "changed")) args) body))
  | _ => VNil
  end.
Definition changed_binder :=
  VCons (values raw_base) (values (rename_driver :: List.skipn 1 raw_extra)).

Example reordered_rejected :
  accept_store (header ++ emit_raw swap_driver [])%list = false.
Proof.
  apply wrong_store; [vm_compute;reflexivity|].
  intro E. apply (f_equal (fun v => match v with
    | VCons _ (VCons (VCons _ (VCons name _)) _) => name | _ => VNil end)) in E.
  vm_compute in E. discriminate.
Qed.
Example binder_rejected :
  accept_store (header ++ emit_raw changed_binder [])%list = false.
Proof.
  apply wrong_store; [vm_compute;reflexivity|].
  intro E. apply (f_equal (fun v => match v with
    | VCons _ (VCons (VCons _ (VCons _ (VCons (VCons arg _) _))) _) => arg
    | _ => VNil end)) in E.
  vm_compute in E. discriminate.
Qed.
Print Assumptions reordered_rejected.
Print Assumptions binder_rejected.
