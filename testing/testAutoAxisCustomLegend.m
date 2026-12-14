% testAutoAxisCustomLegend
%
% Exercises AutoAxis.addCustomLegend across element kinds, stacking modes, corners,
% element sizes, and reversed axes.
%
% THE LOAD-BEARING CHECK: resize the figure and pan/zoom. Every swatch must keep a
% constant physical size and aspect ratio. That is what distinguishes the absolute-cm
% anchor design from geometry that was merely set once at creation time.

cmap = lines(7);

figure(1); clf; set(gcf, 'Color', 'w', 'Position', [100 100 1400 900]);

%% 1. vertical stacking, every element kind
subplot(2, 3, 1);
plotBackdrop();
labels = ["plain line", "dashed", "marker", "line + marker", "marker + CI", "band", "band + line"];
elements = { ...
    AutoAxis.LegendElement.lineSegment(), ...
    AutoAxis.LegendElement.lineSegment(lineStyle='--', lineWidth=1.5), ...
    AutoAxis.LegendElement.marker(marker='s'), ...
    AutoAxis.LegendElement.lineWithMarker(), ...
    AutoAxis.LegendElement.markerWithInterval(marker='o'), ...
    AutoAxis.LegendElement.band(alpha=0.4), ...
    AutoAxis.LegendElement.bandWithLine() };
aa = AutoAxis();
aa.addCustomLegend(labels, elements, colors=cmap);
aa.addAutoAxisX(); aa.addAutoAxisY();
title('vertical, mixed kinds');

%% 2. markerSizeFraction sweep -- the line span must NOT change
subplot(2, 3, 2);
plotBackdrop();
fracs = [0.25 0.5 1.0];
labels2 = arrayfun(@(f) sprintf('markerSizeFraction = %.2f', f), fracs, 'UniformOutput', false);
elements2 = arrayfun(@(f) AutoAxis.LegendElement.lineWithMarker(markerSizeFraction=f), ...
    fracs, 'UniformOutput', false);
aa = AutoAxis();
aa.addCustomLegend(labels2, elements2, colors=cmap(1:3, :));
aa.addAutoAxisX(); aa.addAutoAxisY();
title({'line span must be identical', 'across all three rows'});

%% 3. horizontal stacking
subplot(2, 3, 3);
plotBackdrop();
labels3 = ["alpha", "beta", "gamma"];
elements3 = { ...
    AutoAxis.LegendElement.lineSegment(), ...
    AutoAxis.LegendElement.lineWithMarker(), ...
    AutoAxis.LegendElement.band(alpha=0.5) };
aa = AutoAxis();
aa.addCustomLegend(labels3, elements3, colors=cmap(1:3, :), ...
    stacking='horizontal', posX=AutoAxis.PositionType.Left, posY=AutoAxis.PositionType.Top);
aa.addAutoAxisX(); aa.addAutoAxisY();
title('horizontal stacking');

%% 4. explicit elementSize, much larger and much smaller than the font
subplot(2, 3, 4);
plotBackdrop();
aa = AutoAxis();
aa.addCustomLegend(["tiny swatch", "and another"], ...
    {AutoAxis.LegendElement.lineWithMarker(), AutoAxis.LegendElement.band()}, ...
    colors=cmap(1:2, :), elementSize=0.1, ...
    posX=AutoAxis.PositionType.Left, posY=AutoAxis.PositionType.Top);
aa.addCustomLegend(["big swatch", "and another"], ...
    {AutoAxis.LegendElement.lineWithMarker(), AutoAxis.LegendElement.band()}, ...
    colors=cmap(3:4, :), elementSize=0.8, ...
    posX=AutoAxis.PositionType.Left, posY=AutoAxis.PositionType.Bottom);
aa.addAutoAxisX(); aa.addAutoAxisY();
title('elementSize 0.1 cm vs 0.8 cm');

%% 5. raw handles and a hand-written callback in the same call
subplot(2, 3, 5);
plotBackdrop();
axh = gca;
hRaw = [line([0 1], [0 0], 'Parent', axh, 'Color', cmap(1,:), 'LineWidth', 3); ...
        line(0.5, 0, 'Parent', axh, 'Color', cmap(1,:), 'Marker', 'd', ...
             'MarkerFaceColor', cmap(1,:), 'LineStyle', 'none')];
cbTwoArg = @(label, ax_) patch('Vertices', [0 0; 1 0; 1 0.5; 0 0.5], 'Faces', [1 2 3 4], ...
    'Parent', ax_, 'FaceColor', cmap(2,:), 'EdgeColor', 'none');
