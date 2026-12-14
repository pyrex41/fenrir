(* Local register slice for the linked quiet setter. The caller must
   establish entry after option matching. Instruction fetch uses the
   immutable loaded image, as in Exit. *)
Require Import Link Call Loaded FrameBytes QuietMemory.
Open Scope Z_scope.

Record setup_state := Setup {
  cursor : Z; arg : Z; base_reg : Z; link_reg : Z; contents : memory
}.

Definition setup_word (w:Z) (s:setup_state) :=
  let '(Setup p a b r m) := s in
  let q := p + 4 in
  if Z.land w 0xffe0001f =? 0x52800000 then
    Some (Setup q (field w 32 65536) b r m)
  else if Z.land w 0xffc003ff =? 0xb9000020 then
    let addr := b + 4 * field w 1024 4096 in
    match read_at 6 addr 4 with
    | None => None
    | Some _ => Some (Setup q a b r (store 4 m addr (a mod 2^32)))
    end
  else match decode p w with
  | Call target => Some (Setup target a b q m)
  | Page1 addr => Some (Setup q a addr r m)
  | ReturnLR => Some (Setup r a b r m)
  | _ => None
  end.

Fixpoint setup_run (fuel:nat) (s:setup_state) :=
  match fuel with
  | O => Some s
  | S k =>
    match read_at 5 (cursor s) 4 with
    | Some w => match setup_word w s with
                | Some next => setup_run k next
                | None => None end
    | None => None end
  end.

Definition option_start a b r m := Setup 0x101ea8 a b r m.
Definition option_return m := Setup 0x101eb0 0 0x107000 0x101eb0 m.

Theorem linked_setter a b r m :
  setup_run 5 (option_start a b r m) = Some (option_return (set_level m 0)).
Proof. vm_compute. reflexivity. Qed.
Print Assumptions linked_setter.

Lemma other_level b r m :
  setup_run 4 (Setup 0x101eac 2 b r m) =
  Some (Setup 0x101eb0 2 0x107000 0x101eb0 (set_level m 2)).
Proof. vm_compute. reflexivity. Qed.
Print Assumptions other_level.

Lemma skipped_move_rejected b r m :
  setup_run 4 (Setup 0x101eac 2 b r m) <> Some (option_return (set_level m 0)).
Proof. rewrite other_level. discriminate. Qed.
Print Assumptions skipped_move_rejected.

Lemma wrong_source_register m :
  setup_word 0xb9000021 (Setup 0x101d84 0 0x107000 0x101eb0 m) = None.
Proof. vm_compute. reflexivity. Qed.
Print Assumptions wrong_source_register.

Lemma skipped_move_level b r m s :
  setup_run 4 (Setup 0x101eac 2 b r m) = Some s ->
  log_level (contents s) = 2.
Proof.
  rewrite other_level. intro H. inversion H;subst.
  unfold log_level. cbn [contents]. apply readback.
  change (0 <= 2 < 4294967296). lia.
Qed.
Print Assumptions skipped_move_level.

Lemma setter_frame a b r m s q :
  setup_run 5 (option_start a b r m) = Some s ->
  q < log_cell \/ log_cell + 4 <= q -> contents s q = m q.
Proof.
  rewrite linked_setter. intros H Outside. inversion H;subst.
  apply unchanged. exact Outside.
Qed.
Print Assumptions setter_frame.
