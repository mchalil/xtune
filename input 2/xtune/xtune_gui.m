classdef xtune_gui < handle
    properties
        Engine = [];
        SessionMgr = [];
        UI = struct();
        Logger = [];
        Tabs = [];
        EvalTabs = [];
        EvalBar = [];
        DataView = [];
        ParamView = [];
        TabViews = {};
        EvalView = [];
        SpecEvalView = [];
        SpectroEvalView = [];
        ModSpecEvalView = [];
    end
    
    methods
        function obj = xtune_gui(engineOrFs)
            if nargin == 0
                obj.Engine = xtune(360);
            elseif isa(engineOrFs, 'xtune')
                obj.Engine = engineOrFs;
            else
                obj.Engine = xtune(engineOrFs);
            end
            obj.SessionMgr = SessionManager();
            obj.build_ui();
        end
        
        function build_ui(obj)
            if exist('OCTAVE_VERSION', 'builtin')
                            graphics_toolkit('qt');
                            pkg load signal;
            end
            try
                graphics_toolkit('qt');
            catch
            end
            
            % Auto-restore last saved session via SessionManager
            [hasSession, restoredCfg, figPos] = obj.SessionMgr.restore_startup_session(obj.Engine);
            
            if isempty(obj.Engine.IO.RawSignal)
                obj.Engine.generate_demo_ecg(5);
            end
            obj.Engine.run();
            
            % Main Window (auto-saves session via SessionManager on close)
            obj.UI.Fig = figure('Name', 'xtune - Modular ECG Filter Tuner', ...
                'NumberTitle', 'off', 'Units', 'normalized', ...
                'Position', figPos, ...
                'CloseRequestFcn', @(~,~) obj.close_with_save());
            
            % --- RIGHT MIDDLE: Modular System Log Component ---
            obj.Logger = SystemLogUI(obj.UI.Fig, [0.71 0.09 0.28 0.23], 'System Log');
            
            cb = @() obj.on_pipeline_updated();
            fitCb = @() obj.reset_axes_limits();
            logCb = obj.Logger.get_callback();
            loadCfgCb = @() obj.SessionMgr.sync_gui(obj);
            resetCb = @() obj.SessionMgr.reset_defaults(obj);
            
            % --- LEFT TOP: Always-Visible Noise & Stage Controls ---
            obj.UI.PanelParam = uipanel('Parent', obj.UI.Fig, ...
                'Title', 'Noise & Stage Controls', ...
                'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.01 0.46 0.22 0.52]);
            obj.ParamView = ParamControlUI(obj.UI.PanelParam, obj.Engine, cb, logCb);
            
            % --- LEFT BOTTOM: Compact Tab Manager (Data | MA | FIR | SGol) ---
            obj.Tabs = TabManager(obj.UI.Fig, [0.01 0.02 0.22 0.43]);
            
            obj.UI.TabData = obj.Tabs.add_tab('Data');
            obj.DataView = DataIOUI(obj.UI.TabData, obj.Engine, cb, fitCb, logCb);
            
            numStages = length(obj.Engine.Pipeline.Stages);
            obj.TabViews = cell(1, numStages);
            
            for i = 1:numStages
                stg = obj.Engine.Pipeline.Stages{i};
                if isa(stg, 'MAFilter')
                    shortTitle = 'MA';
                elseif isa(stg, 'FIRFilter')
                    shortTitle = 'FIR';
                elseif isa(stg, 'SGolFilter')
                    shortTitle = 'SGol';
                else
                    shortTitle = sprintf('Flt%d', i);
                end
                
                stageTab = obj.Tabs.add_tab(shortTitle);
                obj.TabViews{i} = create_filter_ui(stageTab, stg, cb);
            end
            
            % --- MIDDLE COLUMN: Live Time & Frequency Plots ---
            gray_rgb = [0.7 0.7 0.7];
            
            obj.UI.AxTime = axes('Parent', obj.UI.Fig, 'Units', 'normalized', ...
                'Position', [0.28 0.56 0.41 0.37]);
            obj.UI.LineRawTime = plot(obj.UI.AxTime, obj.Engine.IO.TimeVec, obj.Engine.IO.RawSignal, ...
                'Color', gray_rgb, 'DisplayName', 'Raw ECG');
            hold(obj.UI.AxTime, 'on');
            obj.UI.LineProcTime = plot(obj.UI.AxTime, obj.Engine.IO.TimeVec, obj.Engine.ProcessedSignal, ...
                'b', 'LineWidth', 1.3, 'DisplayName', 'Filtered ECG');
            hold(obj.UI.AxTime, 'off');
            grid(obj.UI.AxTime, 'on');
            legend(obj.UI.AxTime, 'Location', 'northeast', 'AutoUpdate', 'off');
            xlabel(obj.UI.AxTime, 'Time (s)'); ylabel(obj.UI.AxTime, 'Amplitude (mV)');
            title(obj.UI.AxTime, sprintf('%s  |  %s', ...
                obj.Engine.IO.SourceLabel, obj.Engine.IO.SignalCategory));
            
            obj.UI.AxFreq = axes('Parent', obj.UI.Fig, 'Units', 'normalized', ...
                'Position', [0.28 0.09 0.41 0.37]);
            [f, raw_db, proc_db] = obj.Engine.compute_spectrum();
            obj.UI.LineRawFreq = plot(obj.UI.AxFreq, f, raw_db, ...
                'Color', gray_rgb, 'DisplayName', 'Raw Spectrum');
            hold(obj.UI.AxFreq, 'on');
            obj.UI.LineProcFreq = plot(obj.UI.AxFreq, f, proc_db, ...
                'r', 'LineWidth', 1.1, 'DisplayName', 'Filtered Spectrum');
            hold(obj.UI.AxFreq, 'off');
            grid(obj.UI.AxFreq, 'on');
            legend(obj.UI.AxFreq, 'Location', 'northeast', 'AutoUpdate', 'off');
            xlabel(obj.UI.AxFreq, 'Frequency (Hz)'); ylabel(obj.UI.AxFreq, 'Magnitude (dB)');
            title(obj.UI.AxFreq, 'Frequency-Domain Magnitude Spectrum');
            
            uicontrol('Parent', obj.UI.Fig, 'Style', 'pushbutton', ...
                'String', 'Fit Axes', 'FontSize', 9, 'Units', 'normalized', ...
                'Position', [0.62 0.945 0.07 0.035], ...
                'Callback', @(~,~) obj.reset_axes_limits());
            
            % --- RIGHT TOP: Multi-Tab Objective Evaluation Suite ---
            obj.EvalTabs = TabManager(obj.UI.Fig, [0.71 0.34 0.28 0.64]);
            
            tabSQI = obj.EvalTabs.add_tab('SQI');
            obj.EvalView = SQIEvalUI(tabSQI, obj.Engine, logCb);
            
            tabSpec = obj.EvalTabs.add_tab('Spectrum');
            obj.SpecEvalView = SpectralEvalUI(tabSpec, obj.Engine);
            
            tabSpectro = obj.EvalTabs.add_tab('Spectrogram');
            obj.SpectroEvalView = SpectrogramEvalUI(tabSpectro, obj.Engine);
            
            tabMod = obj.EvalTabs.add_tab('ModSpec');
            obj.ModSpecEvalView = ModSpecEvalUI(tabMod, obj.Engine);
            
            % --- RIGHT BOTTOM: Shared Action Bar (Save JSON | Load JSON | Reset | Run) ---

            exitCb = @() obj.close_with_save();
            allEvalViews = {obj.EvalView, obj.SpecEvalView, obj.SpectroEvalView, obj.ModSpecEvalView};
            obj.EvalBar = EvalActionBarUI(obj.UI.Fig, [0.71 0.02 0.28 0.055], ...
                obj.Engine, allEvalViews, loadCfgCb, resetCb, exitCb, logCb);


            if hasSession
                obj.SessionMgr.sync_gui(obj, restoredCfg);
                obj.Logger.write_log('INFO', 'Restored last session settings.');
            else
                obj.DataView.log_signal_metadata('Initial');
            end
            
            obj.reset_axes_limits();
        end
        
        function close_with_save(obj)
            obj.SessionMgr.save_session(obj);
            delete(obj.UI.Fig);
        end
        
        function reset_axes_limits(obj)
            sig_all = [obj.Engine.IO.RawSignal, obj.Engine.ProcessedSignal];
            y_min = min(sig_all);
            y_max = max(sig_all);
            pad = max(0.5, 0.25 * (y_max - y_min));
            
            set(obj.UI.AxTime, ...
                'XLim', [0, max(obj.Engine.IO.TimeVec)], ...
                'YLim', [y_min - pad, y_max + pad], ...
                'XLimMode', 'manual', ...
                'YLimMode', 'manual');
            
            set(obj.UI.AxFreq, ...
                'XLim', [0, min(100, obj.Engine.Fs / 2)], ...
                'YLim', [-120, 10], ...
                'XLimMode', 'manual', ...
                'YLimMode', 'manual');
        end
        
        function on_pipeline_updated(obj)
            if ~any(obj.Engine.StageEnabled)
                obj.Logger.write_log('WARN', 'All filter stages are disabled (signal passing unfiltered).');
            end
            obj.Engine.run();
            obj.refresh_plots();
        end
        
        function refresh_plots(obj)
            set(obj.UI.LineRawTime, 'XData', obj.Engine.IO.TimeVec, 'YData', obj.Engine.IO.RawSignal);
            set(obj.UI.LineProcTime, 'XData', obj.Engine.IO.TimeVec, 'YData', obj.Engine.ProcessedSignal);
            title(obj.UI.AxTime, sprintf('%s  |  %s', ...
                obj.Engine.IO.SourceLabel, obj.Engine.IO.SignalCategory));
            
            [f, raw_db, proc_db] = obj.Engine.compute_spectrum();
            set(obj.UI.LineRawFreq, 'XData', f, 'YData', raw_db);
            set(obj.UI.LineProcFreq, 'XData', f, 'YData', proc_db);
            
            if ~isempty(obj.EvalView),        obj.EvalView.mark_stale(); end
            if ~isempty(obj.SpecEvalView),    obj.SpecEvalView.mark_stale(); end
            if ~isempty(obj.SpectroEvalView), obj.SpectroEvalView.mark_stale(); end
            if ~isempty(obj.ModSpecEvalView), obj.ModSpecEvalView.mark_stale(); end
            drawnow();
        end
    end
end
