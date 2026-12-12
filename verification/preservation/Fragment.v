(* Local source-assembly semantics. x1 and x0 contain the signed operands
   at entry. Execution stops at the first transfer out of the fragment.
   No assumptions about the code that receives that transfer. *)
Require Import Link CheckedAdd AddFlag Assembly.
Open Scope Z_scope.
Open Scope string_scope.

Inductive transfer := Return | Report | CallReport.
Inductive outcome :=
  | Continue (x0: Z)
  | Leave (dst: transfer) (restored:bool) (x1:Z) (suffix:list string)
  | Unsupported.

Fixpoint after_label code : option (list string) :=
  match code with
  | [] => None
  | "1:" :: rest => Some rest
  | _ :: rest => after_label rest
  end.

Fixpoint execute fuel code (x1 x0:Z) (v restored:bool) : outcome :=
  match fuel with
  | O => Unsupported
  | S n =>
    let next := execute n in
    let jump := fun rest => match after_label rest with
        | Some pc => next pc x1 x0 v restored
        | None => Unsupported end in
    match code with
    | [] => Continue x0
    | "adds x0, x1, x0"::rest => next rest x1 (low_signed (x1+x0)) (overflow_bit x1 x0) restored
    | "b.vc 1f"::rest => if v then next rest x1 x0 v restored else jump rest
    | "b.vs 1f"::rest => if v then jump rest else next rest x1 x0 v restored
    | "mov sp, x9"::rest => next rest x1 x0 v true
    | "mov x1, #1"::rest => next rest 1 x0 v restored
    | "ret"::rest => Leave Return restored x1 rest
    | "b Lreport17"::rest => Leave Report restored x1 rest
    | "bl Lreport23"::rest => Leave CallReport restored x1 rest
    | _ => Unsupported
    end
  end.

Inductive mode := Expr | Standalone | Managed.
Definition fragment m :=
  match m with Expr => expression_add | Standalone => standalone_add | Managed => managed_add end.
Definition on_overflow m :=
  match m with
  | Expr => Leave Return true 1 ["1:"]
  | Standalone => Leave Report true 1 ["1:"]
  | Managed => Leave CallReport false 1 ["b Lunwind";"1:"]
  end.

Lemma paths m x y :
  execute 7 (fragment m) x y false false =
    if overflow_bit x y then on_overflow m else Continue (low_signed (x+y)).
Proof.
  destruct m; cbn [fragment expression_add standalone_add managed_add execute after_label];
    destruct (overflow_bit x y); reflexivity.
Qed.

Theorem emitted_add_run P W respond tick (w:W) a b x y m :
  stack_limit P = None -> represents a x -> represents b y ->
  exists n v, krun P W respond tick n
    (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
    VDone [] (Normal v) /\
    let exit := execute 7 (fragment m) x y false false in
    (exit = on_overflow m /\ v = overflow) \/
    (exit = Continue (x+y) /\ exists str, represents str (x+y) /\ v = success str).
Proof.
  intros S X Y. destruct (checked_word_run P W respond tick w a b x y S X Y) as [n [v [R C]]].
  exists n,v. split; [exact R|]. rewrite paths.
  destruct (overflow_bit x y) eqn:B.
  - left. auto.
  - rewrite (proj2 (flag_correct _ _ (proj1 X) (proj1 Y)) B) in C |- *.
    right. auto.
Qed.
Print Assumptions emitted_add_run.
