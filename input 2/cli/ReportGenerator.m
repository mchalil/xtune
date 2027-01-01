classdef ReportGenerator < handle
    % Dedicated 3-way SQI evaluator, artifact tag builder, and formatted .txt report generator.
    properties
        Fs = 360;
        MsqiThresh = 0.20;
        BsqiThresh = 0.60;
    end
    
    methods
        function obj = ReportGenerator(fs, msqiThresh, bsqiThresh)
            if nargin >= 1 && ~isempty(fs),         obj.Fs = fs; end
            if nargin >= 2 && ~isempty(msqiThresh), obj.MsqiThresh = msqiThresh; end
            if nargin >= 3 && ~isempty(bsqiThresh), obj.BsqiThresh = bsqiThresh; end
        end
        
        function tag = build_tag(~, jsonFile, dataSource, noiseOverrides)
            if nargin < 4, noiseOverrides = struct(); end
            [~, jBase, ~] = fileparts(jsonFile);
            jBase = regexprep(jBase, '[^a-zA-Z0-9_-]', '_');
            
            if isnumeric(dataSource) && isscalar(dataSource)
                dStr = num2str(dataSource);
            else
                dStr = char(dataSource);
            end
            if exist(dStr, 'file') == 2
                [~, dBase, ~] = fileparts(dStr);
            else
                dBase = regexprep(strtrim(dStr), '^mitdb[:/]', '', 'ignorecase');
            end
            dBase = regexprep(dBase, '[^a-zA-Z0-9_-]', '_');
            
            tag = sprintf('%s_%s', jBase, dBase);
            
            flds = fieldnames(noiseOverrides);
            if ~isempty(flds)
                parts = cell(1, length(flds));
                for k = 1:length(flds)
                    fn = flds{k};
                    val = noiseOverrides.(fn);
                    valStr = strrep(sprintf('%g', val), '.', 'p');
                    valStr = strrep(valStr, '-', 'm');
                    parts{k} = sprintf('%s%s', fn, valStr);
                end
                tag = sprintf('%s_%s', tag, strjoin(parts, '_'));
            end
        end
        
        function report = generate(obj, chain, origSig, noisySig, filtSig, srcLabel, catLabel, noiseInfo, reportFile)
            obj.Fs = chain.Fs;
            svc = BaseECGService(obj.Fs);
            
            sqi_orig  = svc.compute_sqi(origSig);
            sqi_noisy = svc.compute_sqi(noisySig);
            sqi_filt  = svc.compute_sqi(filtSig);
            qual      = svc.evaluate_quality(origSig, noisySig, filtSig);
            
            if isfield(chain.Config, 'SQI') && isfield(chain.Config.SQI, 'Thresholds')
                th = chain.Config.SQI.Thresholds;
                if isfield(th, 'mSQI'), obj.MsqiThresh = th.mSQI; end
                if isfield(th, 'bSQI'), obj.BsqiThresh = th.bSQI; end
            end
            
            d_msqi = sqi_filt.mSQI - sqi_noisy.mSQI;
            d_bsqi = sqi_filt.bSQI - sqi_noisy.bSQI;
            if isnan(qual.SNR_Gain_dB)
                snrStr = 'N/A';
            else
                snrStr = sprintf('%+.1f dB', qual.SNR_Gain_dB);
            end
            
            passFlag = ((sqi_filt.mSQI / 100) >= obj.MsqiThresh) && (sqi_filt.bSQI >= obj.BsqiThresh);
            if passFlag
                statusStr = 'PASS (Above Thresholds)';
            else
                statusStr = 'ALERT (Below Threshold)';
            end
            
            noiseSourceTag = 'From JSON';
            if noiseInfo.Overridden
                noiseSourceTag = 'CLI Override';
            end
            
            ts = datestr(now, 'HH:MM:SS');
            lines = { ...
                sprintf('[%s] [INFO] Source: %s | Fs=%d Hz | N=%d', ts, srcLabel, chain.Fs, length(noisySig)), ...
                sprintf('[%s] [INFO] Category: %s', ts, catLabel), ...
                sprintf('[%s] [INFO] Noise (%s): DC=%.2fmV | Wander=%.2fmV@%.2fHz | Hum=%.2fmV@%dHz | AWGN=%.3fmV', ...
                    ts, noiseSourceTag, noiseInfo.DCOffset, noiseInfo.BaselineWanderAmp, ...
                    noiseInfo.WanderFreqHz, noiseInfo.PowerlineAmp, round(noiseInfo.PowerlineNoiseFreq), ...
                    noiseInfo.WhiteNoiseAmp), ...
                sprintf('[%s] [INFO] Pipeline Mode: %s | Stages: %d', ts, chain.Mode, length(chain.Stages)) ...
            };
            
            for i = 1:length(chain.Stages)
                stg = chain.Stages{i};
                stTag = 'ENABLED';
                if ~stg.Enabled, stTag = 'BYPASSED'; end
                lines{end+1} = sprintf('[%s] [INFO]   Stage %d: %-14s [%s]', ts, i, stg.Name, stTag); %#ok<AGROW>
            end
            
            evalLines = { ...
                sprintf('Metric     Orig    Noisy    Filt'), ...
                sprintf('--------------------------------'), ...
                sprintf('mSQI (%%)  %5.1f%%   %5.1f%%   %5.1f%%', sqi_orig.mSQI, sqi_noisy.mSQI, sqi_filt.mSQI), ...
                sprintf('bSQI      %5.3f    %5.3f    %5.3f',  sqi_orig.bSQI, sqi_noisy.bSQI, sqi_filt.bSQI), ...
                sprintf('ModSpec   %5.3f    %5.3f    %5.3f',  sqi_orig.ModSpec_mSQI, sqi_noisy.ModSpec_mSQI, sqi_filt.ModSpec_mSQI), ...
                sprintf('basSQI    %5.3f    %5.3f    %5.3f',  sqi_orig.basSQI, sqi_noisy.basSQI, sqi_filt.basSQI), ...
                sprintf('pliSQI    %5.3f    %5.3f    %5.3f',  sqi_orig.pliSQI, sqi_noisy.pliSQI, sqi_filt.pliSQI), ...
                sprintf('pSQI      %5.3f    %5.3f    %5.3f',  sqi_orig.pSQI, sqi_noisy.pSQI, sqi_filt.pSQI), ...
                sprintf('Kurtosis  %5.2f    %5.2f    %5.2f',  sqi_orig.kSQI, sqi_noisy.kSQI, sqi_filt.kSQI), ...
                sprintf('Thresholds: mSQI>=%.2f | bSQI>=%.2f -> %s', obj.MsqiThresh, obj.BsqiThresh, statusStr), ...
                sprintf('Gain vs Noisy: mSQI %+.1f%% | bSQI %+.2f | SNR: %s', d_msqi, d_bsqi, snrStr) ...
            };
            
            for k = 1:length(evalLines)
                lines{end+1} = sprintf('[%s] [EVAL] %s', ts, evalLines{k}); %#ok<AGROW>
            end
            
            obj.write_to_file(reportFile, lines, ts);
            
            report = struct('Original', sqi_orig, 'Noisy', sqi_noisy, ...
                'Filtered', sqi_filt, 'Quality', qual, 'Noise', noiseInfo, ...
                'Thresholds', struct('mSQI', obj.MsqiThresh, 'bSQI', obj.BsqiThresh), ...
                'Status', statusStr, 'ReportFile', reportFile);
        end
    end
    
    methods (Access = private)
        function write_to_file(~, reportFile, lines, ts)
            fid = fopen(reportFile, 'w');
            if fid < 0
                error('ReportGenerator:WriteFailed', 'Could not open %s for writing.', reportFile);
            end
            for k = 1:length(lines)
                fprintf('%s\n', lines{k});
                fprintf(fid, '%s\n', lines{k});
            end
            fclose(fid);
            fprintf('[%s] [INFO] Saved SQI report to %s\n', ts, reportFile);
        end
    end
end
