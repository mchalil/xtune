classdef xtune < handle
    properties
        Fs = 360;
        duration = 100;
        IO = [];
        ProcessedSignal = [];
        Pipeline = [];
        StageEnabled = [];
        
        BaselineWinSec = 0.60;
        PowerlineFreq = 50;
        PowerlineBW = 2.0;
        FIROrder = 160;
        SGolOrder = 3;
        SGolFrameLen = 15;
    end
    
    methods
        function obj = xtune(fs)
            if nargin > 0
                obj.Fs = fs;
            end
            obj.IO = SignalIO(obj.Fs);
            obj.build_default_ecg_pipeline();
        end
        
        function build_default_ecg_pipeline(obj)
            obj.Pipeline = FilterChain('ECG_Preproc_Pipeline', obj.Fs, 'series');
            
            win_samples = max(1, round(obj.BaselineWinSec * obj.Fs));
            obj.Pipeline.add_stage(MAFilter(obj.Fs, win_samples, 'baseline_remove', true));
            
            cutoff = [obj.PowerlineFreq - obj.PowerlineBW, obj.PowerlineFreq + obj.PowerlineBW];
            obj.Pipeline.add_stage(FIRFilter(obj.Fs, obj.FIROrder, cutoff, 'stop', true));
            
            obj.Pipeline.add_stage(SGolFilter(obj.Fs, obj.SGolOrder, obj.SGolFrameLen));
            
            obj.StageEnabled = true(1, length(obj.Pipeline.Stages));
        end
        
        function set_sampling_rate(obj, fs)
            obj.Fs = fs;
            obj.IO.set_fs(fs);
            for i = 1:length(obj.Pipeline.Stages)
                obj.Pipeline.Stages{i}.Fs = fs;
                obj.Pipeline.Stages{i}.design();
            end
        end
        
        function load_signal(obj, sig, fs)
            if nargin > 2 && ~isempty(fs)
                obj.set_sampling_rate(fs);
            end
            obj.IO.load_signal(sig, obj.Fs);
        end
        
        function load_mitdb(obj, recId, durationSec, channel)
            if nargin < 2 || isempty(recId), recId = '100'; end
            if nargin < 3 || isempty(durationSec), durationSec = 100; end
            if nargin < 4 || isempty(channel), channel = 1; end
            
            obj.IO.load_mitdb(recId, durationSec, channel);
            if obj.Fs ~= obj.IO.Fs
                obj.set_sampling_rate(obj.IO.Fs);
            end
        end
        
        function generate_demo_ecg(obj, durationSec)
            if nargin < 2, durationSec = 5; end
            obj.IO.generate_demo_ecg(durationSec);
        end
        
        function y = run(obj)
            if isempty(obj.IO.RawSignal)
                obj.IO.generate_demo_ecg(5);
            end
            
            numStages = length(obj.Pipeline.Stages);
            if length(obj.StageEnabled) ~= numStages
                obj.StageEnabled = true(1, numStages);
            end
            
            y = obj.IO.RawSignal;
            for i = 1:numStages
                if obj.StageEnabled(i)
                    y = obj.Pipeline.Stages{i}.apply(y);
                end
            end
            obj.ProcessedSignal = y;
        end
        
        function [f, raw_db, proc_db] = compute_spectrum(obj)
            N = length(obj.IO.RawSignal);
            f = (0:floor(N/2)) * (obj.Fs / N);
            raw_fft = abs(fft(obj.IO.RawSignal - mean(obj.IO.RawSignal))) / N;
            proc_fft = abs(fft(obj.ProcessedSignal - mean(obj.ProcessedSignal))) / N;
            raw_db = 20 * log10(raw_fft(1:length(f)) + eps);
            proc_db = 20 * log10(proc_fft(1:length(f)) + eps);
        end
        
        function export_config(obj, filename)
            if nargin < 2, filename = 'xtune_ecg_config.mat'; end
            obj.IO.export_config(filename, obj.Pipeline, obj.StageEnabled, obj.ProcessedSignal);
        end
    end
end
