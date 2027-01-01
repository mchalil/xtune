classdef SpectrogramEvalUI < handle
    % Evaluation tab displaying 3-way STFT Spectrograms (Original, Noisy, Filtered).
    properties
        ParentTab = [];
        Engine = [];
        LblStatus = [];
        AxOrig = [];
        AxNoisy = [];
        AxFilt = [];
    end
    
    methods
        function obj = SpectrogramEvalUI(parentTab, engine)
            obj.ParentTab = parentTab;
            obj.Engine = engine;
            obj.build();
        end
        
        function build(obj)
            obj.LblStatus = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', 'Click "Evaluate All" below to compute spectrograms.', ...
                'FontWeight', 'bold', 'FontSize', 8, 'Units', 'normalized', ...
                'Position', [0.04 0.90 0.92 0.07], ...
                'HorizontalAlignment', 'left');
            
            obj.AxOrig  = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.13 0.65 0.83 0.21], 'FontSize', 7.5);
            title(obj.AxOrig, 'Original Spectrogram (Hz vs s)');
            
            obj.AxNoisy = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.13 0.38 0.83 0.21], 'FontSize', 7.5);
            title(obj.AxNoisy, 'Noisy Spectrogram (Hz vs s)');
            
            obj.AxFilt  = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', [0.13 0.11 0.83 0.21], 'FontSize', 7.5);
            title(obj.AxFilt, 'Filtered Spectrogram (Hz vs s)');
            xlabel(obj.AxFilt, 'Time (s)');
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
            
            [t_o, f_o, ~, db_o] = svc.compute_spectrogram(origSig);
            [t_n, f_n, ~, db_n] = svc.compute_spectrogram(io.RawSignal);
            [t_f, f_f, ~, db_f] = svc.compute_spectrogram(obj.Engine.ProcessedSignal);
            
            fMax = min(80, obj.Engine.Fs / 2);
            cLim = [max(max(db_n)) - 65, max(max(db_n))];
            
            obj.plot_tf(obj.AxOrig,  t_o, f_o, db_o, fMax, cLim, 'Original (Hz)');
            obj.plot_tf(obj.AxNoisy, t_n, f_n, db_n, fMax, cLim, 'Noisy (Hz)');
            obj.plot_tf(obj.AxFilt,  t_f, f_f, db_f, fMax, cLim, 'Filtered (Hz)');
            xlabel(obj.AxFilt, 'Time (s)');
            
            set(obj.LblStatus, 'String', sprintf('STFT Updated (0 - %d Hz, 250ms win)', round(fMax)));
        end
        
        function plot_tf(obj, ax, t_vec, f_vec, db_mat, fMax, cLim, yLbl)
            fMask = (f_vec <= fMax);
            imagesc(ax, t_vec, f_vec(fMask), db_mat(fMask, :));
            set(ax, 'YDir', 'normal', 'CLim', cLim, 'FontSize', 7.5);
            colormap(ax, 'jet');
            ylabel(ax, yLbl);
        end
    end
end
