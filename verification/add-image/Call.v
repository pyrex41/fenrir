(* Exact application call, including the location reporter. The frame below
   the incoming SP and the global pointer cell are disjoint logical slots.
   A local model pending refinement against architectural memory. *)
Require Import Link TextIO CheckedAdd AddFlag Image.
Open Scope Z_scope.

Inductive op :=
| Snap | Adds | Bvc (target:Z) | Restore | Status (n:Z) | Jump (target:Z)
| ReturnLR | Push | Page0 (addr:Z) | Plus0 (disp:Z) | Call (target:Z)
| Pop | Page1 (addr:Z) | Store (disp:Z) | Illegal.

Definition signed (m v : Z) := if v <? m/2 then v else v-m.
Definition field w scale m := w / scale mod m.
Definition page p w :=
  p - (p mod 4096) + 4096 * signed (2^21)
    (field w (2^29) 4 + 4 * field w 32 (2^19)).

(* Only encodings with the register fields used by this profile. *)
Definition decode p w :=
  if w =? 0x910003e9 then Snap else
  if w =? 0xab000020 then Adds else
  if Z.land w 0xff00001f =? 0x54000007
    then Bvc (p + 4 * signed (2^19) (field w 32 (2^19))) else
  if w =? 0x9100013f then Restore else
  if Z.land w 0xffe0001f =? 0xd2800001 then Status (field w 32 65536) else
  if w / 2^26 =? 5 then Jump (p + 4 * signed (2^26) (w mod 2^26)) else
  if w =? 0xd65f03c0 then ReturnLR else
  if w =? 0xa9bf7be1 then Push else
  if Z.land w 0x9f00001f =? 0x90000000 then Page0 (page p w) else
  if Z.land w 0xffc003ff =? 0x91000000 then Plus0 (field w 1024 4096) else
  if w / 2^26 =? 37 then Call (p + 4 * signed (2^26) (w mod 2^26)) else
  if w =? 0xa8c17be1 then Pop else
  if Z.land w 0x9f00001f =? 0x90000001 then Page1 (page p w) else
  if Z.land w 0xffc003ff =? 0xf9000020 then Store (8 * field w 1024 4096)
  else Illegal.

Fixpoint fetch (p start:Z) (code:list Z) :=
  match code with
  | [] => Illegal
  | w::rest => if p =? start then decode p w else fetch p (start+4) rest
  end.
Definition instruction p :=
  match fetch p entry body with
  | Illegal => fetch p setter helper
  | i => i
  end.

Record cpu := CPU {
  pc: Z; x0: Z; x1: Z; lr: Z; vflag: bool;
  (* stack offsets relative to caller SP *)
  sp: Z; x9: Z; saved: option (Z*Z); location: Z
}.

Definition step (i : op) (s : cpu) : option cpu :=
  let '(CPU p a b r v d h f l) := s in
  let q := p+4 in
  match i with
  | Snap => Some (CPU q a b r v d d f l)
  | Adds => Some (CPU q (low_signed (b+a)) b r (overflow_bit b a) d h f l)
  | Bvc t => Some (CPU (if v then q else t) a b r v d h f l)
  | Restore => Some (CPU q a b r v h h f l)
  | Status n => Some (CPU q a n r v d h f l)
  | Jump t => Some (CPU t a b r v d h f l)
  | ReturnLR => Some (CPU r a b r v d h f l)
  | Push => if d =? 0 then Some (CPU q a b r v (-16) h (Some (b,r)) l) else None
  | Page0 x => Some (CPU q x b r v d h f l)
  | Plus0 k => Some (CPU q (a+k) b r v d h f l)
  | Call t => Some (CPU t a b q v d h f l)
  | Pop => match f with
           | Some (u,j) => if d =? -16 then Some (CPU q a u j v 0 h f l) else None
           | None => None end
  | Page1 x => Some (CPU q a x r v d h f l)
  | Store k => if b+k =? slot then Some (CPU q a b r v d h f a) else None
  | Illegal => None
  end.

