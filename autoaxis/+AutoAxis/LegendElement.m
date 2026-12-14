classdef LegendElement
% Builders for the plot elements ("swatches") drawn beside each label by
% AutoAxis.addCustomLegend.
%
% Each static method returns a closure that addCustomLegend calls once per legend entry:
%
%   fn(label, axh)          or          fn(label, axh, color)
%
% addCustomLegend picks the arity from nargin(fn), so a hand-written two-argument callback
% works just as well as these builders, which declare three so they can inherit the entry's
% color. The closure draws its handles into axh and returns either a plain graphics handle
% vector, or a struct array declaring the target geometry:
%
%   h                   graphics handle
%   widthFrac           target width  as a fraction of elementSize; NaN to leave unanchored
%   heightFrac          target height as a fraction of elementSize; NaN to leave unanchored
%   markerDiameterFrac  target marker diameter as a fraction of elementSize; NaN if no marker
%   centerOnRoot        center this handle on the entry's first handle
%
% A plain handle vector instead makes addCustomLegend measure the handles and scale the
% group to elementSize preserving its aspect ratio. The struct form skips measurement, so
% the geometry is exact and independent of whatever throwaway coordinates were drawn at.
%
% All targets end up as absolute-cm anchors, which is what keeps the swatches at a constant
% physical size as the figure is resized or the axis limits change. See
% notes/anchor-machinery.md.
%
% The line-and-marker builders deliberately split the line and the marker into two handles
% rather than using a single line with MarkerIndices: LocationCurrent.queryPosition pads a
% line's bounding box by half the marker diameter at BOTH ends regardless of MarkerIndices,
% so a one-handle swatch would measure (span + diameter) wide and a width anchor would leave
% the segment short by the marker diameter.

    methods(Static)
        function fn = lineSegment(varargin)
            % A plain line segment spanning the full element width.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('lineWidth', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('lineStyle', '-', @isstringlike);
            p.addParameter('widthFrac', 1, @isscalar);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildLine(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function fn = marker(varargin)
            % A single marker, filling the element box.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('marker', 'o', @isstringlike);
            p.addParameter('markerFaceColor', [], @(x) true);
            p.addParameter('markerEdgeColor', 'none', @(x) true);
            p.addParameter('markerDiameterFrac', 1, @isscalar);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('markerSize', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildMarker(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function fn = lineWithMarker(varargin)
            % A line segment spanning the full element width, carrying one centered marker
            % sized to markerSizeFraction of the element size.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('lineWidth', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('lineStyle', '-', @isstringlike);
            p.addParameter('marker', 'o', @isstringlike);
            p.addParameter('markerFaceColor', [], @(x) true);
            p.addParameter('markerEdgeColor', 'none', @(x) true);
            p.addParameter('markerSizeFraction', 0.5, @isscalar);
            p.addParameter('intervalColor', [], @(x) true);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('markerSize', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildLineWithMarker(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function fn = markerWithInterval(varargin)
            % A horizontal interval / CI whisker spanning the full element width, with a
            % centered marker at the point estimate. Same construction as lineWithMarker;
            % the separate name documents intent and defaults the whisker color.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('marker', 'o', @isstringlike);
            p.addParameter('markerFaceColor', [], @(x) true);
            p.addParameter('markerEdgeColor', 'none', @(x) true);
            p.addParameter('markerSizeFraction', 0.5, @isscalar);
            p.addParameter('intervalColor', [], @(x) true);
            p.addParameter('lineWidth', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('lineStyle', '-', @isstringlike);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('markerSize', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildLineWithMarker(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function fn = band(varargin)
            % A filled rectangle, e.g. a shaded confidence band.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('alpha', 1, @isscalar);
            p.addParameter('edgeColor', 'none', @(x) true);
            p.addParameter('widthFrac', 1, @isscalar);
            p.addParameter('heightFrac', 0.6, @isscalar);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildBand(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function fn = bandWithLine(varargin)
            % A filled rectangle with a line through its center, e.g. a mean trace with its
            % confidence band.
            p = inputParser();
            p.addParameter('color', [], @(x) true);
            p.addParameter('bandColor', [], @(x) true);
            p.addParameter('alpha', 0.3, @isscalar);
            p.addParameter('edgeColor', 'none', @(x) true);
            p.addParameter('lineWidth', [], @(x) isempty(x) || isscalar(x));
            p.addParameter('lineStyle', '-', @isstringlike);
            p.addParameter('widthFrac', 1, @isscalar);
            p.addParameter('heightFrac', 0.6, @isscalar);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});
            r = p.Results;

            fn = @(label, axh, color) AutoAxis.LegendElement.buildBandWithLine(axh, ...
                AutoAxis.LegendElement.pickColor(r.color, color), r);
        end

        function s = spec(h, varargin)
            % Build one element-spec struct. Exposed so hand-written callbacks can declare
            % their geometry the same way the builders do.
            p = inputParser();
            p.addParameter('widthFrac', NaN, @isscalar);
            p.addParameter('heightFrac', NaN, @isscalar);
            p.addParameter('markerDiameterFrac', NaN, @isscalar);
            p.addParameter('centerOnRoot', true, @islogical);
            p.addParameter('resize', "clamp", @(x) islogical(x) && isscalar(x) || ...
                (AutoAxis.LegendElement.isStringy(x) && strcmp(string(x), "clamp")));
            p.addParameter('offsetX', 0, @isscalar);
            p.addParameter('offsetY', 0, @isscalar);
            p.parse(varargin{:});

            % offsetX/offsetY nudge the swatch in cm from where the anchors would otherwise
            % place it: +X right, +Y up, flipped automatically on a reversed axis. Entry
            % level rather than per handle (read from the entry's first spec), since the
            % whole swatch moves together. For optically centering a glyph whose ink sits
            % off center in its bounding box.

            % resize applies only to measured (raw-handle) entries, where the drawn size
            % is real and may or may not be what the caller wants:
            %   "clamp" (default) - shrink to elementSize only if larger, else leave alone
            %   false             - never rescale, keep the drawn size whatever it is
            %   true              - always normalize to elementSize, growing or shrinking
            % It is ignored when widthFrac/heightFrac/markerDiameterFrac are given, since
            % those declare the geometry outright.
            % A vector h is for annotating a whole measured group, e.g.
            % spec(hVec, resize=false). The fracs are per-handle targets with no group
            % meaning -- replicating widthFrac=1 across a vector would make EACH handle
            % elementSize wide rather than the group -- so refuse that combination rather
            % than silently produce it.
            if ~isscalar(h) && any(~isnan([p.Results.widthFrac, p.Results.heightFrac, ...
                    p.Results.markerDiameterFrac]))
                error('AutoAxis:LegendElementSpecFracVector', ...
                    ['spec() got %d handles together with a width/height/markerDiameter ' ...
                     'fraction. Those are per-handle targets, so call spec() once per ' ...
                     'handle and concatenate. A handle vector is only for group-level ' ...
                     'annotation such as resize.'], numel(h));
            end

            % num2cell so a vector h yields one struct per handle. Passing the array
            % directly would put the whole vector in a single .h field, which every
            % consumer here assumes is scalar.
            s = struct('h', num2cell(h(:)), ...
                'widthFrac', p.Results.widthFrac, ...
                'heightFrac', p.Results.heightFrac, ...
                'markerDiameterFrac', p.Results.markerDiameterFrac, ...
                'centerOnRoot', p.Results.centerOnRoot, ...
                'resize', p.Results.resize, ...
                'offsetX', p.Results.offsetX, ...
                'offsetY', p.Results.offsetY);
        end

        function tf = isStringy(x)
            tf = ischar(x) || isstring(x);
        end

        function frac = applyMarkerSize(hm, r, fracDefault)
            % An explicit markerSize is in points, i.e. already a physical size the caller
            % chose, so set it on the handle and leave it unanchored - exactly how a raw
            % marker and LineWidth are treated. Returning NaN suppresses the MarkerDiameter
            % anchor, so the marker holds that size regardless of elementSize. Without it,
            % the elementSize-relative fraction applies and the marker scales with the
            % legend.
            frac = fracDefault;
            if isfield(r, 'markerSize') && ~isempty(r.markerSize)
                hm.MarkerSize = r.markerSize;
                frac = NaN;
            end
        end

        function prepare(h, axh)
            % Make a handle safe to use as a legend swatch: keep it out of the limit
            % computation, let it draw outside the axis, and keep it out of MATLAB's own
            % legend. addCustomLegend applies this to caller-supplied handles too.
            for i = 1:numel(h)
                hi = h(i);
                if isprop(hi, 'XLimInclude'), hi.XLimInclude = 'off'; end
                if isprop(hi, 'YLimInclude'), hi.YLimInclude = 'off'; end
                if isprop(hi, 'Clipping'), hi.Clipping = 'off'; end
                if nargin >= 2 && ~isempty(axh) && isprop(hi, 'Parent') && ~isequal(hi.Parent, axh)
                    hi.Parent = axh;
                end
            end
            AutoAxis.hideInLegend(h);
        end

        function [x0, y0, w, h] = referenceBox(axh)
            % A small, non-degenerate box in the current data coordinates to draw into.
            % Anchors move and resize the swatch afterwards, so this only has to avoid
            % degeneracy and look sane before the first update().
            xl = get(axh, 'XLim');
            yl = get(axh, 'YLim');
            w = diff(xl) * 0.05;
            h = diff(yl) * 0.05;
            x0 = xl(1);
            y0 = yl(1);
        end

        function c = pickColor(explicit, fallback)
            % Builder-supplied color wins; otherwise the color addCustomLegend passes for
            % this entry; otherwise black.
            if ~isempty(explicit)
                c = explicit;
            elseif nargin >= 2 && ~isempty(fallback)
                c = fallback;
            else
                c = [0 0 0];
            end
        end
    end

    methods(Static, Hidden)
        % Called from the closures returned above. Public rather than private because
        % the closures resolve these names at invocation time, outside the class scope.
        function s = buildLine(axh, c, r)
            import AutoAxis.LegendElement;
            [x0, y0, w, ~] = LegendElement.referenceBox(axh);

            hl = line([x0 x0+w], [y0 y0], 'Parent', axh, 'Color', c, ...
                'LineStyle', char(r.lineStyle), 'Marker', 'none');
            if ~isempty(r.lineWidth), hl.LineWidth = r.lineWidth; end
            LegendElement.prepare(hl, axh);

            s = LegendElement.spec(hl, 'widthFrac', r.widthFrac, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY);
        end

        function s = buildMarker(axh, c, r)
            import AutoAxis.LegendElement;
            [x0, y0, w, ~] = LegendElement.referenceBox(axh);

            faceColor = r.markerFaceColor;
            if isempty(faceColor), faceColor = c; end

            hm = line(x0 + w/2, y0, 'Parent', axh, 'Color', c, 'LineStyle', 'none', ...
                'Marker', char(r.marker), 'MarkerFaceColor', faceColor, ...
                'MarkerEdgeColor', r.markerEdgeColor);
            frac = LegendElement.applyMarkerSize(hm, r, r.markerDiameterFrac);
            LegendElement.prepare(hm, axh);

            s = LegendElement.spec(hm, 'markerDiameterFrac', frac, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY);
        end

        function s = buildLineWithMarker(axh, c, r)
            % Two handles on purpose: a marker-free line whose width anchor is exact, plus
            % a single-point marker sized independently via MarkerDiameter. See class help.
            import AutoAxis.LegendElement;
            [x0, y0, w, ~] = LegendElement.referenceBox(axh);

            lineColor = c;
            if ~isempty(r.intervalColor)
                lineColor = r.intervalColor;
            end

            faceColor = r.markerFaceColor;
            if isempty(faceColor), faceColor = c; end

            hl = line([x0 x0+w], [y0 y0], 'Parent', axh, 'Color', lineColor, ...
                'LineStyle', char(r.lineStyle), 'Marker', 'none');
            if ~isempty(r.lineWidth), hl.LineWidth = r.lineWidth; end

            hm = line(x0 + w/2, y0, 'Parent', axh, 'Color', c, 'LineStyle', 'none', ...
                'Marker', char(r.marker), 'MarkerFaceColor', faceColor, ...
                'MarkerEdgeColor', r.markerEdgeColor);

            frac = LegendElement.applyMarkerSize(hm, r, r.markerSizeFraction);
            LegendElement.prepare([hl; hm], axh);

            s = [LegendElement.spec(hl, 'widthFrac', 1, 'centerOnRoot', false, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY); ...
                 LegendElement.spec(hm, 'markerDiameterFrac', frac, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY)];
        end

        function s = buildBand(axh, c, r)
            import AutoAxis.LegendElement;
            [x0, y0, w, h] = LegendElement.referenceBox(axh);

            hp = patch('Vertices', [x0 y0; x0+w y0; x0+w y0+h; x0 y0+h], 'Faces', [1 2 3 4], ...
                'Parent', axh, 'FaceColor', c, 'FaceAlpha', r.alpha, 'EdgeColor', r.edgeColor);
            LegendElement.prepare(hp, axh);

            s = LegendElement.spec(hp, 'widthFrac', r.widthFrac, 'heightFrac', r.heightFrac, ...
                'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY);
        end

        function s = buildBandWithLine(axh, c, r)
            import AutoAxis.LegendElement;
            [x0, y0, w, h] = LegendElement.referenceBox(axh);

            bandColor = r.bandColor;
            if isempty(bandColor), bandColor = c; end

            hp = patch('Vertices', [x0 y0; x0+w y0; x0+w y0+h; x0 y0+h], 'Faces', [1 2 3 4], ...
                'Parent', axh, 'FaceColor', bandColor, 'FaceAlpha', r.alpha, ...
                'EdgeColor', r.edgeColor);

            hl = line([x0 x0+w], [y0+h/2 y0+h/2], 'Parent', axh, 'Color', c, ...
                'LineStyle', char(r.lineStyle), 'Marker', 'none');
            if ~isempty(r.lineWidth), hl.LineWidth = r.lineWidth; end

            LegendElement.prepare([hp; hl], axh);

            s = [LegendElement.spec(hp, 'widthFrac', r.widthFrac, 'heightFrac', r.heightFrac, ...
                    'centerOnRoot', false, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY); ...
                 LegendElement.spec(hl, 'widthFrac', r.widthFrac, 'resize', r.resize, 'offsetX', r.offsetX, 'offsetY', r.offsetY)];
        end
    end
end
