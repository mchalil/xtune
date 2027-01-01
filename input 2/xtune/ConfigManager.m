classdef ConfigManager < handle
    % Pure model persistence manager for saving and loading xtune engine configurations in JSON.
    methods
        function cfg = save_json(obj, engine, filename, sqiReport, uiState)
            if nargin < 3 || isempty(filename)
                filename = 'xtune_tuned_config.json';
            end
            io  = engine.IO;
            svc = io.ActiveService;
            
            cfg = struct();
            cfg.Timestamp = datestr(now, 'yyyy-mm-dd HH:MM:SS');
            cfg.Fs = engine.Fs;
            
            % 1. Input Selection & Metadata
            cfg.Input.SourceLabel = io.SourceLabel;
            cfg.Input.SignalCategory = io.SignalCategory;
            if isa(svc, 'WFDBECGService')
                cfg.Input.SourceType = 'MITDB';
                tok = regexp(io.SourceLabel, 'MITDB\s+(\w+)', 'tokens');
                if ~isempty(tok)
                    cfg.Input.MITDBRecord = tok{1}{1};
                else
                    cfg.Input.MITDBRecord = '100';
                end
            elseif strcmpi(io.SignalCategory, 'External User File')
                cfg.Input.SourceType = 'File';
            else
                cfg.Input.SourceType = 'Synthetic';
            end
            
            % 2. Noise & Interference Levels
            cfg.Noise.DCOffset = svc.DCOffset;
            cfg.Noise.BaselineWanderAmp = svc.BaselineWanderAmp;
            cfg.Noise.WanderFreqHz = svc.WanderFreqHz;
            cfg.Noise.PowerlineAmp = svc.PowerlineAmp;
            cfg.Noise.PowerlineNoiseFreq = svc.PowerlineNoiseFreq;
            cfg.Noise.WhiteNoiseAmp = svc.WhiteNoiseAmp;
            
            % 3. Filter Composition & Parameters
            cfg.Pipeline.Mode = engine.Pipeline.Mode;
            cfg.Pipeline.StageEnabled = logical(engine.StageEnabled);
            numStages = length(engine.Pipeline.Stages);
            stages = cell(1, numStages);
            for i = 1:numStages
                stg = engine.Pipeline.Stages{i};
                sInfo = struct('Index', i, 'Class', class(stg), 'Name', stg.Name, ...
                    'Enabled', logical(engine.StageEnabled(i)));
                if isa(stg, 'MAFilter')
                    sInfo.WindowSize = stg.WindowSize;
                    sInfo.WindowSec  = stg.WindowSize / stg.Fs;
                    sInfo.Mode       = stg.Mode;
                    sInfo.ZeroPhase  = logical(stg.ZeroPhase);
                elseif isa(stg, 'FIRFilter')
                    sInfo.Order      = stg.Order;
                    sInfo.CutoffFreq = stg.CutoffFreq;
                    sInfo.FilterType = stg.FilterType;
                    sInfo.ZeroPhase  = logical(stg.ZeroPhase);
                elseif isa(stg, 'SGolFilter')
                    sInfo.PolyOrder  = stg.PolyOrder;
                    sInfo.FrameLen   = stg.FrameLen;
                end
                stages{i} = sInfo;
            end
            cfg.Pipeline.Stages = stages;
            
            % 4. SQI Evaluation Results & Thresholds
            if nargin >= 4 && ~isempty(sqiReport)
                cfg.SQI = sqiReport;
            else
                origSig = io.BaseSignal;
                if isempty(origSig), origSig = io.RawSignal; end
                cfg.SQI.Original   = svc.compute_sqi(origSig);
                cfg.SQI.Noisy      = svc.compute_sqi(io.RawSignal);
                cfg.SQI.Filtered   = svc.compute_sqi(engine.ProcessedSignal);
                cfg.SQI.Quality    = svc.evaluate_quality(origSig, io.RawSignal, engine.ProcessedSignal);
                cfg.SQI.Thresholds = struct('mSQI', 0.2, 'bSQI', 0.6);
            end

            
            % 5. Optional UI Layout Metadata
            if nargin >= 5 && ~isempty(uiState)
                cfg.UIState = uiState;
            end
            
            jsonText = jsonencode(cfg);
            fid = fopen(filename, 'w');
            if fid < 0
                error('ConfigManager:JSONWriteFailed', 'Could not open %s for writing.', filename);
            end
            fwrite(fid, jsonText, 'char');
            fclose(fid);
        end
        
        function cfg = load_json(obj, engine, filename)
            fid = fopen(filename, 'r');
            if fid < 0
                error('ConfigManager:JSONReadFailed', 'Could not open %s for reading.', filename);
            end
            rawTxt = fread(fid, '*char')';
            fclose(fid);
            cfg = jsondecode(rawTxt);
            
            % 1. Restore Input Selection
            if isfield(cfg, 'Input') && isfield(cfg.Input, 'SourceType')
                if strcmpi(cfg.Input.SourceType, 'MITDB') && isfield(cfg.Input, 'MITDBRecord')
                    engine.load_mitdb(cfg.Input.MITDBRecord, engine.duration, 1);
                elseif strcmpi(cfg.Input.SourceType, 'Synthetic')
                    if isfield(cfg, 'Fs'), engine.set_sampling_rate(cfg.Fs); end
                    engine.generate_demo_ecg(5);
                end
            end
            
            % 2. Restore Noise Levels
            if isfield(cfg, 'Noise')
                svc = engine.IO.ActiveService;
                n = cfg.Noise;
                if isfield(n, 'DCOffset'),           svc.DCOffset = n.DCOffset; end
                if isfield(n, 'BaselineWanderAmp'),  svc.BaselineWanderAmp = n.BaselineWanderAmp; end
                if isfield(n, 'WanderFreqHz'),       svc.WanderFreqHz = n.WanderFreqHz; end
                if isfield(n, 'PowerlineAmp'),       svc.PowerlineAmp = n.PowerlineAmp; end
                if isfield(n, 'PowerlineNoiseFreq'), svc.PowerlineNoiseFreq = n.PowerlineNoiseFreq; end
                if isfield(n, 'WhiteNoiseAmp'),      svc.WhiteNoiseAmp = n.WhiteNoiseAmp; end
                engine.IO.apply_noise();
            end
            
            % 3. Rebuild Filter Composition & Parameters
            if isfield(cfg, 'Pipeline') && isfield(cfg.Pipeline, 'Stages')
                modeStr = 'series';
                if isfield(cfg.Pipeline, 'Mode'), modeStr = cfg.Pipeline.Mode; end
                engine.Pipeline = FilterChain('ECG_Preproc_Pipeline', engine.Fs, modeStr);
                
                rawStages = cfg.Pipeline.Stages;
                if isstruct(rawStages)
                    numStg = numel(rawStages);
                    stgCell = cell(1, numStg);
                    for k = 1:numStg, stgCell{k} = rawStages(k); end
                else
                    stgCell = rawStages;
                    numStg = length(stgCell);
                end
                
                enFlags = true(1, numStg);
                for i = 1:numStg
                    s = stgCell{i};
                    if isfield(s, 'Enabled'), enFlags(i) = logical(s.Enabled); end
                    
                    if strcmpi(s.Class, 'MAFilter')
                        zp = true; if isfield(s, 'ZeroPhase'), zp = logical(s.ZeroPhase); end
                        flt = MAFilter(engine.Fs, s.WindowSize, s.Mode, zp);
                    elseif strcmpi(s.Class, 'FIRFilter')
                        zp = true; if isfield(s, 'ZeroPhase'), zp = logical(s.ZeroPhase); end
                        ft = 'stop'; if isfield(s, 'FilterType'), ft = s.FilterType; end
                        flt = FIRFilter(engine.Fs, s.Order, s.CutoffFreq(:)', ft, zp);
                    elseif strcmpi(s.Class, 'SGolFilter')
                        flt = SGolFilter(engine.Fs, s.PolyOrder, s.FrameLen);
                    else
                        flt = BaseFilter(s.Name, engine.Fs);
                    end
                    engine.Pipeline.add_stage(flt);
                end
                engine.StageEnabled = enFlags;
            end
            
            engine.run();
        end
    end
end
