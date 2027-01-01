classdef SpectralEvalUI < handle
    % Evaluation tab displaying 3-way Spectral Domain PSD (Original vs. Noisy vs. Filtered).
    properties
        ParentTab = [];
        Engine = [];
        LblStatus = [];
        AxPSD = [];
        LineOrig = [];
        LineNoisy = [];
        LineFilt = [];
    end
    
    methods
        function obj = SpectralEvalUI(parentTab, engine)
            obj.ParentTab = parentTab;
            obj.Engine = engine;
            obj.build();
        end
        
        function build(obj)
            obj.LblStatus = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'Click "Evaluate All" below to compare PSDs.', ...
                'FontWeight', 'bold', 'FontSize', 8, 'Units', 'normalized', ...
                'Position', [0.04 0.90 0.92 0.07], ...
                'HorizontalAlignment', 'left');
            
            obj.AxPSD = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.14 0.14 0.82 0.72], 'FontSize', 8);
            
            obj.LineOrig  = line('Parent', obj.AxPSD, 'XData', [0 1], 'YData', [0 0], ...
                'Color', [0.20 0.65 0.35], 'LineWidth', 1.1, 'DisplayName', 'Orig');
            obj.LineNoisy = line('Parent', obj.AxPSD, 'XData', [0 1], 'YData', [0 0], ...
                'Color', [0.70 0.70 0.70], 'LineWidth', 1.0, 'DisplayName', 'Noisy');
            obj.LineFilt  = line('Parent', obj.AxPSD, 'XData', [0 1], 'YData', [0 0], ...
                'Color', [0.10 0.40 0.85], 'LineWidth', 1.3, 'DisplayName', 'Filt');
            
            grid(obj.AxPSD, 'on');
            set(obj.AxPSD, 'XLim', [0, min(100, obj.Engine.Fs / 2)], 'YLim', [-100, 10], ...
                'XLimMode', 'manual', 'YLimMode', 'manual');
            xlabel(obj.AxPSD, 'Frequency (Hz)');
            ylabel(obj.AxPSD, 'PSD (dB/Hz)');
            title(obj.AxPSD, '3-Way Power Spectral Density (Orig / Noisy / Filt)');
            legend(obj.AxPSD, 'Location', 'northeast', 'AutoUpdate', 'off');
        end
        
        function mark_stale(obj)
            if ~isempty(obj.LblStatus) && ishandle(obj.LblStatus)
                set(obj.LblStatus, 'String', 'Params changed — click "Evaluate All" below.');
            end
        end
        
        function refresh(obj)
            io  = obj.Engine.IO;
            svc = io.ActiveService;
            if isempty(io.RawSignal) || isempty(obj.Engine.ProcessedSignal)
                return;
            end
            
            origSig = io.BaseSignal;
            if isempty(origSig), origSig = io.RawSignal; end
            
            [f_o, psd_o] = svc.compute_psd(origSig);
            [f_n, psd_n] = svc.compute_psd(io.RawSignal);
            [f_f, psd_f] = svc.compute_psd(obj.Engine.ProcessedSignal);
            
            set(obj.LineOrig,  'XData', f_o, 'YData', psd_o);
            set(obj.LineNoisy, 'XData', f_n, 'YData', psd_n);
            set(obj.LineFilt,  'XData', f_f, 'YData', psd_f);
            set(obj.AxPSD, 'XLim', [0, min(100, obj.Engine.Fs / 2)]);
            
            humIdx = (f_f >= 48 & f_f <= 62);
            humDrop = mean(psd_n(humIdx)) - mean(psd_f(humIdx));
            set(obj.LblStatus, 'String', sprintf('50/60Hz Band Drop: %.1f dB | Fs: %d Hz', ...
                humDrop, obj.Engine.Fs));
        end
    end
end
