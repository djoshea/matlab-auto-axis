# AutoAxis anchor machinery

Internals reference. `docs/` is the Sphinx tree for user-facing documentation; this is the
other thing.

## Layout

AutoAxis lives in its own repo, **not** in `matlab-utils`:

| Path | What |
|---|---|
| `autoaxis/AutoAxis.m` | the class, 9040 lines |
| `autoaxis/+AutoAxis/AnchorInfo.m` | one anchor record |
| `autoaxis/+AutoAxis/PositionType.m` | the position enum |
| `autoaxis/+AutoAxis/LocationCurrent.m` | bbox query + translate/resize engine, 1305 lines |
| `autoaxis/+AutoAxis/FullPositionSpec.m` | declarative "place X relative to Y" spec |
| `autoaxis/+AutoAxis/LegendElement.m` | legend swatch builders for `addCustomLegend` |
| `autoaxis/+AutoAxisUtilities/` | a *package folder of plain functions*, not a class — nice-number/tick helpers and `makecol`/`falsevec`/etc. Nothing geometric. |
| `testing/` | ~34 runnable examples |

`autoaxis/AutoAxis.asv` is a stale MATLAB autosave — ignore it.
`+AutoAxis/LocationSpec.m` and `LocationSpecOrig.m` are an abandoned constraint-solver sketch.
`matlab-utils/plotting/+AutoAxisPlotting/` contains only `BarPlot.m` and is unrelated.

## Units

**Paper units are centimeters.** Every `margin` and every literal size in an `AnchorInfo` is cm.

`AutoAxis.updateAxisScaling` (`AutoAxis.m:7899`, public) recomputes, once per `update()`:

- `x/yDataToUnits` — cm per data unit, via `AutoAxis.plotboxpos` (honors DataAspectRatio)
- `x/yDataToPoints` — via raw `get(axh,'Position')`, **not** `plotboxpos`
- `x/yDataToPixels` — never read anywhere; dead

Because the cm conversion uses `plotboxpos` and the points conversion does not, under a manual
aspect ratio `xDataToPoints ~= xDataToUnits * 72/2.54`. This matters for markers, which are
sized through `*DataToPoints`.

Font size to cm appears twice: `AutoAxis.m:394` (`FontSize/72*2.54`) and the `markerWidth`
default `2*2.54/72` (`AutoAxis.m:1043`).

## `AnchorInfo`

`AnchorInfo(h, pos, ha, posa, margin, desc, 'translateDontScale', tf, 'preserveAspectRatio', tf, 'frac', f, 'fraca', fa)`

- `h` — handle(s) to move, **or** a collection-name string resolved at update time.
- `ha` — anchor target handle(s)/collection name; a literal data coordinate when `posa == Literal`; or **empty**.
- `pos`/`posa` — a `PositionType`, an AutoAxis **property-name string** (e.g. `'scaleBarThickness'`), or `@(ax,info)`.
- `margin` — number, property-name string (leading `-` negates: `'-tickLabelOffset'`), `@(ax,info)`, or a **cell array of these which are summed**.
- `translateDontScale` (default true) — move vs. resize.
- `applyToPointsWithinLine` — move only masked vertices of a line.

### The three meanings of `ha`

Decided in `processAnchor` (`AutoAxis.m:8152-8167`):

1. **`ha` empty** → `posa` is a **size in cm**, divided by `x/yDataToUnits`. This is how you pin
   a physical width/height. `addMarkerX` uses it:
   `AnchorInfo(hm, Height, [], 'markerHeight', 0, desc)` (`AutoAxis.m:3600-3607`).
2. **`posa == Literal`** → `ha` holds a raw data coordinate.
3. **otherwise** → `pAnchor = getCurrentPositionData(ha, posa, fraca)`.

**The `margin` is ignored entirely when `ha` is empty** (`AutoAxis.m:8170` guards on
`~isempty(info.ha)`), so the `offset` parameter of `ax.anchorWidth`/`ax.anchorHeight` is a no-op.

Margin sign is chosen by `posa`, then flipped for reversed axes (`AutoAxis.m:8173-8189`):
`Top`/`Right`/`Literal` add, `Bottom`/`VCenter`/`VFraction`/`Left`/`HCenter`/`HFraction`
subtract. So anchoring to a `Left` with a positive margin moves **left**.

## `PositionType`

`Unspecified Top Bottom VCenter Height Left Right HCenter Width Literal MarkerDiameter VFraction HFraction`

`specifiesSize()` is true only for `Width`/`Height`. `MarkerDiameter` is neither `isX` nor
`isY`, has no `getDirectField`, and `flip()` returns it unchanged.

## Update cycle — `AutoAxis.update` (`AutoAxis.m:7402`)

1. `updateAutoExponents` → `updateAutoTicks` → `updateAutoBridges`
2. **`updateAxisScaling`**
3. if `refreshNeeded`: `removeRedundantAnchors` (7552) → `prioritizeAnchorOrder` (8202)
4. regenerate auto axes / scale bars
5. **`derefAnchors`** (8003) — resolves collection names, property-name strings and function
   handles in `pos`/`posa`/`margin` into `anchorInfoDeref`
