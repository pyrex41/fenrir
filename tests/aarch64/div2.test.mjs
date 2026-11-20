import assert from 'node:assert/strict';
import test from 'node:test';
import {div2Candidate} from '../../tools/aarch64/div2.mjs';
import {VALUES} from '../../tools/tc0/check-i64.mjs';

test('shift with sign bias matches truncating I64 division on boundaries and a fixed sample', () => {
  let state = 0x6524e382010fecacn;
  const sampled = Array.from({length: 4096}, () => {
    state = BigInt.asUintN(64, state * 6364136223846793005n + 1442695040888963407n);
    return BigInt.asIntN(64, state);
  });
  const edges = [...VALUES, -3n, -1n, -(1n << 63n) + 1n, ...sampled];
  for (const value of edges) {
    const bias = BigInt.asUintN(64, value) >> 63n;
    const sum = value + bias;
    assert.equal(BigInt.asIntN(64, sum), sum, `bias overflow for ${value}`);
    assert.equal(div2Candidate(value), value / 2n, `quotient for ${value}`);
  }
});

test('negative odd input distinguishes truncation from a plain arithmetic shift', () => {
  assert.equal(div2Candidate(-3n), -1n);
  assert.notEqual(div2Candidate(-3n), -3n >> 1n);
});
