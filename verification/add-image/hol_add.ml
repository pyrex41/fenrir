(* Signed overflow for any in-range representative differing by at most
   one modulus. The modular reduction itself is a separate obligation. *)
let sign_overflow = INT_ARITH
 `!x y r:int.
    -- &9223372036854775808 <= x /\ x < &9223372036854775808 /\
    -- &9223372036854775808 <= y /\ y < &9223372036854775808 /\
    -- &9223372036854775808 <= r /\ r < &9223372036854775808 /\
    (r = x + y \/ r = x + y - &18446744073709551616 \/
                  r = x + y + &18446744073709551616)
    ==> (((x < &0 <=> y < &0) /\ ~(x < &0 <=> r < &0)) <=>
         (x + y < -- &9223372036854775808 \/ &9223372036854775808 <= x + y))`;;
let wrap_cases = INT_ARITH
 `!s:int. -- &18446744073709551616 <= s /\ s < &18446744073709551616
    ==> ((-- &9223372036854775808 <= s /\ s < &9223372036854775808) \/
         (-- &9223372036854775808 <= s - &18446744073709551616 /\
          s - &18446744073709551616 < &9223372036854775808) \/
         (-- &9223372036854775808 <= s + &18446744073709551616 /\
          s + &18446744073709551616 < &9223372036854775808))`;;
let exact_sum = INT_ARITH
 `!s r:int.
    -- &9223372036854775808 <= s /\ s < &9223372036854775808 /\
    -- &9223372036854775808 <= r /\ r < &9223372036854775808 /\
    (r = s \/ r = s - &18446744073709551616 \/ r = s + &18446744073709551616)
    ==> r = s`;;
let test_case x y r =
  let th = SPECL [x;y;r] sign_overflow in
  MP th (INT_ARITH (fst (dest_imp (concl th))));;
let upper = test_case `&9223372036854775807:int` `&1:int` `-- &9223372036854775808:int`;;
let lower = test_case `-- &9223372036854775808:int` `-- &1:int` `&9223372036854775807:int`;;
let zero = test_case `&0:int` `&0:int` `&0:int`;;
let wrong = can (test_case `&9223372036854775807:int` `&1:int`) `&0:int`;;
if List.for_all (fun th -> hyp th = []) [sign_overflow; wrap_cases; exact_sum; upper; lower; zero]
   && not wrong then
  (print_thm sign_overflow; print_newline (); print_endline "FENRIR_HOL_ADD_PASS")
else failwith "overflow theorem or boundary control";;
exit 0;;