6. `pruneAnchors` (7662) → `updateLocationCurrentMap` (8088)
7. `for i = 1:numel(anchorInfoDeref); processAnchor(...); end`
8. `updateAxisStackingOrder` (7578) → `doDeferredGraphicsUpdates` (7708)

### Position cache

One `LocationCurrent` per handle, holding **only four numbers**: `top`, `bottom`, `left`,
`right`, in data units, signed by axis direction (with `YDir reverse`, `top` is numerically
smaller). `vcenter/height/hcenter/width` are dependent.

`isDynamic` is **true only for `axes` and `text`** (`LocationCurrent.m:55`). Everything else is
never re-read from the graphics object — AutoAxis trusts what it last wrote, and `setPosition`
updates the four numbers in place after each write so downstream anchors in the same pass see
fresh geometry. **Mutating a line's `XData` behind AutoAxis's back leaves the cache stale until
the `LocationCurrent` is rebuilt.**

### Ordering

`prioritizeAnchorOrder` (`AutoAxis.m:8202-8348`) topologically sorts using `hDepMat` (i's target
is positioned by j), `hGroupSubsumesDepMat` (i positions a group containing both of j's handles,
so j is an internal reconfiguration and must run first), and `hAffectSameMat`, combined with
`AnchorInfo.specifiesPosition`. `findAnchorsSpecifying` (8355) adds *implicit* specifiers — e.g.
`Bottom` + `Height` together imply `Top`.

Two consequences worth relying on:

- **`MarkerDiameter` anchors run before size anchors on the same handle** (`AutoAxis.m:8306-8311`).
- **Internal anchors run before the group anchor that subsumes them** — this is what lets
  `addColoredLabels` chain its labels and then translate the whole stack.

## Scalar vs. vector `h`

`updatePositionData` (`AutoAxis.m:8482`) sends non-scalar `hVec` to `setAggregatePosition`
(8585); rewrites `VCenter`/`HCenter`/`VFraction`/`HFraction` into `Top`/`Bottom`/`Left`/`Right`;
otherwise calls `LocationCurrent.setPosition`.

`setAggregatePosition` branches:

- `Height`/`Width` — scale the group bbox about its center, then per object set that object's
  own `Height` then `Top` (8621-8627)
- `translateDontScale` — one uniform offset applied to every handle; **bounding box translates,
  internal spacing preserved** (8682-8689)
- else — affine map, per object `Left`-translate then `Right`-scale

## Handle type support

| Type | query | set | resizable |
|---|---|---|---|
| `line` | `:165` min/max XData/YData **padded by half the marker diameter** | `:422` rewrites XData/YData | yes |
| `scatter` | `:198` ± `sqrt(SizeData/pi)` | `:643` | yes |
| `patch` | `:223` min/max of `Vertices` | `:787` rewrites `Vertices` | yes |
| `text` | `:244` `get(h,'Extent')` in data units | `:924` rewrites `Position` only | **no** — Width/Height cases absent |
| `axes` | `:262` | `:992` round-trips through normalized figure units | yes |
| `rectangle`, `arrowshape` | `:304` `get(h,'Position')` | `:992` | yes |
| `image` | `:328` XData/YData + half-texel pad | `:1160` | yes |
| `surface` | `:328` queried OK | **falls through to `error`** at `:1302` | no |
| everything else | **`error('Unknown handle type')`** `:393` | — | — |

Not supported at all — these **throw**: `errorbar`, `bar`, `area`, `histogram`, `quiver`,
`contour`, `hggroup`, `constantline`.

### Degenerate-extent guards

`Width`/`Height` **early-return with `success = false`** when `hi - lo < eps`, and for
`line`/`scatter` also when `numel(xdata) == 1` (`LocationCurrent.m:506-509`, `559-560`). So a
horizontal line cannot be height-anchored and a single-point marker cannot be sized at all —
that is what `MarkerDiameter` is for. `setAggregatePosition` warns rather than erroring in the
same situation (`AutoAxis.m:8604`, `8647`).

### Markers

`loc.markerDiameter` is stored in **points**; the bbox padding it contributes is in data units,
computed separately for X and Y. AutoAxis's convention is that a `'.'` marker renders at
`MarkerSize * 3.4`.

On the write path `value` arrives in **Y data units** (`processAnchor` sends `MarkerDiameter`
through `/yDataToUnits` since it is neither `isX` nor `isY`) and is converted to points via
`yDataToPoints` (`LocationCurrent.m:432`).

Note that a line's bbox is padded by half the marker diameter at **both** ends regardless of
`MarkerIndices` (`LocationCurrent.m:182-185`). A single line handle carrying one centred marker
therefore measures `L + m` wide even though its rendered ink is only `L` wide — which is why
`LegendElement.lineWithMarker` splits the line and the marker into two handles instead of using
`MarkerIndices`.

Before `addCustomLegend`, the way AutoAxis got physically-sized markers was **not to use
markers**: `addMarkerX` draws a `rectangle` with `Curvature` and anchors its `Width`/`Height` to
cm properties (`AutoAxis.m:3584-3607`).

## Collections