(* No witness may select an instruction, skip a transfer, or stop early. *)
Fixpoint replay (path:list Z) (s:cpu) : option cpu :=
  match path with
  | [] => if pc s =? caller then Some s else None
  | p::ps =>
    if p =? pc s then
      match step (instruction p) s with
      | Some t => replay ps t
      | None => None end
    else None
  end.

Definition start x y flags scratch old :=
  CPU entry y x caller flags 0 scratch None old.
Definition good sum old := CPU caller sum 0 caller false 0 0 None old.
Definition failed := CPU caller message 1 caller true 0 0 (Some (1,caller)) message.

Theorem return_paths x y flags scratch old :
  replay (if overflow_bit x y then trap_path else ok_path) (start x y flags scratch old) =
  Some (if overflow_bit x y then failed else good (low_signed (x+y)) old).
Proof.
  destruct (overflow_bit x y) eqn:E.
  - change (replay (List.skipn 2 trap_path)
      (CPU (entry+8) (low_signed (x+y)) x caller (overflow_bit x y) 0 0 None old) = Some failed).
    rewrite E. reflexivity.
  - change (replay (List.skipn 2 ok_path)
      (CPU (entry+8) (low_signed (x+y)) x caller (overflow_bit x y) 0 0 None old) = Some (good (low_signed (x+y)) old)).
    rewrite E. reflexivity.
Qed.

Theorem linked_call P W respond tick (w:W) a b x y flags scratch old :
  stack_limit P = None -> represents a x -> represents b y ->
  exists n v path final, krun P W respond tick n
    (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
    VDone [] (Normal v) /\
    replay path (start x y flags scratch old) = Some final /\
    pc final = caller /\ lr final = caller /\ sp final = 0 /\
    ((~ I64 (x+y) /\ v = overflow /\ final = failed) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\ v = success str) /\
      final = good (x+y) old)).
Proof.
  intros S X Y. destruct (checked_word_run P W respond tick w a b x y S X Y)
    as [n [v [Run Result]]].
  pose proof (return_paths x y flags scratch old) as Paths.
  destruct (flag_correct x y (proj1 X) (proj1 Y)) as [Flag Sum].
  exists n,v. destruct (overflow_bit x y) eqn:E.
  - exists trap_path, failed. split; [exact Run|]. split; [exact Paths|].
    split; [reflexivity|]. split; [reflexivity|]. split; [reflexivity|].
    left. repeat split; auto. apply Flag. reflexivity.
  - rewrite (Sum eq_refl) in Result, Paths.
    exists ok_path, (good (x+y) old). split; [exact Run|]. split; [exact Paths|].
    split; [reflexivity|]. split; [reflexivity|]. split; [reflexivity|].
    right. destruct Result as [str [Rep R]]. split; [exact (proj1 Rep)|].
    split; [now exists str|reflexivity].
Qed.
Print Assumptions return_paths.
Print Assumptions linked_call.

