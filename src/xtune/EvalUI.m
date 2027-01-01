classdef EvalUI < handle
    % Base UI view for 3-way objective signal evaluation (Original vs. Noisy vs. Filtered).
    properties
        ParentTab = [];
        Engine = [];
        TitleText = 'Objective Signal Evaluation';
        ChartTitle = 'Component Comparison';
        TickLabels = {'M1', 'M2', 'M3', 'M4', 'M5'};
        OnLogCallback = [];
        LastReport = [];
        
        PnlOrigCard = [];
        PnlNoisyCard = [];
        PnlFiltCard = [];
        LblOrigCard = [];
        LblNoisyCard = [];
        LblFiltCard = [];
        LblDelta = [];
        
        AxBar = [];
        BarOrig = [];
        BarNoisy = [];
        BarFilt = [];
        LineThresh1 = [];
        LineThresh2 = [];
        TxtThresh1 = [];
        TxtThresh2 = [];
    end
    
    methods
        function obj = EvalUI(parentTab, engine, titleText, chartTitle, tickLabels, onLogCb)
            obj.ParentTab = parentTab;
            obj.Engine = engine;
            if nargin > 2 && ~isempty(titleText),  obj.TitleText = titleText; end
            if nargin > 3 && ~isempty(chartTitle), obj.ChartTitle = chartTitle; end
            if nargin > 4 && ~isempty(tickLabels), obj.TickLabels = tickLabels; end
            if nargin > 5, obj.OnLogCallback = onLogCb; end
        end
        
        function build(obj)
            nBars = length(obj.TickLabels);
            
            % Top Status / Delta Banner
            obj.LblDelta = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'Click "Run" below after tuning parameters.', ...
                'FontWeight', 'bold', 'FontSize', 8, ...
                'Units', 'normalized', 'Position', [0.03 0.91 0.94 0.06], ...
                'HorizontalAlignment', 'left');
            
            % Three Framed Summary Cards (Outer text frame provides a guaranteed 3px border on Qt)
            obj.PnlOrigCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '', 'BackgroundColor', [0.65 0.75 0.85], ...
                'Units', 'normalized', 'Position', [0.03 0.74 0.30 0.16]);
            obj.LblOrigCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('ORIGINAL\nmSQI: --\nbSQI: --'), ...
                'FontWeight', 'bold', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.036 0.748 0.288 0.144], ...
                'BackgroundColor', [0.90 0.94 0.99]);
            
            obj.PnlNoisyCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '', 'BackgroundColor', [0.70 0.70 0.70], ...
                'Units', 'normalized', 'Position', [0.35 0.74 0.30 0.16]);
            obj.LblNoisyCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('NOISY (I/O)\nmSQI: --\nbSQI: --'), ...
                'FontWeight', 'bold', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.356 0.748 0.288 0.144], ...
                'BackgroundColor', [0.92 0.92 0.92]);
            
            obj.PnlFiltCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '', 'BackgroundColor', [0.20 0.65 0.35], ...
                'Units', 'normalized', 'Position', [0.67 0.74 0.30 0.16]);
            obj.LblFiltCard = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('FILTERED\nmSQI: --\nbSQI: --'), ...
                'FontWeight', 'bold', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.676 0.748 0.288 0.144], ...
                'BackgroundColor', [0.85 0.95 0.88]);
            
            % Pre-create 3-Series Grouped Bar Chart & Horizontal Threshold Lines once
            obj.AxBar = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.12 0.18 0.83 0.51], 'FontSize', 8);
            
            x = 1:nBars;
            z = zeros(1, nBars);
            obj.BarOrig  = bar(obj.AxBar, x - 0.24, z, 0.22, 'FaceColor', [0.30 0.65 0.40]);
            hold(obj.AxBar, 'on');
            obj.BarNoisy = bar(obj.AxBar, x,        z, 0.22, 'FaceColor', [0.72 0.72 0.72]);
            obj.BarFilt  = bar(obj.AxBar, x + 0.24, z, 0.22, 'FaceColor', [0.15 0.45 0.85]);
            
            obj.LineThresh1 = line('Parent', obj.AxBar, 'XData', [0.4, nBars + 0.6], ...
                'YData', [0.2, 0.2], 'Color', [0.85 0.15 0.15], 'LineStyle', '--', 'LineWidth', 1.4);
            obj.LineThresh2 = line('Parent', obj.AxBar, 'XData', [0.4, nBars + 0.6], ...
                'YData', [0.6, 0.6], 'Color', [0.55 0.10 0.75], 'LineStyle', ':', 'LineWidth', 1.4);
            obj.TxtThresh1 = text(obj.AxBar, nBars + 0.55, 0.23, 'mSQI Th=0.20', ...
                'Color', [0.85 0.15 0.15], 'FontSize', 7, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
            obj.TxtThresh2 = text(obj.AxBar, nBars + 0.55, 0.63, 'bSQI Th=0.60', ...
                'Color', [0.55 0.10 0.75], 'FontSize', 7, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
            hold(obj.AxBar, 'off');
            
            grid(obj.AxBar, 'on');
            set(obj.AxBar, 'XLim', [0.4, nBars + 0.6], 'YLim', [0, 1.25], ...
                'XLimMode', 'manual', 'YLimMode', 'manual', ...
                'XTick', x, 'XTickLabel', obj.TickLabels);
            ylabel(obj.AxBar, 'Score (0 - 1)');
            title(obj.AxBar, [obj.ChartTitle ' (Green=Orig, Gray=Noisy, Blue=Filt)']);
        end
        
        function write_log(obj, level, msg)
            if ~isempty(obj.OnLogCallback)
                obj.OnLogCallback(level, msg);
            end
        end
        
        function mark_stale(obj)
            if ~isempty(obj.LblDelta) && ishandle(obj.LblDelta)
                set(obj.LblDelta, 'String', 'Params changed — click "Run" below.');
            end
        end
        
        function res = evaluate_signals(obj, origSig, noisySig, filtSig)
            nBars = length(obj.TickLabels);
            res.origText    = sprintf('ORIGINAL\nN/A');
            res.noisyText   = sprintf('NOISY (I/O)\nN/A');
            res.filtText    = sprintf('FILTERED\nN/A');
            res.filtColor   = [0.92 0.92 0.92];
            res.origBorder  = [0.75 0.78 0.82];
            res.noisyBorder = [0.75 0.75 0.75];
            res.filtBorder  = [0.70 0.82 0.74];
            res.deltaText   = 'No evaluation metrics defined.';
            res.tableLines  = {};
            res.origBars    = zeros(1, nBars);
            res.noisyBars   = zeros(1, nBars);
            res.filtBars    = zeros(1, nBars);
            res.hLines      = [];
            res.report      = struct();
        end
        
        function refresh(obj)
            io = obj.Engine.IO;
            if isempty(io.RawSignal) || isempty(obj.Engine.ProcessedSignal)
                return;
            end
            
            origSig = io.BaseSignal;
            if isempty(origSig), origSig = io.RawSignal; end
            noisySig = io.RawSignal;
            filtSig  = obj.Engine.ProcessedSignal;
            
            res = obj.evaluate_signals(origSig, noisySig, filtSig);
            if isfield(res, 'report')
                obj.LastReport = res.report;
            end
            
            set(obj.LblOrigCard,  'String', res.origText);
            set(obj.LblNoisyCard, 'String', res.noisyText);
            set(obj.LblFiltCard,  'String', res.filtText, 'BackgroundColor', res.filtColor);
            set(obj.LblDelta,     'String', res.deltaText);
            
            if isfield(res, 'origBorder'),  set(obj.PnlOrigCard,  'BackgroundColor', res.origBorder);  end
            if isfield(res, 'noisyBorder'), set(obj.PnlNoisyCard, 'BackgroundColor', res.noisyBorder); end
            if isfield(res, 'filtBorder'),  set(obj.PnlFiltCard,  'BackgroundColor', res.filtBorder);  end
            
            if isfield(res, 'tableLines') && ~isempty(res.tableLines)
                obj.write_log('EVAL', res.tableLines);
            end
            
            % Update pre-created bar series & threshold lines in place
            set(obj.BarOrig,  'YData', res.origBars);
            set(obj.BarNoisy, 'YData', res.noisyBars);
            set(obj.BarFilt,  'YData', res.filtBars);
            
            if isfield(res, 'hLines') && length(res.hLines) >= 2
                hl1 = res.hLines(1);
                hl2 = res.hLines(2);
                set(obj.LineThresh1, 'YData', [hl1.Value, hl1.Value], 'Color', hl1.Color, 'LineStyle', hl1.Style);
                set(obj.TxtThresh1,  'Position', [length(obj.TickLabels) + 0.55, hl1.Value + 0.03, 0], ...
                    'String', hl1.Label, 'Color', hl1.Color);
                set(obj.LineThresh2, 'YData', [hl2.Value, hl2.Value], 'Color', hl2.Color, 'LineStyle', hl2.Style);
                set(obj.TxtThresh2,  'Position', [length(obj.TickLabels) + 0.55, hl2.Value + 0.03, 0], ...
                    'String', hl2.Label, 'Color', hl2.Color);
            end
        end
    end
end
