const minimumProjectionSpan = 1;

export function projectionYBounds(points, minimum, maximum) {
  const values = points
    .filter((point) => Number.isFinite(point.x)
      && Number.isFinite(point.y)
      && point.x >= minimum - 3
      && point.x <= maximum + 3)
    .map((point) => point.y);
  const lower = values.length ? Math.min(...values) : 0;
  const upper = values.length ? Math.max(...values) : 1;
  const rawSpan = upper - lower;
  const span = Math.max(rawSpan, minimumProjectionSpan);
  const expansion = Math.max(span - rawSpan, 0) / 2;

  return {
    min: lower - expansion - span * 0.16,
    max: upper + expansion + span * 0.30
  };
}

export function projectionRangeFromLeft(
  minimum,
  maximum,
  multiplier,
  lowerLimit,
  upperLimit,
  minimumRange = 7
) {
  const availableRange = Math.max(upperLimit - lowerLimit, minimumRange);
  const start = Math.min(Math.max(minimum, lowerLimit), upperLimit - minimumRange);
  const currentRange = Math.max(maximum - minimum, minimumRange);
  const nextRange = Math.min(
    Math.max(currentRange * multiplier, minimumRange),
    availableRange
  );

  return { min: start, max: Math.min(start + nextRange, upperLimit) };
}
