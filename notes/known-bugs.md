# AutoAxis known bugs

Found while reading the codebase for the `addCustomLegend` work. **None of these are fixed**
except where noted. Line numbers are from the working copy at the time of writing; re-grep
before trusting them.

Companion to `notes/anchor-machinery.md`.

## Will throw / silently wrong

**`MarkerDiameter` on a line is unreachable, and doubly-scaled when reached.**
`+AutoAxis/LocationCurrent.m`, `setPosition`, `'line'`. With `applyToPointsWithinLine` empty,
`MarkerDiameter` had no case in the `switch` at `:453` and fell to `otherwise -> error`
(`:564-565`). In the `applyToPointsWithinLine` branch (`:605-613`), `markerDiameterPoints` was
already overwritten to `value * yDataToPoints` at `:432` *and* already had the `'.'` x3.4 factor
applied at `:426`, then 3.4 was applied again — so the round trip was
`value * yDataToPoints * 3.4 * 3.4`.
**FIXED** as part of `addCustomLegend`; markers are now sizeable.

**`MarkerDiameter` could not be read back.** `PositionType.getDirectField` returned `''` for
`MarkerDiameter`, so in `LocationCurrent.getAggregateValue` the single-handle fast path was
skipped (`:69-72`) and `arrayfun(@(info) double(info.(field)), infoVec)` errored at `:117`.
This was *not* only a read-path concern: `updatePositionData` computes
`posCurrent = getAggregateValue(...)` unconditionally for every `posType` before dispatching,
so any MarkerDiameter anchor blew up there even though the value goes unused for that type.
`getAggregateValue` already had a `case PositionType.MarkerDiameter` depending on `field`
resolving, so the mapping was clearly intended and simply missing.
**FIXED**: `getDirectField` now returns `'markerDiameter'`. Note that field is in **points**,
unlike every other field, which are data units - harmless today because no caller consumes a
MarkerDiameter read, but a trap for anyone who starts.

**`xdata`/`ydata` transposed in the `xReverse` image branch.** `LocationCurrent.m:388`
`loc.left = ydata(2)` should be `xdata(2)`; mirrored at `:1267` `loc.left = yext(2)` should be
`xext(2)`.

**`getCurrentPositionData` references an undefined variable.** `AutoAxis.m:8471` — the
`isempty(hvec)` early-out does `pos = posa;`, and `posa` does not exist in that scope. Latent:
nothing currently calls it with empty `hvec`.

**The `swap` local is an empty function.** `LocationCurrent.m:397-398` defines
`function [b, a] = swap(a, b)` with no body, called at `:315` and `:325` for negative-`Position`
rectangles. Outputs are never assigned.

## Quietly inaccurate

**`scale` is meaningless for images, so `preserveAspectRatio` is a no-op there.**
`LocationCurrent.m:1213`, `:1253` compute `scale` by dividing by the *new* extent, so it is
always 1.

**`preserveAspectRatio` has no target aspect, so it accumulates error across anisotropic
rescales.** `updatePositionData` sets the second dimension to `cloc.height * scale`, i.e. it
preserves whatever aspect the handle has *right now*. Since the handle stores data coordinates
and is not `isDynamic`, a zoom or resize that changes `xDataToUnits` and `yDataToUnits` by
different factors leaves it holding a corrupted aspect, which it then faithfully preserves —
and compounds on the next one. Not a defect so much as a limit of what the flag can mean;
prefer paired absolute-cm `Width` + `Height` anchors when you know the target geometry. See
the sizing section of `notes/anchor-machinery.md` for the derivation.

**Marker padding signs inverted in the line non-translate `Left`/`Right` branches.**
`LocationCurrent.m:526-527` and `:546-547` use `min(xdata) + markerSizeX/2` (shrinks) where every
other site uses `-`/`+` (expands) — compare `:182-183` and `:631-632`.

**Missing `/2` in the scatter `Top` scale branch.** `LocationCurrent.m:667`:
`top = max(ydata + markerSizeY, ...)` where every neighbouring line uses `markerSizeY/2`.

**Scatter extents over-padded ~1.13x.** `LocationCurrent.m:204` treats `SizeData` as a circle's
area (`sqrt(SizeData/pi)`); MATLAB defines it as the bounding *square's* area. Read and write
agree with each other, so it is self-consistent, just uniformly too large. Prefer `line`-based
markers.

**Boolean AND collapses a `sum` operand in both X-axis implicit-specifier tests.**
`AutoAxis.m:8438` (`Width`) and `:8447` (`HCenter`):
`sum([any(maskLeft) && any(maskRight) any(maskHCenter) any(maskHFraction)])` — the `&&` merges
the first two elements into one, so a 4-element count becomes 3 and `Left`+`Right` alone can no
longer reach the `>= 2` threshold. The Y-axis counterparts at `:8413` (`Height`) and the
`VCenter` case use plain `any()` for all four and are correct.

**`anchorAxisInsetTopRight` creates its height anchor as a `Width` anchor.**
`AutoAxis.m:6883-6886`, copy-paste: both `AnchorInfo`s use `PositionType.Width`, the second one
with `p.Results.height`.

**`patch` `setPosition` has no `otherwise`.** Unsupported `posType`s silently no-op *while
returning `success = true`* (`LocationCurrent.m:795-900`).

**`text` `setPosition` returns `success = true` for `Width`/`Height`.** There are no such cases
(`LocationCurrent.m:934-968`) so the value falls out of the switch, but `:971` sets
`success = true` regardless. Size anchors on text silently do nothing and report success.

## Cosmetic

**`addColoredLabels` horizontal branch uses `posY` in `posX` debug strings.** `AutoAxis.m:5668`
and `:5671`. Debug descriptions only.

**`addInsetTitle` forwards `p.Unmatched` into a parser without `KeepUnmatched`** and passes
`FontSize=`/`FontWeight=` against declared `'fontSize'`/`'fontWeight'` (`AutoAxis.m:5759`). Works
only because `inputParser` is case-insensitive by default.

**`x/yDataToPixels` are dead.** Computed every `updateAxisScaling` (`AutoAxis.m:7926-7929`), read
nowhere — the only reference is commented out at `LocationCurrent.m:928-930`.
