(* Read both return addresses from the preceding instruction result.
   The run does not prescribe the restored registers or a final memory. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC BuriArm.BuriArmDecode.
Require Import Link SailOpening SailRetry SailCall SailRoute SailReturnSafe
  DecimalFetch DecimalMaterialize DecimalHelperReturn DecimalReload
  DecimalMustReporter DecimalReplies.
Import Defs.
Open Scope Z.

Definition reporter_op word rs ram last out :=
  answered (reset rs) ram (__DecodeA64 (uint (register_lookup _PC rs)) word) last out tt.

Definition reporter_run rs ram last out :=
  exists saved bytes target stored after z loaded,
    reporter_op (at_body 8) rs ram saved bytes /\
    materialize (pc_next saved) target /\
    reporter_op (at_setter 1) target bytes stored after /\
    decimal_fragment (ranged ret_writes) (at_setter 2) (pc_next stored) z /\
    reporter_op (at_body 12) z after loaded out /\
    decimal_fragment (ranged ret_writes) (at_body 13) (pc_next loaded) last.

Theorem reporter_result x y ram rs post :
  must_report x y ram rs post ->
  (exists last out, reporter_run rs ram last out) /\
  forall last out, reporter_run rs ram last out -> post last out.
Proof.
  intro M. destruct (answered_all _ _ _ _ _ M) as ((s&bytes&[]&S)&All).
  split.
  - destruct (All s bytes tt S) as ((target&T)&Site).
    destruct (answered_all _ _ _ _ _ (Site target T)) as ((stored&after&[]&W)&Next).
    destruct (Next stored after tt W) as (PC&_&(z&Z)&Read).
    destruct (answered_all _ _ _ _ _ (Read z Z)) as ((loaded&out&[]&R)&Finish).
    destruct (Finish loaded out tt R) as (Eq&_&(last&L)&_).
    exists last,out,s,bytes,target,stored,after,z,loaded.
    split;[exact S|]. split;[exact T|]. split;[exact W|].
    split;[rewrite PC;exact Z|]. split;[exact R|]. rewrite Eq. exact L.
  - intros last out (a&m&target&stored&after&z&loaded&A&T&W&Z&R&L).
    destruct (All a m tt A) as (_&Site).
    destruct (proj2 (answered_all _ _ _ _ _ (Site target T)) stored after tt W)
      as (PC&_&_&Read).
    rewrite PC in Z.
    destruct (proj2 (answered_all _ _ _ _ _ (Read z Z)) loaded out tt R)
      as (Eq&_&_&Finish).
    rewrite Eq in L. exact (Finish last L).
Qed.
Print Assumptions reporter_result.
