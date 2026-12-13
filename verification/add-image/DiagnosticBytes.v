(* The wrapper traverses bytes in post-reporter RAM. The zero terminator
   is read but excluded from the second write. *)
Require Import Link Image Loaded Application FrameBytes.
Open Scope Z_scope.

Definition image_ram : memory := fun q =>
  match load_byte loads q with Some (_,b) => b | None => 0 end.
Definition agrees m p n := forall q, p <= q < p + Z.of_nat n -> m q = image_ram q.
Definition strings (m:memory) :=
  agrees m (app+196) 15 /\ agrees m message (List.length site_bytes).

Lemma initial_strings : strings image_ram.
Proof. split; intros q _; reflexivity. Qed.

Lemma preserve_strings l x y m out :
  valid l x y -> strings m ->
  (forall q, (q < spill l \/ spill l + 16 <= q) ->
    (q < slot \/ slot + 8 <= q) -> out q = m q) -> strings out.
Proof.
  intros (_&_&_&_&Stack&_) (A&B) U.
  unfold spill,slot in U.
  split; intros q Q; [rewrite U;[apply A; exact Q| |]|rewrite U;[apply B; exact Q| |]].
  all: left; unfold message,app,site_bytes in Q; cbn [List.length] in Q; lia.
Qed.

Fixpoint bytes (m:memory) p n : list Z :=
  match n with O => [] | S k => m p :: bytes m (p+1) k end.
Fixpoint count_to_zero (m:memory) p fuel : option nat :=
  match fuel with
  | O => None
  | S k => if m p =? 0 then Some O else option_map S (count_to_zero m (p+1) k)
  end.

Lemma bytes_agree n m p :
  agrees m p n -> bytes m p n = bytes image_ram p n.
Proof.
  revert p. induction n; intros p H; [reflexivity|].
  unfold agrees in H. rewrite Nat2Z.inj_succ in H.
  cbn [bytes]. rewrite (H p ltac:(lia)). f_equal. apply IHn.
  intros q Q. apply H. lia.
Qed.

Lemma count_exact bs m p fuel :
  (List.length bs < fuel)%nat -> Forall (fun b => b <> 0) bs ->
  bytes m p (S (List.length bs)) = (bs ++ [0])%list ->
  count_to_zero m p fuel = Some (List.length bs) /\
  bytes m p (List.length bs) = bs.
Proof.
  revert p fuel. induction bs as [|b bs IH]; intros p [|k] L N E;
    cbn [List.length] in L; try lia.
  - cbn [bytes] in E. injection E as Z. cbn [count_to_zero]. rewrite Z. now split.
  - inversion N as [|? ? Nz Ns];subst.
    change (m p :: bytes m (p+1) (S (List.length bs)) = b :: (bs ++ [0])%list) in E.
    injection E as Head Rest.
    destruct (IH (p+1) k ltac:(lia) Ns Rest) as (Count&Body).
    cbn [count_to_zero List.length bytes]. rewrite Head, (proj2 (Z.eqb_neq _ _) Nz), Count, Body.
    now split.
Qed.

Lemma diagnostic_buffers m : strings m ->
  bytes m (app+196) 15 = prefix /\
  count_to_zero m message 128 = Some (List.length site) /\
  bytes m message (List.length site) = site.
Proof.
  intros (A&B). split.
  - rewrite (bytes_agree _ _ _ A). vm_compute. reflexivity.
  - apply count_exact.
    + vm_compute. repeat constructor.
    + vm_compute. repeat constructor;discriminate.
    + change (bytes m message (List.length site_bytes) = (site ++ [0])%list).
      rewrite (bytes_agree _ _ _ B), (proj2 scan_site). vm_compute. reflexivity.
Qed.

(* A successful wrapper summary uses the cell after the reporter writes.
   Keep both host results in the existing full-write contract. *)
Definition ram_report (write:host) l m pc flag :=
  if ((pc =? caller) && negb (flag =? 0))%bool then
    let ptr := load 8 m slot in
    match count_to_zero m ptr 128 with
    | Some n => finish write l 1 ptr [bytes m (adr 35) 15; bytes m ptr n]
    | None => None
    end
  else None.

Theorem ram_report_exact write l m :
  full_write write -> strings m -> load 8 m slot = message ->
  ram_report write l m caller 1 = Some (resume l,stack l,1,[prefix;site],message).
Proof.
  intros W S Ptr. destruct (diagnostic_buffers m S) as (A&B&C).
  unfold ram_report. rewrite Z.eqb_refl,Ptr,B.
  replace (adr 35) with (app+196) by reflexivity. rewrite A,C.
  unfold finish. cbn [delivered].
  rewrite (W prefix), (W site), !Z.eqb_refl; [reflexivity|cbv;lia|cbv;lia].
Qed.
Print Assumptions initial_strings.
Print Assumptions preserve_strings.
Print Assumptions count_exact.
Print Assumptions diagnostic_buffers.
Print Assumptions ram_report_exact.
