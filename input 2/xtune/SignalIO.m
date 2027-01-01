classdef SignalIO < handle
    % Handles Signal storage, .mat/.csv file I/O, config export, and delegates to Synthetic/WFDB ECG services.
    properties
        Fs = 360;
        BaseSignal = [];
        RawSignal = [];
        TimeVec = [];
        SourceLabel = 'Synthetic ECG';
        SignalCategory = 'Synthetic P-QRS-T (Clean Reference)';
        
        SynthService = [];   % Instance of SyntheticECGService
        WFDBService = [];    % Instance of WFDBECGService
        ActiveService = [];  % Points to whichever service is currently active
    end
    
    methods
        function obj = SignalIO(fs)
            if nargin > 0 && ~isempty(fs)
                obj.Fs = fs;
            end
            obj.SynthService = SyntheticECGService(obj.Fs);
            obj.WFDBService  = WFDBECGService(obj.Fs);
            obj.ActiveService = obj.SynthService;
        end
        
        function set_fs(obj, fs)
            obj.Fs = fs;
            obj.SynthService.Fs = fs;
            obj.WFDBService.Fs = fs;
        end
        function set_noise_params(obj, noiseParam)
            targetSvc.DCOffset           = noiseParam.DCOffset;
            targetSvc.BaselineWanderAmp  = noiseParam.BaselineWanderAmp;
            targetSvc.WanderFreqHz       = noiseParam.WanderFreqHz;
            targetSvc.PowerlineAmp       = noiseParam.PowerlineAmp;
            targetSvc.PowerlineNoiseFreq = noiseParam.PowerlineNoiseFreq;
            targetSvc.WhiteNoiseAmp      = noiseParam.WhiteNoiseAmp;
        end

        function sync_noise_params(obj, targetSvc)
            src = obj.ActiveService;
            targetSvc.DCOffset           = src.DCOffset;
            targetSvc.BaselineWanderAmp  = src.BaselineWanderAmp;
            targetSvc.WanderFreqHz       = src.WanderFreqHz;
            targetSvc.PowerlineAmp       = src.PowerlineAmp;
            targetSvc.PowerlineNoiseFreq = src.PowerlineNoiseFreq;
            targetSvc.WhiteNoiseAmp      = src.WhiteNoiseAmp;
        end
        
        function load_signal(obj, sig, fs, label, category)
            if nargin > 2 && ~isempty(fs)
                obj.set_fs(fs);
            end
            if nargin > 3 && ~isempty(label)
                obj.SourceLabel = label;
            else
                obj.SourceLabel = 'Custom Signal';
            end
            if nargin > 4 && ~isempty(category)
                obj.SignalCategory = category;
            else
                obj.SignalCategory = 'External User File';
            end
            obj.BaseSignal = sig(:)';
            obj.TimeVec = (0:length(obj.BaseSignal)-1) / obj.Fs;
            obj.RawSignal = obj.BaseSignal;
        end
        
        function load_from_file(obj, filepath, fs)
            if nargin > 2 && ~isempty(fs)
                obj.set_fs(fs);
            end
            [~, name, ext] = fileparts(filepath);
            if strcmpi(ext, '.csv')
                data = csvread(filepath);
                sig = data(:, end);
            else
                s = load(filepath);
                fnames = fieldnames(s);
                sig = s.(fnames{1});
            end
            obj.load_signal(sig, obj.Fs, [name ext], 'External User File');
        end
        
        function save_input_to_file(obj, filepath)
            if isempty(obj.RawSignal)
                error('SignalIO:NoSignal', 'No input signal available to save.');
            end
            [~, ~, ext] = fileparts(filepath);
            if strcmpi(ext, '.csv')
                fid = fopen(filepath, 'w');
                if fid < 0
                    error('SignalIO:FileOpenFailed', 'Could not open %s for writing.', filepath);
                end
                fprintf(fid, 'Time_s,Raw_ECG_mV,Base_ECG_mV\n');
                n = length(obj.RawSignal);
                t_col = obj.TimeVec(:);
                raw_col = obj.RawSignal(:);
                base_col = obj.BaseSignal(:);
                if length(base_col) ~= n
                    base_col = raw_col;
                end
                for k = 1:n
                    fprintf(fid, '%.6f,%.6f,%.6f\n', t_col(k), raw_col(k), base_col(k));
                end
                fclose(fid);
            else
                data.Fs = obj.Fs;
                data.SourceLabel = obj.SourceLabel;
                data.SignalCategory = obj.SignalCategory;
                data.TimeVec = obj.TimeVec;
                data.RawSignal = obj.RawSignal;
                data.BaseSignal = obj.BaseSignal;
                save(filepath, '-struct', 'data');
            end
        end
        
        function generate_demo_ecg(obj, durationSec)
            if nargin < 2, durationSec = 5; end
            obj.sync_noise_params(obj.SynthService);
            obj.ActiveService = obj.SynthService;
            [obj.BaseSignal, obj.TimeVec, obj.SourceLabel] = obj.SynthService.generate(durationSec);
            obj.SignalCategory = 'Synthetic P-QRS-T (Clean Reference)';
            obj.apply_noise();
        end
        
        function load_mitdb(obj, recId, durationSec, channel)
            if nargin < 2 || isempty(recId), recId = '100'; end
            if nargin < 3 || isempty(durationSec), durationSec = 10; end
            if nargin < 4 || isempty(channel), channel = 1; end
            
            obj.sync_noise_params(obj.WFDBService);
            obj.ActiveService = obj.WFDBService;
            [sig_mV, t, fs, label, category] = obj.WFDBService.read_record(recId, durationSec, channel);
            obj.Fs = fs;
            obj.BaseSignal = sig_mV(:)';
            obj.TimeVec = t(:)';
            obj.RawSignal = obj.BaseSignal;
            obj.SourceLabel = label;
            obj.SignalCategory = category;
        end
        
        function apply_noise(obj)
            if isempty(obj.BaseSignal)
                obj.generate_demo_ecg(5);
                return;
            end
            obj.RawSignal = obj.ActiveService.inject_artifacts(obj.BaseSignal, obj.TimeVec);
        end
        
        function export_config(obj, filename, pipeline, stageEnabled, processedSig)
            if nargin < 2 || isempty(filename)
                filename = 'xtune_ecg_config.mat';
            end
            svc = obj.ActiveService;
            cfg.Fs = obj.Fs;
            cfg.SourceLabel = obj.SourceLabel;
            cfg.SignalCategory = obj.SignalCategory;
            cfg.StageEnabled = stageEnabled;
            cfg.Noise.DCOffset = svc.DCOffset;
            cfg.Noise.BaselineWanderAmp = svc.BaselineWanderAmp;
            cfg.Noise.PowerlineAmp = svc.PowerlineAmp;
            cfg.Noise.PowerlineNoiseFreq = svc.PowerlineNoiseFreq;
            cfg.Noise.WhiteNoiseAmp = svc.WhiteNoiseAmp;
            
            cfg.Stages = {};
            for i = 1:length(pipeline.Stages)
                stg = pipeline.Stages{i};
                info.Class = class(stg);
                info.Name = stg.Name;
                if isa(stg, 'MAFilter')
                    info.WindowSize = stg.WindowSize;
                    info.Mode = stg.Mode;
                elseif isa(stg, 'FIRFilter')
                    info.Order = stg.Order;
                    info.CutoffFreq = stg.CutoffFreq;
                    info.FilterType = stg.FilterType;
                elseif isa(stg, 'SGolFilter')
                    info.PolyOrder = stg.PolyOrder;
                    info.FrameLen = stg.FrameLen;
                end
                cfg.Stages{i} = info;
            end
            cfg.ProcessedSignal = processedSig;
            save(filename, '-struct', 'cfg');
        end
    end
end