(* Independent execution does not take THORN's addresses as input. *)
Fixpoint execute (fuel:nat) (s:cpu) :=
  if pc s =? caller then Some s else
  match fuel with
  | O => None
  | S n => match step (instruction (pc s)) s with
           | Some t => execute n t
           | None => None end
  end.

Lemma replay_sound path s t :
  replay path s = Some t ->
  Forall (fun p => p <> caller) path ->
  execute (List.length path) s = Some t.
Proof.
  revert s. induction path as [|p path IH]; intros s H L.
  - exact H.
  - inversion L as [|? ? D T]; subst. cbn [replay] in H.
    destruct (p =? pc s) eqn:E; [|discriminate].
    apply Z.eqb_eq in E. subst p. cbn [List.length execute].
    apply Z.eqb_neq in D. rewrite D.
    destruct (step _ _) eqn:A; [now apply IH|discriminate].
Qed.

Lemma numeral n : 0 <= n -> exists ds, stripped ds /\ magnitude ds = n.
Proof.
  pattern n. apply (well_founded_induction (Z.lt_wf 0)). clear n. intros n H0 H.
  destruct (Z.eq_dec n 0) as [->|NZ].
  - exists []. repeat split; constructor.
  - assert (R := Z.mod_pos_bound n 10 ltac:(lia)).
    assert (E := Z.div_mod n 10 ltac:(lia)).
    assert (N : 0 <= n / 10) by (apply Z.div_pos;lia).
    destruct (H0 (n/10) ltac:(lia) N) as [ds [[D L] M]].
    exists ((n mod 10)::ds). split; [split|].
    + constructor; [lia|exact D].
    + cbn [rev]. destruct (rev ds) eqn:Rev; [|exact L].
      apply (f_equal (@rev Z)) in Rev. rewrite rev_involutive in Rev.
      subst ds. cbn [rev magnitude] in M. change (0 < n mod 10). lia.
    + cbn [magnitude]. lia.
Qed.

Theorem text_total z : I64 z -> exists a, represents a z.
Proof.
  intros H. destruct (numeral (Z.abs z) (Z.abs_nonneg z)) as [ds [D E]].
  destruct (Z_lt_ge_dec z 0).
  - exists (spelling (-1) ds). split; [exact H|]. exists (-1), ds.
    split; [split; [exact D|right; split; [reflexivity|lia]]|]. split; [lia|reflexivity].
  - exists (spelling 1 ds). split; [exact H|]. exists 1, ds.
    split; [split; [exact D|now left]|]. split; [lia|reflexivity].
Qed.

Theorem for_every_pair P W respond tick (w:W) x y flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  exists a b n v k final, represents a x /\ represents b y /\
    krun P W respond tick n
      (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
      VDone [] (Normal v) /\
    (k <= 15)%nat /\ execute k (start x y flags scratch old) = Some final /\
    ((~ I64 (x+y) /\ v = overflow /\ final = failed) \/
     (I64 (x+y) /\ (exists str, represents str (x+y) /\ v = success str) /\
      final = good (x+y) old)).
Proof.
  intros S X Y. destruct (text_total _ X) as [a A]. destruct (text_total _ Y) as [b B].
  destruct (checked_word_run P W respond tick w a b x y S A B) as [n [v [Run Result]]].
  pose proof (return_paths x y flags scratch old) as Paths.
  destruct (flag_correct x y X Y) as [Flag Sum].
  exists a,b,n,v. destruct (overflow_bit x y) eqn:E.
  - exists (List.length trap_path), failed.
    split; [exact A|]. split; [exact B|]. split; [exact Run|].
    split; [reflexivity|]. split.
    + apply replay_sound; [exact Paths|]. repeat constructor; discriminate.
    + left. split; [now apply Flag|auto].
  - rewrite (Sum eq_refl) in Result, Paths.
    exists (List.length ok_path), (good (x+y) old).
    split; [exact A|]. split; [exact B|]. split; [exact Run|].
    split; [cbv;lia|]. split.
    + apply replay_sound; [exact Paths|]. repeat constructor; discriminate.
    + right. destruct Result as [str [Rep R]]. split; [exact (proj1 Rep)|].
      split; [now exists str|reflexivity].
Qed.
Print Assumptions for_every_pair.

Fixpoint octets (s:string) : list Z :=
  match s with
  | EmptyString => [10; 0]
  | String c t => Z.of_nat (Ascii.nat_of_ascii c) :: octets t
  end.

Theorem reported_site :
  message = entry + 4 * Z.of_nat (List.length body) /\
  site_bytes = octets "trap at: verification/add-image/pair.fen:3:10"%string.
Proof. split; reflexivity. Qed.
Print Assumptions reported_site.
