classdef ModSpecEvalUI < handle
    % Evaluation tab displaying 3-way 2D Modulated Spectrograms (f_mod vs. ECG f)
    % computed as part of mSQI.
    properties
        ParentTab = [];
        Engine = [];
        LblStatus = [];
        AxOrig = [];
        AxNoisy = [];
        AxFilt = [];
    end
    
    methods
        function obj = ModSpecEvalUI(parentTab, engine)
            obj.ParentTab = parentTab;
            obj.Engine = engine;
            obj.build();
        end
        
        function build(obj)
            obj.LblStatus = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'Click "Evaluate All" below for 2D Modulated Spectrograms.', ...
                'FontWeight', 'bold', 'FontSize', 8, 'Units', 'normalized', ...
                'Position', [0.04 0.90 0.92 0.07], ...
                'HorizontalAlignment', 'left');
            
            obj.AxOrig  = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.11 0.14 0.25 0.70], 'FontSize', 7.5);
            title(obj.AxOrig, 'Orig ModSpec');
            ylabel(obj.AxOrig, 'ECG Freq (Hz)');
            
            obj.AxNoisy = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.41 0.14 0.25 0.70], 'FontSize', 7.5);
            title(obj.AxNoisy, 'Noisy ModSpec');
            xlabel(obj.AxNoisy, 'Modulation Freq (Hz)');
            
            obj.AxFilt  = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.71 0.14 0.25 0.70], 'FontSize', 7.5);
            title(obj.AxFilt, 'Filt ModSpec');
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
            
            [fm_o, f_o, M_o, ms_o] = svc.compute_mod_spectrogram(origSig);
            [fm_n, f_n, M_n, ms_n] = svc.compute_mod_spectrogram(io.RawSignal);
            [fm_f, f_f, M_f, ms_f] = svc.compute_mod_spectrogram(obj.Engine.ProcessedSignal);
            
            fMax    = min(70, obj.Engine.Fs / 2);
            fModMax = min(12, max(fm_f));
            cMax    = max([max(M_o(:)), max(M_n(:)), max(M_f(:))]);
            cLim    = [cMax - 55, cMax];
            
            obj.plot_mod(obj.AxOrig,  fm_o, f_o, M_o, fModMax, fMax, cLim, sprintf('Orig (%.2f)', ms_o), true);
            obj.plot_mod(obj.AxNoisy, fm_n, f_n, M_n, fModMax, fMax, cLim, sprintf('Noisy (%.2f)', ms_n), false);
            obj.plot_mod(obj.AxFilt,  fm_f, f_f, M_f, fModMax, fMax, cLim, sprintf('Filt (%.2f)', ms_f), false);
            xlabel(obj.AxNoisy, 'Modulation Freq (Hz)');
            
            set(obj.LblStatus, 'String', sprintf('MS-QI: Orig=%.2f | Noisy=%.2f | Filt=%.2f', ...
                ms_o, ms_n, ms_f));
        end
        
        function plot_mod(obj, ax, fm_vec, f_vec, M_db, fModMax, fMax, cLim, titleStr, showYLbl)
            fMask  = (f_vec <= fMax);
            fmMask = (fm_vec <= fModMax);
            imagesc(ax, fm_vec(fmMask), f_vec(fMask), M_db(fMask, fmMask));
            set(ax, 'YDir', 'normal', 'CLim', cLim, 'FontSize', 7.5);
            colormap(ax, 'jet');
            title(ax, titleStr);
            if showYLbl
                ylabel(ax, 'ECG Freq (Hz)');
            end
        end
    end
end
