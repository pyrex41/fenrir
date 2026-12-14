(* The executable source bridge for the retained pair.fen artifact.
   This module makes the source identity and the Shen execution result
   explicit in one theorem.  The architectural fragments are carried by
   [source_and_fragments], while [exact_source] binds their source bytes to
   the checked pair program and its source location. *)
Require Import SailProgram Source.

Open Scope Z_scope.

Theorem source_artifact_exact :
  recognize source_bytes = Some (t "3",t "7") /\
  expression = body_of str (str "0") (str "1") (t "3") (t "7") /\
  position = values [str "verification/add-image/pair.fen";str "3";str "10";str "10"] /\
  site_bytes = octets "trap at: verification/add-image/pair.fen:3:10"%string.
Proof.
  destruct exact_source as (R & _ & E & P & _ & S & _).
  repeat split; assumption.
Qed.

(* Source identity, executable Shen semantics, and the retained execution
   fragments are witnessed together.  In particular, [krun] is the actual
   executable semantics used by the application theorem, rather than a
   separately constructed mathematical model. *)
Theorem source_to_executable
    P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    recognize source_bytes = Some (t "3",t "7") /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    fragments l x y status /\
    application write l flags scratch old =
      Some (0x1000f0,stack l,status,chunks,cell) /\
    ((~ I64 (x+y) /\
      observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\
      cell = message) \/
     (I64 (x+y) /\
      (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (source_and_fragments P W respond tick w x y l write flags scratch old
              S X Y L F)
    as (a&b&c&n&v&level&status&chunks&cell&A&B&C&Run&_&Arm&App&_&Result).
  exists a,b,c,n,v,level,status,chunks,cell.
  split; [exact A|]. split; [exact B|]. split.
  - exact (proj1 source_artifact_exact).
  - split; [exact C|]. split; [exact Run|]. split; [exact Arm|].
    split; [exact App|exact Result].
Qed.

Print Assumptions source_artifact_exact.
Print Assumptions source_to_executable.
