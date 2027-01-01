classdef BaseECGService < handle
    % Abstract base service for ECG waveform sources, artifact injection,
    % spectral/modulation-spectral analysis, and quality metrics (mSQI & bSQI).
    % Compatible with both MATLAB and GNU Octave.
    properties
        Fs = 360;
        
        % Physiological & Environmental Interference Parameters (mV)
        DCOffset = 1.50;
        BaselineWanderAmp = 0.40;
        WanderFreqHz = 0.30;
        PowerlineAmp = 0.25;
        PowerlineNoiseFreq = 50; % 50 or 60 Hz
        WhiteNoiseAmp = 0.05;
    end
    
    methods
        function obj = BaseECGService(fs)
            if nargin > 0 && ~isempty(fs)
                obj.Fs = fs;
            end
        end
        
        function noisySig = inject_artifacts(obj, cleanSig, t)
            if nargin < 3 || isempty(t)
                t = (0:length(cleanSig)-1) / obj.Fs;
            end
            wander = obj.BaselineWanderAmp * sin(2*pi*obj.WanderFreqHz*t);
            hum    = obj.PowerlineAmp * sin(2*pi*obj.PowerlineNoiseFreq*t);
            awgn   = obj.WhiteNoiseAmp * randn(size(t));
            noisySig = cleanSig + obj.DCOffset + wander + hum + awgn;
        end
        
        function metrics = evaluate_quality(obj, cleanSig, noisySig, filteredSig)
            metrics = struct('RMSE_Before', NaN, 'RMSE_After', NaN, 'SNR_Gain_dB', NaN);
            if isempty(cleanSig) || length(cleanSig) ~= length(filteredSig)
                return;
            end
            err_in  = noisySig - cleanSig;
            err_out = filteredSig - cleanSig;
            
            metrics.RMSE_Before = sqrt(mean(err_in.^2));
            metrics.RMSE_After  = sqrt(mean(err_out.^2));
            
            p_in  = sum(err_in.^2) + eps;
            p_out = sum(err_out.^2) + eps;
            metrics.SNR_Gain_dB = 10 * log10(p_in / p_out);
        end
        
        function [f_vec, psd_db] = compute_psd(obj, sig)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            sig = sig(:)';
            N = length(sig);
            x_zm = sig - mean(sig);
            win = hamming(N)';
            X = abs(fft(x_zm .* win)).^2 / (sum(win.^2) * obj.Fs);
            f_vec = (0:floor(N/2)) * (obj.Fs / N);
            P = X(1:length(f_vec));
            if length(P) > 2
                P(2:end-1) = 2 * P(2:end-1);
            end
            psd_db = 10 * log10(P + eps);
        end
        
        function [t_frames, f_vec, S_mag, S_db] = compute_spectrogram(obj, sig)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            sig = sig(:)' - mean(sig);
            N = length(sig);
            winLen = min(N, max(32, round(0.25 * obj.Fs))); % 250 ms window
            hop = max(1, round(0.25 * winLen));             % 75% overlap
            nfft = max(256, 2^nextpow2(winLen));
            
            win = hamming(winLen);
            starts = 1:hop:(N - winLen + 1);
            if isempty(starts)
                starts = 1;
                sig = [sig, zeros(1, winLen - N)];
            end
            
            nFrames = length(starts);
            nFreqs = floor(nfft / 2) + 1;
            S_mag = zeros(nFreqs, nFrames);
            
            for k = 1:nFrames
                seg = sig(starts(k):(starts(k) + winLen - 1))';
                spec = abs(fft(seg .* win, nfft)) / sum(win);
                S_mag(:, k) = spec(1:nFreqs);
            end
            
            f_vec = (0:(nFreqs - 1)) * (obj.Fs / nfft);
            t_frames = (starts + winLen / 2 - 1) / obj.Fs;
            S_db = 20 * log10(S_mag + eps);
        end
        
        function [f_mod, f_vec, M_db, ms_ratio] = compute_mod_spectrogram(obj, sig)
            [t_frames, f_vec, S_mag, ~] = obj.compute_spectrogram(sig);
            nFrames = size(S_mag, 2);
            
            if nFrames < 4
                f_mod = [0 1];
                M_db = zeros(length(f_vec), 2);
                ms_ratio = 0.5;
                return;
            end
            
            dt = mean(diff(t_frames));
            fs_mod = 1 / max(dt, eps);
            nfft_mod = max(64, 2^nextpow2(nFrames));
            
            S_ac = S_mag - mean(S_mag, 2);
            M_full = abs(fft(S_ac, nfft_mod, 2)) / nFrames;
            
            nModBins = floor(nfft_mod / 2) + 1;
            M_half = M_full(:, 1:nModBins);
            f_mod = (0:(nModBins - 1)) * (fs_mod / nfft_mod);
            M_db = 20 * log10(M_half + eps);
            
            f_mask_qrs  = (f_vec >= 5 & f_vec <= 25);
            fm_mask_hr  = (f_mod >= 0.8 & f_mod <= 8.0);
            f_mask_band = (f_vec >= 0 & f_vec <= min(80, obj.Fs / 2));
            
            e_cardiac = sum(sum(M_half(f_mask_qrs, fm_mask_hr).^2));
            e_total   = sum(sum(M_half(f_mask_band, :).^2)) + eps;
            ms_ratio  = max(0, min(1, 2.2 * (e_cardiac / e_total)));
        end
        
        function sqi = compute_sqi_native(obj, sig)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            sig = sig(:)';
            N = length(sig);
            sqi = struct('mSQI', 0, 'bSQI', 0, 'ModSpec_mSQI', 0, ...
                         'basSQI', 0, 'pliSQI', 0, 'pSQI', 0, 'kSQI', 0);
            if N < round(obj.Fs)
                return;
            end
            
            % 1. Power Spectral Density
            x_zm = sig - mean(sig);
            win = hamming(N)';
            X = abs(fft(x_zm .* win)).^2;
            f = (0:floor(N/2)) * (obj.Fs / N);
            P = X(1:length(f)) + eps;
            
            total_40 = sum(P(f >= 0 & f <= 40)) + eps;
            p_qrs    = mean(P(f >= 5 & f <= 15)) + eps;
            
            % basSQI: Baseline wander suppression (0 - 1 Hz vs 0 - 40 Hz)
            p_base = sum(P(f >= 0 & f < 1.0));
            sqi.basSQI = max(0, min(1, 1 - (p_base / total_40)));
            
            % pliSQI: Log-scaled (dB) power-line suppression across 48-52 Hz & 58-62 Hz
            p_50 = mean(P(f >= 48.0 & f <= 52.0));
            p_60 = mean(P(f >= 58.0 & f <= 62.0));
            p_hum_peak = max(p_50, p_60) + eps;
            hum_rel_db = 10 * log10(p_hum_peak / p_qrs);
            sqi.pliSQI = max(0, min(1, (-hum_rel_db) / 60.0));
            
            % pSQI: QRS energy concentration (5 - 15 Hz vs 5 - 75 Hz)
            p_qrs_sum  = sum(P(f >= 5 & f <= 15));
            p_band_sum = sum(P(f >= 5 & f <= min(75, obj.Fs/2))) + eps;
            sqi.pSQI = max(0, min(1, p_qrs_sum / p_band_sum));
            
            % kSQI: Kurtosis
            m2 = mean(x_zm.^2) + eps;
            m4 = mean(x_zm.^4);
            kurt_val = m4 / (m2^2);
            sqi.kSQI = kurt_val;
            k_score = max(0, min(1, (kurt_val - 1.5) / 6.0));
            
            % 2. Modulation Spectrogram Quality Index (ModSpec_mSQI)
            [~, ~, ~, ms_ratio] = obj.compute_mod_spectrogram(sig);
            sqi.ModSpec_mSQI = ms_ratio;
            
            % 3. Two Independent QRS Detectors for bSQI (Beat-Agreement SQI)
            nyq = obj.Fs / 2;
            X_full = fft(x_zm);
            freqs_full = (0:(N-1)) * (obj.Fs / N);
            freqs_sym = min(freqs_full, obj.Fs - freqs_full);
            
            % Detector 1: Wideband derivative-squared envelope (8-65 Hz)
            hi1 = min(65, nyq * 0.9);
            mask1 = double(freqs_sym >= 8 & freqs_sym <= hi1);
            y1 = real(ifft(X_full .* mask1));
            dy1 = [0, diff(y1)].^2;
            w1 = max(1, round(0.08 * obj.Fs));
            env1 = filter(ones(1, w1) / w1, 1, dy1);
            peaks1 = obj.detect_qrs_peaks(env1, 0.35);
            
            % Detector 2: Smooth QRS energy envelope (5-15 Hz)
            mask2 = double(freqs_sym >= 5 & freqs_sym <= 15);
            y2 = real(ifft(X_full .* mask2));
            w2 = max(1, round(0.15 * obj.Fs));
            env2 = filter(ones(1, w2) / w2, 1, y2.^2);
            peaks2 = obj.detect_qrs_peaks(env2, 0.30);
            
            % Match beats within +/- 50 ms tolerance
            tol = round(0.05 * obj.Fs);
            matched = 0;
            used2 = false(size(peaks2));
            for p_i = 1:length(peaks1)
                diffs = abs(peaks2 - peaks1(p_i));
                [min_d, idx2] = min(diffs);
                if ~isempty(min_d) && min_d <= tol && ~used2(idx2)
                    matched = matched + 1;
                    used2(idx2) = true;
                end
            end
            denom = length(peaks1) + length(peaks2);
            if denom > 0
                sqi.bSQI = (2 * matched) / denom;
            else
                sqi.bSQI = 0;
            end
            
            % 4. Composite mSQI (0 to 100%)
            composite = 0.30 * sqi.ModSpec_mSQI + ...
                        0.25 * sqi.basSQI + ...
                        0.25 * sqi.pliSQI + ...
                        0.10 * sqi.pSQI + ...
                        0.10 * k_score;
            sqi.mSQI = 100 * max(0, min(1, composite));
        end
        function sqi = compute_sqi(obj, sig)
            sqi = BaseECGService.compute_sqi1(sig, obj.Fs);
         end
        function peaks = detect_qrs_peaks(obj, env, relThresh)
            N = length(env);
            min_dist = round(0.32 * obj.Fs);
            thresh = relThresh * max(env);
            peaks = [];
            for idx = (min_dist + 1):(N - min_dist)
                if env(idx) > thresh && env(idx) == max(env(idx - min_dist : idx + min_dist))
                    if isempty(peaks) || (idx - peaks(end)) >= min_dist
                        peaks(end+1) = idx;
                    end
                end
            end
        end
    end

    methods (Static)
     function [sqi_min, sqi_mean, sqi_std, SQI_values] = bsqi_wrapper1(x, fs, record_name)

        %run ('startup.m');

        %% 2. Format ecg_raw for PhysioNet Toolbox
        ecg_raw = double(x(:));
        ecg_raw(isnan(x)) = 0;

        % PhysioNet's wqrs detector expects amplitude in millivolts (~0.5 to 3 mV).
        % If your signal is in microvolts or raw ADC units, normalize it to ~mV scale:
        if max(abs(ecg_raw)) > 20
            ecg_raw = (ecg_raw - median(ecg_raw)) / std(ecg_raw);
        end

        %% 3. Configure PhysioNet Parameters & Compute SQI
        subjectID = record_name;
        HRVparams = InitializeHRVparams(subjectID);
        HRVparams.Fs = fs;
        HRVparams.sqi.windowlength = 10;         % 10-second windows
        HRVparams.sqi.increment = 10;            % Non-overlapping step
        HRVparams.sqi.LowQualityThreshold = 0.9; % F1 threshold for clean signal
        HRVparams.save_figs = 0;

        % Main PhysioNet SQI call (returns bSQI F1 scores in SQIjw)
        [t, rr, jqrs_ann, SQIjw, StartIdxSQIwindows_jw] = ...
            ConvertRawDataToRRIntervals(ecg_raw, HRVparams, subjectID);

        %% 4. Display SQI Output
        %SQI_Table = table(StartIdxSQIwindows_jw(:), SQIjw(:), ...
        %    'VariableNames', {'WindowStart_sec', 'bSQI'});
        SQI_values = SQIjw(:);
        sqi_min = min(SQI_values);
        sqi_mean = mean(SQI_values);
        sqi_std = std(SQI_values);

        end

        function [msqi_val, hr_est] = compute_msqi( sig, fs)
            [msqi_val, hr_est]      = msqi_ama(sig, fs);
        end

        function sqi = compute_sqi1(sig, fs)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            if nargin < 2 || isempty(fs)
                fs = 360;
            end
            if nargin < 3 || isempty(record_name)
                record_name = 'xtune_rec';
            end
            
            sig = sig(:)';
            N = length(sig);
            sqi = struct('mSQI', 0, 'bSQI', 0, 'ModSpec_mSQI', 0, ...
                         'basSQI', 0, 'pliSQI', 0, 'pSQI', 0, 'kSQI', 0, ...
                         'HR_Est', NaN);
            if isempty(fs) || ~isfinite(fs) || fs <= 0 || N < round(fs)
                return;
            end
            
            % 1. Power Spectral Density Sub-Metrics (kept as-is)
            x_zm = sig - mean(sig);
            win = hamming(N)';
            X = abs(fft(x_zm .* win)).^2;
            f = (0:floor(N/2)) * (fs / N);
            P = X(1:length(f)) + eps;
            
            total_40 = sum(P(f >= 0 & f <= 40)) + eps;
            p_qrs    = mean(P(f >= 5 & f <= 15)) + eps;
            
            % basSQI: Baseline wander suppression (0 - 1 Hz vs 0 - 40 Hz)
            p_base = sum(P(f >= 0 & f < 1.0));
            sqi.basSQI = max(0, min(1, 1 - (p_base / total_40)));
            
            % pliSQI: Log-scaled (dB) power-line suppression across 48-52 Hz & 58-62 Hz
            p_50 = mean(P(f >= 48.0 & f <= 52.0));
            p_60 = mean(P(f >= 58.0 & f <= 62.0));
            p_hum_peak = max(p_50, p_60) + eps;
            hum_rel_db = 10 * log10(p_hum_peak / p_qrs);
            sqi.pliSQI = max(0, min(1, (-hum_rel_db) / 60.0));
            
            % pSQI: QRS energy concentration (5 - 15 Hz vs 5 - 75 Hz)
            p_qrs_sum  = sum(P(f >= 5 & f <= 15));
            p_band_sum = sum(P(f >= 5 & f <= min(75, fs/2))) + eps;
            sqi.pSQI = max(0, min(1, p_qrs_sum / p_band_sum));
            
            % kSQI: Kurtosis
            m2 = mean(x_zm.^2) + eps;
            m4 = mean(x_zm.^4);
            kurt_val = m4 / (m2^2);
            sqi.kSQI = kurt_val;
            k_score = max(0, min(1, (kurt_val - 1.5) / 6.0));
            
            % 2. mSQI via compute_msqi(sig, fs)
            [msqi_val, hr_est] = BaseECGService.compute_msqi(sig(:), fs);
            sqi.HR_Est = hr_est;
            % Normalize ModSpec_mSQI to [0, 1] regardless of whether compute_msqi returns 0-1 or 0-100
            if msqi_val > 1.0
                sqi.ModSpec_mSQI = max(0, min(1, msqi_val / 100.0));
            else
                sqi.ModSpec_mSQI = max(0, min(1, msqi_val));
            end
            
            % 3. bSQI via bsqi_wrapper1(x, fs, record_name)
            [~, sqi_mean, ~, ~] = BaseECGService.bsqi_wrapper1(sig(:), fs, record_name);
            if ~isnan(sqi_mean)
                sqi.bSQI = sqi_mean;
            else
                sqi.bSQI = 0;
            end
            
            % 4. Composite mSQI (0 to 100%)
            composite = 0.30 * sqi.ModSpec_mSQI + ...
                        0.25 * sqi.basSQI + ...
                        0.25 * sqi.pliSQI + ...
                        0.10 * sqi.pSQI + ...
                        0.10 * k_score;
            sqi.mSQI = 100 * max(0, min(1, composite));
        end
    


    end


end
