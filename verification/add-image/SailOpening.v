Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailDecode SailCall SailArithmetic SailTarget SailNext SailSafety SailControls SailRetry SailHandler SailCycle SailGuarded SailWitness.
Require AddFlag.
Import Defs.
Open Scope Z.

(* Separate policy for MOV X9,SP. Its only writes must be SEE, then R9. *)
Inductive reg_name : Type := Name : forall {T:Type}, register T -> reg_name.
Inductive exact_writes {A} : regstate -> Mon A -> list reg_name -> Prop :=
| Finished rs a : exact_writes rs (Interface.Ret a) nil
| Read rs T (r:register T) ak k ws :
    exact_writes rs (k (register_lookup r rs)) ws ->
    exact_writes rs (Interface.Next (Interface.RegRead r ak) k) ws
| Write rs T (r:register T) ak v k ws :
    exact_writes (register_set r v rs) (k tt) ws ->
    exact_writes rs (Interface.Next (Interface.RegWrite r ak v) k) (cons (Name r) ws)
| AnyChoice rs ty k ws :
    (forall v:choose_type ty, exact_writes rs (k v) ws) ->
    exact_writes rs (Interface.Next (Interface.Choose ty) k) ws.

Ltac check_write :=
  sx_cbn; sx_rw; sx_cbn;
  match goal with
  | |- exact_writes ?rs ?m ?ws =>
      let m' := eval hnf in m in change (exact_writes rs m' ws);
      first [ apply Finished | apply Read | apply Write | apply AnyChoice; intro ]
  end.

Lemma snap_safe pc rs :
  eq_vec (ProcState_SP (register_lookup PSTATE rs)) ('b"0") = true ->
  exact_writes (reset rs) (__DecodeA64 pc (at_body 0)) (cons (Name SEE) (cons (Name R9) nil)).
Proof.
  intro SP. rewrite snap. unfold addi,reset. repeat check_write.
Qed.

Definition start x y sp :=
  register_set SP_EL0 sp
  (register_set _PC (Ox"0000000000102AD0")
  (register_set _EDSCR (Ox"00000001") (inputs x y))).

Lemma running_start x y sp : live (start x y sp).
Proof. unfold live,start,inputs. simplify_regs. vm_compute. reflexivity. Qed.
Lemma sp_user x y sp :
  eq_vec (ProcState_SP (register_lookup PSTATE (start x y sp))) ('b"0") = true.
Proof. unfold start,inputs. simplify_regs. reflexivity. Qed.

Definition first rs s :=
  exact_writes (reset rs) (__DecodeA64 Image.entry (at_body 0))
    (cons (Name SEE) (cons (Name R9) nil)) /\
  exists t, sexec (reset rs) (__DecodeA64 Image.entry (at_body 0)) t tt /\ increment t s.

Definition next rs := pc_next (snapped (reset rs)).
Lemma first_step x y sp s : first (start x y sp) s <-> s = next (start x y sp).
Proof.
  pose (rs := start x y sp).
  assert (G:Z.ltb (register_lookup SEE (reset rs)) 18 = true)
    by (unfold reset;simplify_regs;reflexivity).
  assert (S:eq_vec (ProcState_SP (register_lookup PSTATE (reset rs))) ('b"0") = true)
    by (unfold reset;simplify_regs;apply sp_user).
  assert (E:register_lookup __ThisInstrEnc (snapped (reset rs)) = __A64)
    by (unfold snapped,reset,rs,start,inputs;simplify_regs;reflexivity).
  assert (B:pc_after (snapped (reset rs)) = next rs).
  { unfold pc_after,next,snapped,reset,rs,start,inputs. simplify_regs. reflexivity. }
  split.
  - intros (_&t&H&I). apply (snap_model _ _ _ _ G S) in H.
    destruct H as [-> _]. apply (move_pc _ _ E) in I. now rewrite I,B.
  - intro H. split; [apply snap_safe,sp_user|]. exists (snapped (reset rs)).
    split; [apply (snap_model _ _ _ _ G S);auto|]. apply (move_pc _ _ E).
    rewrite B. exact H.
Qed.

Definition opening rs last := exists s, first rs s /\ pair s last.
Theorem opening_iff x y sp last :
  opening (start x y sp) last <->
  last = after_dir (reset (next (start x y sp))).
Proof.
  assert (A:forall z, opening (start x y sp) z <-> pair (next (start x y sp)) z).
  { intro z. split.
    - intros (s&H&P). apply first_step in H. now subst s.
    - intro P. exists (next (start x y sp)). split; [apply first_step;reflexivity|exact P]. }
  rewrite A. apply guarded_pair.
  - unfold live,next,pc_next,snapped,reset. simplify_regs. apply running_start.
  - unfold user_branch,next,pc_next,snapped,reset,start,inputs. simplify_regs. exact core_el0.
  - unfold next,pc_next,snapped,reset,start. simplify_regs. reflexivity.
  - unfold next,pc_next,snapped,reset,start,inputs. simplify_regs. reflexivity.
  - unfold next,pc_next,snapped,reset,start,inputs. simplify_regs. reflexivity.
Qed.

Lemma successor rs :
  register_lookup _PC rs = Ox"0000000000102AD4" ->
  let last := after_dir rs in
  register_lookup SP_EL0 last = register_lookup SP_EL0 rs /\
  register_lookup R9 last = register_lookup R9 rs /\
  register_lookup R1 last = register_lookup R1 rs /\
  sint (register_lookup R0 last) = AddFlag.low_signed
    (sint (register_lookup R1 rs) + sint (register_lookup R0 rs)) /\
  register_lookup _PC last =
    (if ov rs then Ox"0000000000102ADC" else Ox"0000000000102AE8").
Proof.
  intro P. cbv zeta. unfold after_dir. destruct (ov rs);
    unfold taken,before_dir,pc_next,final_regs; simplify_regs; rewrite ?P.
  all: split; [reflexivity|split; [reflexivity|split; [reflexivity|split; [apply signed_sum|reflexivity]]]].
Qed.

Theorem opening_result x y sp :
  (exists last, opening (start x y sp) last) /\
  forall last, opening (start x y sp) last ->
    register_lookup SP_EL0 last = sp /\ register_lookup R9 last = sp /\
    register_lookup R1 last = x /\
    sint (register_lookup R0 last) = AddFlag.low_signed (sint x+sint y) /\
    register_lookup _PC last =
      (if AddFlag.overflow_bit (sint x) (sint y)
       then Ox"0000000000102ADC" else Ox"0000000000102AE8").
Proof.
  split; [eexists;apply opening_iff;reflexivity|].
  intros last H. apply opening_iff in H. subst last.
  assert (P:register_lookup _PC (reset (next (start x y sp))) = Ox"0000000000102AD4").
  { unfold next,pc_next,snapped,reset,start. simplify_regs. reflexivity. }
  pose proof (successor _ P) as S. cbv zeta in S.
  unfold ov,next,pc_next,snapped,reset,start,inputs in S. repeat first [rewrite register_lookup_set in S | rewrite irrelevant_register_set in S by reflexivity].
  exact S.
Qed.
Print Assumptions snap_safe.
Print Assumptions first_step.
Print Assumptions opening_iff.
Print Assumptions opening_result.