aa = AutoAxis();
aa.addCustomLegend(["raw handles (measured)", "2-arg callback"], {hRaw, cbTwoArg}, ...
    colors=cmap(1:2, :));
aa.addAutoAxisX(); aa.addAutoAxisY();
title('raw handles + callback');

%% 6. reversed axes
subplot(2, 3, 6);
plotBackdrop();
set(gca, 'YDir', 'reverse', 'XDir', 'reverse');
aa = AutoAxis();
aa.addCustomLegend(["reversed X and Y", "line + marker", "band"], ...
    {AutoAxis.LegendElement.lineSegment(), ...
     AutoAxis.LegendElement.lineWithMarker(), ...
     AutoAxis.LegendElement.band(alpha=0.5)}, colors=cmap(1:3, :));
aa.addAutoAxisX(); aa.addAutoAxisY();
title('XDir/YDir reverse');

% one relayout for the whole figure, rather than an update per panel
AutoAxis.updateFigure(1);

%% 7. all four corners, inside and outside
figure(2); clf; set(gcf, 'Color', 'w', 'Position', [150 150 1200 800]);
corners = { ...
    AutoAxis.PositionType.Left,  AutoAxis.PositionType.Top,    false, false, 'inside left/top'; ...
    AutoAxis.PositionType.Right, AutoAxis.PositionType.Top,    false, false, 'inside right/top'; ...
    AutoAxis.PositionType.Left,  AutoAxis.PositionType.Bottom, false, false, 'inside left/bottom'; ...
    AutoAxis.PositionType.Right, AutoAxis.PositionType.Bottom, false, false, 'inside right/bottom'; ...
    AutoAxis.PositionType.Right, AutoAxis.PositionType.Top,    true,  false, 'outsideX right/top'; ...
    AutoAxis.PositionType.Left,  AutoAxis.PositionType.Top,    false, true,  'outsideY left/top' };

for iC = 1:size(corners, 1)
    subplot(2, 3, iC);
    plotBackdrop();
    aa = AutoAxis();
    aa.addCustomLegend(["one", "two"], ...
        {AutoAxis.LegendElement.lineWithMarker(), AutoAxis.LegendElement.band(alpha=0.5)}, ...
        colors=cmap(1:2, :), ...
        posX=corners{iC, 1}, posY=corners{iC, 2}, ...
        outsideX=corners{iC, 3}, outsideY=corners{iC, 4});
    aa.addAutoAxisX(); aa.addAutoAxisY();
    title(corners{iC, 5});
end

AutoAxis.updateFigure(2);

%% 8. labelAlign and the cosmetic offsets
figure(3); clf; set(gcf, 'Color', 'w', 'Position', [200 200 1250 420]);
uneven = ["a very long label indeed", "mid", "x", "another longish one"];
unevenEls = {AutoAxis.LegendElement.lineSegment(), AutoAxis.LegendElement.lineWithMarker(), ...
             AutoAxis.LegendElement.marker(), AutoAxis.LegendElement.band()};

subplot(1, 3, 1);
plotBackdrop();
aa = AutoAxis();
aa.addCustomLegend(uneven, unevenEls, colors=cmap);
aa.addAutoAxisX(); aa.addAutoAxisY();
title('labelAlign auto (right)');

subplot(1, 3, 2);
plotBackdrop();
aa = AutoAxis();
aa.addCustomLegend(uneven, unevenEls, colors=cmap, labelAlign='left');
aa.addAutoAxisX(); aa.addAutoAxisY();
title('labelAlign = left');

subplot(1, 3, 3);
plotBackdrop();
aa = AutoAxis();
% uniform nudge for every swatch, plus an extra per-entry nudge on the marker
aa.addCustomLegend(uneven, ...
    {AutoAxis.LegendElement.lineSegment(), AutoAxis.LegendElement.lineWithMarker(), ...
     AutoAxis.LegendElement.marker(offsetY=0.05), AutoAxis.LegendElement.band()}, ...
    colors=cmap, labelAlign='left', elementOffsetY=0.03, elementOffsetX=-0.05);
aa.addAutoAxisX(); aa.addAutoAxisY();
title('labelAlign=left + offsets');

AutoAxis.updateFigure(3);

fprintf(['\nResize both figures and pan/zoom.\n' ...
         'Swatches must hold a constant physical size and aspect ratio throughout.\n' ...
         'In figure 1 panel 2, the line span must be identical across all three rows.\n' ...
         'Set aa.debug = true and re-run to print the anchor order if placement is wrong.\n']);

function plotBackdrop()
    x = linspace(0, 2*pi, 100);
    plot(x, sin(x), '-', 'Color', [0.8 0.8 0.8]);
    xlim([0 2*pi]); ylim([-1.5 1.5]);
end
