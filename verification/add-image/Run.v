(* Cut the actual Búri evaluator only at a pending named call. A handoff
   must retain the argument values, continuation and current store. *)
Require Import Link CheckedAdd.
Section Driver.
Variable P : profile.
Local Transparent linked.
Definition unlimited := Profile (inexact_op P) (inexact_cmp P) (int_div_inexact P)
  (float_text P) (str_other P) (sys_message P) (absvector_fill P)
  (time_value P) None (heap_limit P).
Definition first a b := Cfg (Ret (VPartial (t "dm.run") []))
  [KApply [initial a b;values [VSym (t "replies")];int 128]] linked.

Definition cut (c:config) :=
  match ctl c,kont c with
  | Ret v, KCallArgs f done [] _::k => text_eqb f arithmetic_name
  | _,_ => false end.

Fixpoint walk n (c:config) :=
  match n with
  | O => c
  | S k => if cut c then c else
      match next unlimited c with MTau d => walk k d | _ => c end
  end.

Definition steps := (500*500)%nat.
Definition paused a b := walk steps (first a b).
Definition handoff c :=
  match ctl c,kont c with
  | Ret v,KCallArgs f done [] _ :: k => Some (f,rev (v::done),mem c)
  | _,_ => None end.
Theorem arrival a b :
  handoff (paused a b) = Some (arithmetic_name, parameters a b, linked).
Proof. vm_compute. reflexivity. Qed.

Definition resume_at c result :=
  Cfg (Ret result) (tl (kont c)) (mem c).

Lemma walk_back n c Phi :
  term unlimited Phi [] (walk n c) -> term unlimited Phi [] c.
Proof.
  revert c. induction n as [|n IH]; intro c; [auto|].
  cbn [walk]. destruct (cut c); [auto|].
  destruct (next unlimited c) eqn:E; try (intros T;exact T).
  intro T. eapply term_tau; [exact E|]. now apply IH.
Qed.

Lemma resume_call c f xs v Phi :
  handoff c = Some (f,xs,linked) ->
  invokes unlimited linked f xs v ->
  term unlimited Phi [] (resume_at c v) ->
  term unlimited Phi [] c.
Proof.
  destruct c as [ctl frames s]. destruct ctl; try discriminate.
  destruct frames as [|fr k]; [discriminate|].
  destruct fr; try discriminate. destruct rest; try discriminate.
  intro H. inversion H; subst. intros I T.
  eapply term_next; [|apply I;exact T]. reflexivity.
Qed.

Definition sym s := VSym (t s).
Definition outcome_ok str := values [sym "ok";values [sym "int";VStr str]].
Definition obs := (value * list (value * value))%type.

Fixpoint records rs : option (list (value * value)) :=
  match rs with
  | VNil => Some []
  | VCons (VCons site (VCons _ (VCons events VNil))) rest =>
    match records rest with
    | Some tail => Some ((site,events)::tail)
    | None => None end
  | _ => None end.

Definition observe (v:value) : option obs :=
  match v with
  | VCons (VSym status) (VCons rs (VCons
      (VCons (VSym dm) (VCons
        (VCons (VSym tc) (VCons (VCons (VSym finish) (VCons outcome VNil))
          (VCons _ (VCons VNil (VCons _ (VCons _ VNil))))))
        (VCons (VNum (NInt 0)) (VCons _ VNil)))) VNil)) =>
    if (text_eqb status (t "completed") && text_eqb dm (t "dm-state") &&
        text_eqb tc (t "tc1-state") && text_eqb finish (t "terminal"))%bool
    then match records rs with Some rows => Some (outcome,rows) | None => None end
    else None
  | _ => None end.

Definition node n rule := (values [sym "node"; VStr (t n); sym rule], VNil).
Definition machine phase rule := values [sym "machine";sym phase;sym rule].
Definition expected result phase : obs := (result,[
  node "2" "dispatch";node "4" "dispatch";node "5" "dispatch";
  node "4" "collect-return";node "4" "ready";node "2" "let-return";
  node "6" "dispatch";node "8" "dispatch";node "9" "dispatch";
  node "8" "collect-return";node "8" "ready";node "6" "let-return";
  node "10" "dispatch";node "11" "dispatch";node "10" "collect-return";
  node "12" "dispatch";node "10" "collect-return";node "10" "ready";
  (machine "root-join-entry" phase,VNil);
  (machine "join" "join",values [values [sym "scope-exit";result]]);
  (machine "terminate" "terminate",values [values [sym "task-termination";result]])]).

Definition summary c :=
  match ctl c,kont c with
  | Ret v,[] => observe v
  | _,_ => None end.
Definition finish a b v := walk steps (resume_at (paused a b) v).

Theorem normal_path a b str :
  summary (finish a b (success str)) = Some (expected (outcome_ok str) "value").
Proof. vm_compute. reflexivity. Qed.
Theorem unwind_path a b :
  summary (finish a b overflow) = Some (expected overflow "unwind").
Proof. vm_compute. reflexivity. Qed.

Local Opaque walk linked.
Definition post obs (tr:trace) (o:kl_outcome) :=
  tr = [] /\ exists v, o = Normal v /\ observe v = Some obs.

Lemma whole a b v observation :
  invokes unlimited linked arithmetic_name (parameters a b) v ->
  summary (finish a b v) = Some observation ->
  term unlimited (post observation) [] (first a b).
Proof.
  intros I F. apply (walk_back steps).
  refine (resume_call (paused a b) arithmetic_name (parameters a b) v (post observation) (arrival a b) I _).
  apply (walk_back steps). change (term unlimited (post observation) [] (finish a b v)).
  destruct (finish a b v) as [ctl k s]. destruct ctl; try discriminate.
  destruct k; [|discriminate]. eapply term_final; [reflexivity|].
  split; [reflexivity|]. eexists. split; [reflexivity|exact F].
Qed.

Definition verdict sum obs :=
  (I64 sum /\ exists str, represents str sum /\ obs = expected (outcome_ok str) "value") \/
  (~ I64 sum /\ obs = expected overflow "unwind").

Theorem driver_run W respond tick (w:W) a b x y :
  stack_limit P = None -> represents a x -> represents b y ->
  exists n v obs,
    krun P W respond tick n (first a b) w = VDone [] (Normal v) /\
    observe v = Some obs /\ verdict (x+y) obs.
Proof.
  intros S X Y.
  assert (U : P = unlimited) by (unfold unlimited; destruct P;cbn in S;now subst).
  rewrite U.
  destruct (arithmetic_signed unlimited eq_refl a b x y X Y) as [r [C I]].
  assert (T:exists obs, verdict (x+y) obs /\ term unlimited (post obs) [] (first a b)).
  { destruct C as [[Ok [str [Rep ->]]]|[Out ->]].
    - exists (expected (outcome_ok str) "value"). split.
      + left. split; [exact Ok|now exists str].
      + eapply whole; [exact I|apply normal_path].
    - exists (expected overflow "unwind"). split.
      + now right.
      + eapply whole; [exact I|apply unwind_path]. }
  destruct T as (obs & V & T).
  destruct (term_run unlimited W respond tick (post obs) [] _ w T)
    as (n & tr & o & R & Empty & v & -> & Obs).
  cbn in Empty. subst tr. exists n,v,obs. auto.
Qed.
End Driver.
Print Assumptions arrival.
Print Assumptions normal_path.
Print Assumptions unwind_path.
Print Assumptions driver_run.
