import test from 'node:test';
import assert from 'node:assert/strict';
import { projectionRangeFromLeft, projectionYBounds } from '../src/chart-scale.mjs';

test('fits the y axis to visible movement at a high balance', () => {
  const bounds = projectionYBounds([
    { x: 0, y: 10_000_000 },
    { x: 7, y: 10_003_000 },
    { x: 365, y: -5_000_000 }
  ], 0, 7);

  assert.ok(bounds.min < 10_000_000);
  assert.ok(bounds.max > 10_003_000);
  assert.ok(bounds.max - bounds.min < 5_000);
});

test('keeps a constant projection on a valid nonzero y domain', () => {
  const bounds = projectionYBounds([{ x: 0, y: 50_000 }], 0, 7);

  assert.ok(bounds.min < 50_000);
  assert.ok(bounds.max > 50_000);
});

test('toolbar zoom keeps the left date fixed and round-trips exactly', () => {
  const original = { min: 0, max: 183 };
  const expanded = projectionRangeFromLeft(original.min, original.max, 3 / 2, 0, 10_958);
  const restored = projectionRangeFromLeft(expanded.min, expanded.max, 2 / 3, 0, 10_958);

  assert.equal(expanded.min, original.min);
  assert.equal(restored.min, original.min);
  assert.ok(Math.abs(restored.max - original.max) < 0.000001);
});
