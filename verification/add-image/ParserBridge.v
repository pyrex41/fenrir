(* Input correspondence for the retained pair request.
   This is the small bridge used by the executable parser stages: the
   mathematical request bytes, the executable parser, and the architectural
   register pair all denote the same operands. *)
Require Import Link CheckedAdd AddFlag Call Image Application.
Require Import Request SailBoundaries ParserGap EntryBuffer.

Open Scope Z_scope.

Theorem request_parse_bridge x y :
  I64 x -> I64 y ->
  Request.parse (Request.request x y) = Some (x,y) /\
  Request.registers (Request.request x y) = Some (y,x).
Proof.
  intros X Y. split.
  - exact (proj2 (Request.placement x y X Y)).
  - exact (Request.register_order x y X Y).
Qed.
Print Assumptions request_parse_bridge.

Theorem request_buffer_registers x y ram :
  I64 x -> I64 y ->
  request_buffer x y ram ->
  Request.registers
    (DiagnosticBytes.bytes ram (cmd (sample_layout x y)) 129) = Some (y,x).
Proof.
  intros X Y Buffer.
  unfold request_buffer in Buffer.
  rewrite Buffer.
  exact (Request.register_order x y X Y).
Qed.
Print Assumptions request_buffer_registers.

Theorem request_buffer_parse x y ram :
  I64 x -> I64 y ->
  request_buffer x y ram ->
  Request.parse
    (DiagnosticBytes.bytes ram (cmd (sample_layout x y)) 129) = Some (x,y).
Proof.
  intros X Y Buffer.
  unfold request_buffer in Buffer.
  rewrite Buffer.
  exact (proj2 (Request.placement x y X Y)).
Qed.
Print Assumptions request_buffer_parse.
