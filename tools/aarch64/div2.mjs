// Specification sketch for a future constant-divisor lowering, not used by
// the compiler. x must be an admitted signed I64. The positive divisor 2
// cannot trigger DivZero or the MIN / -1 overflow.
export function div2Candidate(x) {
  const signBias = BigInt.asUintN(64, x) >> 63n;
  return (x + signBias) >> 1n;
}
