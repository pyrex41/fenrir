(* The entry store preserves both loaded decimal diagnostic ranges. *)
Require Import Link DecimalImage DecimalLoaded DecimalStrings EntryMemory.
Open Scope Z_scope.

Lemma decimal_link_strings ram :
  decimal_strings ram -> decimal_strings (link_ram ram).
Proof.
  intros (A&B). destruct (saved_link_bytes ram) as (_&Keep).
  split; intros q Q; [rewrite Keep;[apply A;exact Q|]|rewrite Keep;[apply B;exact Q|]].
  all: left; change (q < 0x13fff0); unfold DecimalImage.message,DecimalLoaded.app,
    DecimalImage.site_bytes in Q; cbn [List.length] in Q; lia.
Qed.
Print Assumptions decimal_link_strings.
