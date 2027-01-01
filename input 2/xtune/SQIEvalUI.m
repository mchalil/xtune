classdef SQIEvalUI < EvalUI
    % Derived evaluation view for ECG Signal Quality Indices (mSQI, ModSpec, bSQI, and sub-indices)
    % with user-editable mSQI / bSQI thresholds, horizontal reference lines, and red alert borders.
    properties
        EdtMsqiThresh = [];
        EdtBsqiThresh = [];
        MsqiThresh = 0.2;
        BsqiThresh = 0.6;
    end
    
    methods
        function obj = SQIEvalUI(parentTab, engine, onLogCb)
            if nargin < 3, onLogCb = []; end
            obj@EvalUI(parentTab, engine, ...
                'Objective ECG Quality (Original vs. Noisy vs. Filtered)', ...
                'SQI Comparison', ...
                {'mSQI', 'bSQI', 'ModSp', 'basSQI', 'pliSQI', 'pSQI'}, ...
                onLogCb);
            obj.build();
            obj.build_threshold_controls();
        end
        
        function build_threshold_controls(obj)
            % Bottom row inside SQI tab: Editable threshold text boxes (defaults: 0.2 and 0.6)
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'mSQI Thresh:', 'FontWeight', 'bold', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.04 0.02 0.23 0.065], ...
                'HorizontalAlignment', 'right');
            
            obj.EdtMsqiThresh = uicontrol('Parent', obj.ParentTab, 'Style', 'edit', ...
                'String', sprintf('%.2f', obj.MsqiThresh), 'FontSize', 8, ...
                'BackgroundColor', [1 1 1], ...
                'Units', 'normalized', 'Position', [0.28 0.02 0.16 0.07], ...
                'Callback', @(~,~) obj.on_threshold_changed());
            
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'bSQI Thresh:', 'FontWeight', 'bold', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.50 0.02 0.23 0.065], ...
                'HorizontalAlignment', 'right');
            
            obj.EdtBsqiThresh = uicontrol('Parent', obj.ParentTab, 'Style', 'edit', ...
                'String', sprintf('%.2f', obj.BsqiThresh), 'FontSize', 8, ...
                'BackgroundColor', [1 1 1], ...
                'Units', 'normalized', 'Position', [0.74 0.02 0.16 0.07], ...
                'Callback', @(~,~) obj.on_threshold_changed());
        end
        
        function [mTh, bTh] = read_thresholds(obj)
            if ~isempty(obj.EdtMsqiThresh) && ishandle(obj.EdtMsqiThresh)
                valM = str2double(get(obj.EdtMsqiThresh, 'String'));
                if ~isnan(valM) && isfinite(valM)
                    if valM > 1, valM = valM / 100; end % Allow entering 20 or 0.20
                    obj.MsqiThresh = max(0, min(1, valM));
                end
                set(obj.EdtMsqiThresh, 'String', sprintf('%.2f', obj.MsqiThresh));
            end
            
            if ~isempty(obj.EdtBsqiThresh) && ishandle(obj.EdtBsqiThresh)
                valB = str2double(get(obj.EdtBsqiThresh, 'String'));
                if ~isnan(valB) && isfinite(valB)
                    obj.BsqiThresh = max(0, min(1, valB));
                end
                set(obj.EdtBsqiThresh, 'String', sprintf('%.2f', obj.BsqiThresh));
            end
            
            mTh = obj.MsqiThresh;
            bTh = obj.BsqiThresh;
        end
        
        function set_thresholds(obj, mTh, bTh)
            if nargin >= 2 && ~isempty(mTh)
                obj.MsqiThresh = max(0, min(1, mTh));
                if ~isempty(obj.EdtMsqiThresh) && ishandle(obj.EdtMsqiThresh)
                    set(obj.EdtMsqiThresh, 'String', sprintf('%.2f', obj.MsqiThresh));
                end
            end
            if nargin >= 3 && ~isempty(bTh)
                obj.BsqiThresh = max(0, min(1, bTh));
                if ~isempty(obj.EdtBsqiThresh) && ishandle(obj.EdtBsqiThresh)
                    set(obj.EdtBsqiThresh, 'String', sprintf('%.2f', obj.BsqiThresh));
                end
            end
        end
        
        function on_threshold_changed(obj)
            obj.read_thresholds();
            obj.refresh();
        end
        
        function res = evaluate_signals(obj, origSig, noisySig, filtSig)
            svc = obj.Engine.IO.ActiveService;
            [mTh, bTh] = obj.read_thresholds();
            
            sqi_orig  = svc.compute_sqi(origSig);
            sqi_noisy = svc.compute_sqi(noisySig);
            sqi_filt  = svc.compute_sqi(filtSig);
            qual      = svc.evaluate_quality(origSig, noisySig, filtSig);
            
            res.report = struct('Original', sqi_orig, 'Noisy', sqi_noisy, ...
                'Filtered', sqi_filt, 'Quality', qual, ...
                'Thresholds', struct('mSQI', mTh, 'bSQI', bTh));
            
            d_msqi = sqi_filt.mSQI - sqi_noisy.mSQI;
            d_bsqi = sqi_filt.bSQI - sqi_noisy.bSQI;
            
            res.origText  = sprintf('ORIGINAL\nmSQI: %.1f%%\nbSQI: %.2f', ...
                sqi_orig.ModSpec_mSQI, sqi_orig.bSQI);
            res.noisyText = sprintf('NOISY (I/O)\nmSQI: %.1f%%\nbSQI: %.2f', ...
                sqi_noisy.ModSpec_mSQI, sqi_noisy.bSQI);
            res.filtText  = sprintf('FILTERED\nmSQI: %.1f%%\nbSQI: %.2f', ...
                sqi_filt.ModSpec_mSQI, sqi_filt.bSQI);
            
            % Red border when mSQI (0-1 scale) or bSQI (0-1 scale) is below threshold
            redBorder = [0.90 0.15 0.15];
            
            if (sqi_orig.ModSpec_mSQI) < mTh || sqi_orig.bSQI < bTh
                res.origBorder = redBorder;
            else
                res.origBorder = [0.65 0.75 0.85];
            end
            
            if (sqi_noisy.ModSpec_mSQI) < mTh || sqi_noisy.bSQI < bTh
                res.noisyBorder = redBorder;
            else
                res.noisyBorder = [0.70 0.70 0.70];
            end
            
            filtBelow = ((sqi_filt.ModSpec_mSQI) < mTh) || (sqi_filt.bSQI < bTh);
            if filtBelow
                res.filtBorder = redBorder;
                res.filtColor  = [0.98 0.86 0.86];
            else
                res.filtBorder = [0.20 0.65 0.35];
                res.filtColor  = [0.82 0.95 0.85];
            end
            
            if isnan(qual.SNR_Gain_dB)
                snrStr = 'N/A';
            else
                snrStr = sprintf('%+.1f dB', qual.SNR_Gain_dB);
            end
            res.deltaText = sprintf('Gain vs Noisy: mSQI %+.1f%% | bSQI %+.2f | SNR: %s', ...
                d_msqi, d_bsqi, snrStr);
            
            res.tableLines = { ...
                sprintf('Metric       Orig    Noisy    Filt'), ...
                sprintf('--------------------------------'), ...
                sprintf('modSQI       %5.3f    %5.3f    %5.3f',  sqi_orig.ModSpec_mSQI, sqi_noisy.ModSpec_mSQI, sqi_filt.ModSpec_mSQI), ...
                sprintf('bSQI         %5.3f    %5.3f    %5.3f',  sqi_orig.bSQI, sqi_noisy.bSQI, sqi_filt.bSQI), ...
                sprintf('mSQI (%%)    %5.1f%%   %5.1f%%   %5.1f%%', sqi_orig.mSQI, sqi_noisy.mSQI, sqi_filt.mSQI), ...
                sprintf('basSQI       %5.3f    %5.3f    %5.3f',  sqi_orig.basSQI, sqi_noisy.basSQI, sqi_filt.basSQI), ...
                sprintf('pliSQI       %5.3f    %5.3f    %5.3f',  sqi_orig.pliSQI, sqi_noisy.pliSQI, sqi_filt.pliSQI), ...
                sprintf('pSQI         %5.3f    %5.3f    %5.3f',  sqi_orig.pSQI, sqi_noisy.pSQI, sqi_filt.pSQI), ...
                sprintf('Kurtosis     %5.2f    %5.2f    %5.2f',  sqi_orig.kSQI, sqi_noisy.kSQI, sqi_filt.kSQI), ...
                sprintf('Thresholds: modSQI>=%.2f | bSQI>=%.2f', mTh, bTh) ...
            };
            
            res.origBars  = [sqi_orig.mSQI/100,  sqi_orig.bSQI,  sqi_orig.ModSpec_mSQI,  sqi_orig.basSQI,  sqi_orig.pliSQI,  sqi_orig.pSQI];
            res.noisyBars = [sqi_noisy.mSQI/100, sqi_noisy.bSQI, sqi_noisy.ModSpec_mSQI, sqi_noisy.basSQI, sqi_noisy.pliSQI, sqi_noisy.pSQI];
            res.filtBars  = [sqi_filt.mSQI/100,  sqi_filt.bSQI,  sqi_filt.ModSpec_mSQI,  sqi_filt.basSQI,  sqi_filt.pliSQI,  sqi_filt.pSQI];
            
            % Horizontal reference lines on the SQI plot
            res.hLines = [ ...
                struct('Value', mTh, 'Color', [0.85 0.15 0.15], 'Style', '--', 'Label', sprintf('mSQI Th=%.2f', mTh)), ...
                struct('Value', bTh, 'Color', [0.55 0.10 0.75], 'Style', ':',  'Label', sprintf('bSQI Th=%.2f', bTh)) ...
            ];
        end
    end
end