`addHandlesToCollection(ax, name, hvec)` (`AutoAxis.m:1484`) — `collections` is a plain struct,
**any name works, no registration**. It also tags handles with figure-unique strings so anchors
survive save/load.

Names in use: `generated`, `belowX`, `topLayer`, `leftY`, `rightY`, `aboveX`, `markers`,
`intervals`, `scaleBars`, plus per-feature ones.

`updateAxisStackingOrder` (7578) re-stacks in fixed order
`intervals → markers → scaleBars → topLayer` by reordering `axh.Children` directly (not
`uistack`).

## Reusable helpers

- `ax.anchorAsStack(hvec, 'spacing', s, 'stacking', 'vertical'|'horizontal', 'anchorToFirst', tf)`
  (7301) — the chain-stacking loop from `addColoredLabels`, already factored out.
- `ax.anchorWidth(h, cm)` / `ax.anchorHeight(h, cm)` (7275 / 7288), both with
  `'preserveAspectRatio'`.
- `ax.anchorAround` (6797), `ax.anchorAroundObjectWithPadding` (7262) — wrap a box around a
  group, using `translateDontScale=false` so it genuinely resizes.
- Pairwise placement, 6816-7247: `anchorAbove/Below/Left/Right` ×
  `LeftAlign/RightAlign/CenterAlign/TopAlign/BottomAlign`, `anchorToAxisTopLeft` and corners,
  `anchorToDataLiteral`.
- `AutoAxis.hideInLegend(h)` (559) — keep generated annotations out of MATLAB's native legend.
- `AutoAxis.FullPositionSpec` — statics `outsideRightTop`, `insideRightTop`, `insideLeftTop`, …
  and `buildAnchors(spec, h, ha)` which emits 2-4 `AnchorInfo`s, using `matchSizeX`/`matchSizeY`
  to emit a translate+scale pair.

Layout properties usable as `posa`/`margin` strings (all cm): `markerWidth`, `markerHeight`,
`markerCurvature`, `markerLabelOffset`, `intervalThickness`, `tickLabelOffset`,
`scaleBarThickness`, `scaleBarLabelOffset`, `axisPadding{Left,Bottom,Right,Top}`.

## Widgets

`addXLabel`, `addYLabel`, `addTitle`, `addTicklessLabels`, `addTickBridge`,
`addAutoScaleBarX/Y`, `addMarkerX`, `addColorStrip`, `addScaleBar`, `addIntervalX`,
`addLabeledSpan`, `addLabeledSpanBubbles`, `addColoredLabels`, `addCustomLegend`,
`addInsetTitle`, `addLocationIndicator{,Top,Bottom,Left,Right}`, `addColorbar`.

`addColoredLabels` (`AutoAxis.m:5472`) is the text-only legend; `addCustomLegend`
(immediately after it) is the same stacking with plot elements beside each label.
`addMarkerX` (`AutoAxis.m:3491`) and `addLabeledSpanBubbles` (`AutoAxis.m:4999`) are the other
swatch-plus-label templates; `addColorbar` (`AutoAxis.m:6091`) is the most elaborate widget.

`AutoAxis.hideInLegend` is unrelated to `addCustomLegend` — it keeps generated annotations out
of MATLAB's *native* `legend`.

## Sizing elements at a fixed physical size

The pattern `addCustomLegend` uses, and the one to reach for generally:

- Measure once at creation (`ax.updateAxisScaling()`, then
  `LocationCurrent.buildForHandle` + `getAggregateValue`), convert to cm.
- Emit **absolute-cm** `Width` / `Height` / `MarkerDiameter` anchors. Every `update()` then
  recomputes the same physical geometry from the same constants — idempotent, no drift.

### Why not `AnchorInfo.preserveAspectRatio`

That flag sets one dimension, then sets the other to `cloc.height * scale`
(`updatePositionData`). Both scale by one factor, so it preserves the aspect the handle
**currently has** — there is no target aspect in it anywhere, it is purely relative to
present state.

That is a fixed point only while nothing perturbs the geometry between updates. Something
does: a line stores *data* coordinates, and `line`/`patch` are not `isDynamic`, so between
updates the stored data is untouched while `x/yDataToUnits` move underneath it. Say update N
leaves a swatch `S` wide and `S/r` tall, and then X alone is zoomed so `xDataToUnits` changes
by `k`. At update N+1 the element measures `S*k` by `S/r`; the width anchor pulls width back
to `S`, giving `scale = 1/k`, and `preserveAspectRatio` sets the height to `(S/r)/k`. The
height is wrong by `k`, the aspect is now `r*k`, and the next anisotropic rescale multiplies
the error again.

Absolute-cm anchors restate the targets every update with no reference to current state, so
there is nothing to accumulate.

`preserveAspectRatio` remains the right tool when you *do* want a handle's intrinsic aspect
kept while fitting one dimension. It cannot express independent per-dimension targets (a band
at full width but 60% height), and it is a no-op for `image`, where `scale` divides by the
extent it just assigned and is therefore always 1 (`LocationCurrent.m:1221-1222`, `1261-1262`).

See `notes/known-bugs.md` for the defect list found while writing this up.
