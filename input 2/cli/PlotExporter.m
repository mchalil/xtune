classdef PlotExporter < handle
    % Dedicated visualization and ultra-high-resolution (600 DPI) PNG exporter for xtune CLI & batch runs.
    % Renders interactive Time/Frequency figures and exports:
    %   <tag>_timedomain.png
    %   <tag>_spectraldomain.png
    %   <tag>_spectrogram.png
    %   <tag>_modspectrogram.png
    properties
        Fs = 360;
        ResolutionDPI = 600;
    end
    
    methods
        function obj = PlotExporter(fs, dpi)
            if nargin >= 1 && ~isempty(fs),  obj.Fs = fs; end
            if nargin >= 2 && ~isempty(dpi), obj.ResolutionDPI = dpi; end
        end
        
        function fig = plot_io(obj, t, x, y, srcLabel)
            % Interactive 2-panel verification figure (Time-Domain + Magnitude Spectrum)
            fig = figure('Name', 'xtune Deployment Verification', 'NumberTitle', 'off', 'Color', 'w');

            subplot(2, 1, 1);
            plot(t, x, 'Color', [0.68 0.68 0.68], 'DisplayName', 'Input ECG (Raw/Noisy)');
            hold on;
            plot(t, y, 'b', 'LineWidth', 1.3, 'DisplayName', 'Filtered ECG (FilterChain)');
            hold off;
            grid on;
            xlabel('Time (s)');
            ylabel('Amplitude (mV)');
            title(sprintf('Time-Domain Filtering (%s)', srcLabel), 'Interpreter', 'none');
            legend('Location', 'northeast');

            subplot(2, 1, 2);
            N = length(x);
            f = (0:floor(N/2)) * (obj.Fs / N);
            X_db = 20 * log10(abs(fft(x - mean(x))) / N + eps);
            Y_db = 20 * log10(abs(fft(y - mean(y))) / N + eps);
            plot(f, X_db(1:length(f)), 'Color', [0.68 0.68 0.68], 'DisplayName', 'Input Spectrum');
            hold on;
            plot(f, Y_db(1:length(f)), 'r', 'LineWidth', 1.2, 'DisplayName', 'Filtered Spectrum');
            hold off;
            grid on;
            xlim([0, min(100, obj.Fs / 2)]);
            ylim([-120, 10]);
            xlabel('Frequency (Hz)');
            ylabel('Magnitude (dB)');
            title('Frequency-Domain Magnitude Spectrum');
            legend('Location', 'northeast');
        end
        
        function savedFiles = save_domain_plots(obj, origSig, noisySig, filtSig, t, tag)
            % Render and export all 4 analysis domains at 600 DPI PNG resolution
            svc = BaseECGService(obj.Fs);
            savedFiles = cell(1, 4);
            dpiFlag = sprintf('-r%d', obj.ResolutionDPI);
            
            % 1. Time-Domain Plot (<tag>_timedomain.png)
            fTime = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1400 620]);
            set(fTime, 'PaperPositionMode', 'auto');
            axT = axes('Parent', fTime, 'FontSize', 11);
            plot(axT, t, origSig, 'Color', [0.20 0.65 0.35], 'LineWidth', 1.2, 'DisplayName', 'Original');
            hold(axT, 'on');
            plot(axT, t, noisySig, 'Color', [0.72 0.72 0.72], 'LineWidth', 1.0, 'DisplayName', 'Noisy');
            plot(axT, t, filtSig, 'b', 'LineWidth', 1.6, 'DisplayName', 'Filtered');
            hold(axT, 'off');
            grid(axT, 'on');
            xlim(axT, [min(t), max(t)]);
            xlabel(axT, 'Time (s)', 'FontSize', 12);
            ylabel(axT, 'Amplitude (mV)', 'FontSize', 12);
            title(axT, sprintf('Time-Domain ECG (%s)', tag), 'Interpreter', 'none', 'FontSize', 13);
            legend(axT, 'Location', 'northeast');
            savedFiles{1} = sprintf('%s_timedomain.png', tag);
            print(fTime, savedFiles{1}, '-dpng', dpiFlag);
            close(fTime);
            
            % 2. Spectral-Domain PSD Plot (<tag>_spectraldomain.png)
            [f_o, psd_o] = svc.compute_psd(origSig);
            [f_n, psd_n] = svc.compute_psd(noisySig);
            [f_f, psd_f] = svc.compute_psd(filtSig);
            fMax = min(100, obj.Fs / 2);
            
            fSpec = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1400 620]);
            set(fSpec, 'PaperPositionMode', 'auto');
            axS = axes('Parent', fSpec, 'FontSize', 11);
            plot(axS, f_o, psd_o, 'Color', [0.20 0.65 0.35], 'LineWidth', 1.3, 'DisplayName', 'Original');
            hold(axS, 'on');
            plot(axS, f_n, psd_n, 'Color', [0.70 0.70 0.70], 'LineWidth', 1.1, 'DisplayName', 'Noisy');
            plot(axS, f_f, psd_f, 'Color', [0.10 0.40 0.85], 'LineWidth', 1.6, 'DisplayName', 'Filtered');
            hold(axS, 'off');
            grid(axS, 'on');
            xlim(axS, [0, fMax]);
            ylim(axS, [-100, 10]);
            xlabel(axS, 'Frequency (Hz)', 'FontSize', 12);
            ylabel(axS, 'PSD (dB/Hz)', 'FontSize', 12);
            title(axS, sprintf('Spectral Domain PSD (%s)', tag), 'Interpreter', 'none', 'FontSize', 13);
            legend(axS, 'Location', 'northeast');
            savedFiles{2} = sprintf('%s_spectraldomain.png', tag);
            print(fSpec, savedFiles{2}, '-dpng', dpiFlag);
            close(fSpec);
            
            % 3. STFT Spectrogram Plot (<tag>_spectrogram.png)
            [t_o, f_so, ~, db_o] = svc.compute_spectrogram(origSig);
            [t_n, f_sn, ~, db_n] = svc.compute_spectrogram(noisySig);
            [t_f, f_sf, ~, db_f] = svc.compute_spectrogram(filtSig);
            fMaxTf = min(80, obj.Fs / 2);
            cLimTf = [max(db_n(:)) - 65, max(db_n(:))];
            
            fSpectro = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1400 950]);
            set(fSpectro, 'PaperPositionMode', 'auto');
            ax1 = subplot(3, 1, 1);
            obj.render_tf(ax1, t_o, f_so, db_o, fMaxTf, cLimTf, 'Orig (Hz)');
            title(ax1, sprintf('STFT Spectrograms (%s)', tag), 'Interpreter', 'none', 'FontSize', 13);
            
            ax2 = subplot(3, 1, 2);
            obj.render_tf(ax2, t_n, f_sn, db_n, fMaxTf, cLimTf, 'Noisy (Hz)');
            
            ax3 = subplot(3, 1, 3);
            obj.render_tf(ax3, t_f, f_sf, db_f, fMaxTf, cLimTf, 'Filt (Hz)');
            xlabel(ax3, 'Time (s)', 'FontSize', 12);
            
            savedFiles{3} = sprintf('%s_spectrogram.png', tag);
            print(fSpectro, savedFiles{3}, '-dpng', dpiFlag);
            close(fSpectro);
            
            % 4. 2D Modulated Spectrogram Plot (<tag>_modspectrogram.png)
            [fm_o, f_mo, M_o, ms_o] = svc.compute_mod_spectrogram(origSig);
            [fm_n, f_mn, M_n, ms_n] = svc.compute_mod_spectrogram(noisySig);
            [fm_f, f_mf, M_f, ms_f] = svc.compute_mod_spectrogram(filtSig);
            fMaxMod  = min(70, obj.Fs / 2);
            fModAxis = min(12, max(fm_f));
            cMaxMod  = max([max(M_o(:)), max(M_n(:)), max(M_f(:))]);
            cLimMod  = [cMaxMod - 55, cMaxMod];
            
            fMod = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1600 650]);
            set(fMod, 'PaperPositionMode', 'auto');
            axM1 = subplot(1, 3, 1);
            obj.render_mod(axM1, fm_o, f_mo, M_o, fModAxis, fMaxMod, cLimMod, sprintf('Orig (MS-QI=%.2f)', ms_o), true);
            
            axM2 = subplot(1, 3, 2);
            obj.render_mod(axM2, fm_n, f_mn, M_n, fModAxis, fMaxMod, cLimMod, sprintf('Noisy (MS-QI=%.2f)', ms_n), false);
            xlabel(axM2, 'Modulation Freq (Hz)', 'FontSize', 12);
            
            axM3 = subplot(1, 3, 3);
            obj.render_mod(axM3, fm_f, f_mf, M_f, fModAxis, fMaxMod, cLimMod, sprintf('Filt (MS-QI=%.2f)', ms_f), false);
            
            savedFiles{4} = sprintf('%s_modspectrogram.png', tag);
            print(fMod, savedFiles{4}, '-dpng', dpiFlag);
            close(fMod);
            
            ts = datestr(now, 'HH:MM:SS');
            for k = 1:length(savedFiles)
                fprintf('[%s] [INFO] Saved plot (%d DPI): %s\n', ts, obj.ResolutionDPI, savedFiles{k});
            end
        end
    end
    
    methods (Access = private)
        function render_tf(~, ax, t_vec, f_vec, db_mat, fMax, cLim, yLbl)
            fMask = (f_vec <= fMax);
            imagesc(ax, t_vec, f_vec(fMask), db_mat(fMask, :));
            set(ax, 'YDir', 'normal', 'CLim', cLim, 'FontSize', 11);
            colormap(ax, 'jet');
            colorbar(ax);
            ylabel(ax, yLbl, 'FontSize', 11);
        end
        
        function render_mod(~, ax, fm_vec, f_vec, M_db, fModMax, fMax, cLim, titleStr, showYLbl)
            fMask  = (f_vec <= fMax);
            fmMask = (fm_vec <= fModMax);
            imagesc(ax, fm_vec(fmMask), f_vec(fMask), M_db(fMask, fmMask));
            set(ax, 'YDir', 'normal', 'CLim', cLim, 'FontSize', 11);
            colormap(ax, 'jet');
            title(ax, titleStr, 'FontSize', 12);
            if showYLbl
                ylabel(ax, 'ECG Freq (Hz)', 'FontSize', 11);
            end
        end
    end
end
