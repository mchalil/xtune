classdef SyntheticECGService < BaseECGService
    % Domain service for mathematical P-QRS-T ECG waveform synthesis.
    properties
        HeartRateBPM = 72;
    end
    
    methods
        function obj = SyntheticECGService(fs, hrBpm)
            obj@BaseECGService(fs);
            if nargin > 1 && ~isempty(hrBpm)
                obj.HeartRateBPM = hrBpm;
            end
        end
        
        function [cleanSig, t, label] = generate(obj, durationSec)
            if nargin < 2 || isempty(durationSec), durationSec = 5; end
            t = 0:1/obj.Fs:durationSec;
            f_hr = obj.HeartRateBPM / 60;
            
            r_wave = 1.20 * sin(2*pi*f_hr*t).^16;
            p_wave = 0.15 * sin(2*pi*f_hr*(t + 0.16)).^12;
            t_wave = 0.30 * sin(2*pi*f_hr*(t - 0.22)).^8;
            cleanSig = r_wave + p_wave + t_wave;
            label = sprintf('Synthetic ECG (%d BPM)', round(obj.HeartRateBPM));
        end
    end
end
