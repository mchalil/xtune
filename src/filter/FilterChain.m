classdef FilterChain < BaseFilter
    % Unified Composite FilterChain (Octave + MATLAB).
    % Supports both:
    %   chain = FilterChain('xtune_tuned_config.json');
    %   chain = FilterChain('ECG_Preproc_Pipeline', 360, 'series');
    properties
        Stages = {};
        Mode = 'series';
        Config = struct();
    end
    
    methods
        function obj = FilterChain(jsonOrName, fs, mode)
            if nargin < 2 || isempty(fs),   fs = 360; end
            if nargin < 3 || isempty(mode), mode = 'series'; end
            obj@BaseFilter('FilterChain', fs, true, true);
            obj.Mode = mode;
            
            if nargin >= 1 && ischar(jsonOrName)
                if exist(jsonOrName, 'file') == 2
                    obj.load_from_json(jsonOrName);
                else
                    obj.Name = jsonOrName;
                end
            end
        end
        
        function load_from_json(obj, jsonFile)
            fid = fopen(jsonFile, 'r');
            if fid < 0
                error('FilterChain:FileNotFound', 'Cannot open JSON file: %s', jsonFile);
            end
            rawText = fread(fid, '*char')';
            fclose(fid);
            
            cfg = jsondecode(rawText);
            obj.Config = cfg;
            
            if isfield(cfg, 'Fs') && ~isempty(cfg.Fs)
                obj.Fs = cfg.Fs;
            end
            if isfield(cfg, 'Pipeline') && isfield(cfg.Pipeline, 'Mode')
                obj.Mode = cfg.Pipeline.Mode;
            end
            
            obj.Stages = {};
            if ~isfield(cfg, 'Pipeline') || ~isfield(cfg.Pipeline, 'Stages')
                return;
            end
            
            rawStages = cfg.Pipeline.Stages;
            if isstruct(rawStages)
                numStg = numel(rawStages);
                stgCell = cell(1, numStg);
                for k = 1:numStg, stgCell{k} = rawStages(k); end
            else
                stgCell = rawStages;
                numStg = length(stgCell);
            end
            
            for i = 1:numStg
                s = stgCell{i};
                cls = '';
                if isfield(s, 'Class'), cls = s.Class; end
                
                switch cls
                    case 'MAFilter'
                        flt = MAFilter(s, obj.Fs);
                    case 'FIRFilter'
                        flt = FIRFilter(s, obj.Fs);
                    case 'SGolFilter'
                        flt = SGolFilter(s, obj.Fs);
                    otherwise
                        warning('FilterChain:UnknownStage', 'Skipping unsupported filter class: %s', cls);
                        continue;
                end
                obj.add_stage(flt);
            end
        end
        
        function add_stage(obj, flt)
            if ~isa(flt, 'BaseFilter')
                error('FilterChain:InvalidStage', 'Stage must inherit from BaseFilter.');
            end
            flt.Fs = obj.Fs;
            flt.design();
            obj.Stages{end + 1} = flt;
        end
        
        function addStage(obj, flt)
            obj.add_stage(flt);
        end
        
        function design(obj)
            for i = 1:length(obj.Stages)
                obj.Stages{i}.Fs = obj.Fs;
                obj.Stages{i}.design();
            end
        end
        
                function fig = viewFreqResponse(obj, maxFreqHz, nfft, targetAx)
            % Dual-Y-axis Bode plot: Magnitude (dB, left) & Phase (deg, right)
            % Compatible with both MATLAB (yyaxis) and GNU Octave (plotyy).
            if nargin < 2 || isempty(maxFreqHz), maxFreqHz = min(100, obj.Fs / 2); end
            if nargin < 3 || isempty(nfft),      nfft = 2048; end
            
            [H_tot, f] = obj.freqResponse(nfft);
            mag_tot = 20 * log10(abs(H_tot) + eps);
            phs_tot = unwrap(angle(H_tot)) * (180 / pi);
            
            if nargin >= 4 && ~isempty(targetAx) && ishandle(targetAx)
                ax = targetAx;
                fig = ancestor(ax, 'figure');
            else
                fig = figure('Name', sprintf('%s - Frequency Response', obj.Name), ...
                    'NumberTitle', 'off', 'Color', 'w');
                ax = axes('Parent', fig);
            end
            
            if exist('yyaxis', 'builtin') || exist('yyaxis', 'file')
                % MATLAB dual-Y-axis path
                yyaxis(ax, 'left');
                plot(ax, f, mag_tot, 'b', 'LineWidth', 1.8, 'DisplayName', 'Composite Mag (dB)');
                hold(ax, 'on');
                colors = lines(max(1, length(obj.Stages)));
                for i = 1:length(obj.Stages)
                    stg = obj.Stages{i};
                    [H_i, ~] = stg.freqResponse(nfft);
                    statusTag = 'ON';
                    if ~stg.Enabled, statusTag = 'BYPASSED'; end
                    plot(ax, f, 20 * log10(abs(H_i) + eps), '--', ...
                        'Color', colors(i, :), 'LineWidth', 1.0, ...
                        'DisplayName', sprintf('%s (%s)', stg.Name, statusTag));
                end
                hold(ax, 'off');
                ylim(ax, [-80, 10]);
                ylabel(ax, 'Magnitude (dB)');
                
                yyaxis(ax, 'right');
                plot(ax, f, phs_tot, ':', 'Color', [0.45 0.45 0.45], ...
                    'LineWidth', 1.3, 'DisplayName', 'Composite Phase (deg)');
                ylabel(ax, 'Phase (deg)');
                
                grid(ax, 'on');
                xlim(ax, [0, maxFreqHz]);
                xlabel(ax, 'Frequency (Hz)');
                title(ax, sprintf('%s Frequency Response (Fs = %d Hz)', obj.Name, obj.Fs));
                legend(ax, 'Location', 'southwest');
            else
                % GNU Octave dual-Y-axis path via plotyy
                [axH, hMag, hPhs] = plotyy(ax, f, mag_tot, f, phs_tot);
                set(hMag, 'Color', 'b', 'LineWidth', 1.8);
                set(hPhs, 'Color', [0.45 0.45 0.45], 'LineStyle', ':', 'LineWidth', 1.3);
                
                hold(axH(1), 'on');
                colors = lines(max(1, length(obj.Stages)));
                legHandles = [hMag];
                legNames = {'Composite Mag (dB)'};
                for i = 1:length(obj.Stages)
                    stg = obj.Stages{i};
                    [H_i, ~] = stg.freqResponse(nfft);
                    statusTag = 'ON';
                    if ~stg.Enabled, statusTag = 'BYPASSED'; end
                    hStg = plot(axH(1), f, 20 * log10(abs(H_i) + eps), '--', ...
                        'Color', colors(i, :), 'LineWidth', 1.0);
                    legHandles(end + 1) = hStg; %#ok<AGROW>
                    legNames{end + 1} = sprintf('%s (%s)', stg.Name, statusTag); %#ok<AGROW>
                end
                legHandles(end + 1) = hPhs;
                legNames{end + 1} = 'Composite Phase (deg)';
                hold(axH(1), 'off');
                
                grid(axH(1), 'on');
                set(axH(1), 'XLim', [0, maxFreqHz], 'YLim', [-80, 10]);
                set(axH(2), 'XLim', [0, maxFreqHz]);
                ylabel(axH(1), 'Magnitude (dB)');
                ylabel(axH(2), 'Phase (deg)');
                xlabel(axH(1), 'Frequency (Hz)');
                title(axH(1), sprintf('%s Frequency Response (Fs = %d Hz)', obj.Name, obj.Fs));
                legend(axH(1), legHandles, legNames, 'Location', 'southwest');
            end
        end


    end
    
    methods (Access = protected)
        function y = filterImpl(obj, x)
            if isempty(obj.Stages)
                y = x;
                return;
            end
            
            if strcmpi(obj.Mode, 'parallel')
                y = zeros(size(x));
                activeCount = 0;
                for i = 1:length(obj.Stages)
                    if obj.Stages{i}.Enabled
                        y = y + obj.Stages{i}.apply(x);
                        activeCount = activeCount + 1;
                    end
                end
                if activeCount == 0, y = x; end
            else
                y = x;
                for i = 1:length(obj.Stages)
                    y = obj.Stages{i}.apply(y);
                end
            end
        end
        
        function H = freqzImpl(obj, f)
            nfft = length(f);
            if isempty(obj.Stages)
                H = ones(size(f));
                return;
            end
            
            if strcmpi(obj.Mode, 'parallel')
                H = zeros(size(f));
                activeCount = 0;
                for i = 1:length(obj.Stages)
                    if obj.Stages{i}.Enabled
                        H = H + obj.Stages{i}.freqResponse(nfft);
                        activeCount = activeCount + 1;
                    end
                end
                if activeCount == 0, H = ones(size(f)); end
            else
                H = ones(size(f));
                for i = 1:length(obj.Stages)
                    H = H .* obj.Stages{i}.freqResponse(nfft);
                end
            end
        end
    end
end
