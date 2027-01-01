classdef SessionManager < handle
    % Manages GUI session auto-save/restore, reset-to-defaults, and widget synchronization.
    properties
        SessionFile = '.xtune_last_session.json';
        CfgMgr = [];
    end
    
    methods
        function obj = SessionManager(sessionFile)
            if nargin > 0 && ~isempty(sessionFile)
                obj.SessionFile = sessionFile;
            end
            obj.CfgMgr = ConfigManager();
        end
        
        function [hasSession, cfg, figPos] = restore_startup_session(obj, engine)
            figPos = [0.02 0.06 0.96 0.88];
            cfg = [];
            hasSession = (exist(obj.SessionFile, 'file') == 2);
            if ~hasSession
                return;
            end
            try
                cfg = obj.CfgMgr.load_json(engine, obj.SessionFile);
                if isfield(cfg, 'UIState') && isfield(cfg.UIState, 'FigPos')
                    p = cfg.UIState.FigPos(:)';
                    if numel(p) == 4 && all(p(3:4) > 0.2)
                        figPos = p;
                    end
                end
            catch
                hasSession = false;
                cfg = [];
            end
        end
        
        function save_session(obj, gui)
            try
                uiState.FigPos     = get(gui.UI.Fig, 'Position');
                uiState.LeftTabIdx = gui.Tabs.ActiveIndex;
                uiState.EvalTabIdx = gui.EvalTabs.ActiveIndex;
                
                lastReport = [];
                if ~isempty(gui.EvalView) && isprop(gui.EvalView, 'LastReport')
                    lastReport = gui.EvalView.LastReport;
                    if ismethod(gui.EvalView, 'read_thresholds')
                        [mTh, bTh] = gui.EvalView.read_thresholds();
                        lastReport.Thresholds = struct('mSQI', mTh, 'bSQI', bTh);
                    end
                end

                
                obj.CfgMgr.save_json(gui.Engine, obj.SessionFile, lastReport, uiState);
            catch
            end
        end
        
        function sync_gui(obj, gui, cfg)
            if nargin < 3, cfg = []; end
            engine = gui.Engine;
            
            % 1. Sync Noise & Stage Controls sliders/checkboxes
            if ~isempty(gui.ParamView)
                gui.ParamView.Engine = engine;
                gui.ParamView.sync_from_model();
            end
            
            % 2. Sync Data tab metadata log & MITDB dropdown selection
            if ~isempty(gui.DataView)
                gui.DataView.Engine = engine;
                gui.DataView.log_signal_metadata('Restored');
                tok = regexp(engine.IO.SourceLabel, 'MITDB\s+(\w+)', 'tokens');
                if ~isempty(tok)
                    idx = find(strcmp(WFDBECGService.MITDBRecords, tok{1}{1}), 1);
                    if ~isempty(idx) && ishandle(gui.DataView.PopMITDB)
                        set(gui.DataView.PopMITDB, 'Value', idx);
                    end
                end
            end
            
            % 3. Re-bind & sync each filter tab's sliders, checkboxes, and Bode plot
            numStages = length(engine.Pipeline.Stages);
            for i = 1:min(numStages, length(gui.TabViews))
                if ~isempty(gui.TabViews{i})
                    gui.TabViews{i}.FilterObj = engine.Pipeline.Stages{i};
                    gui.TabViews{i}.sync_from_model();
                end
            end
            
            % 4. Re-bind Evaluation views to current Engine
            if ~isempty(gui.EvalBar),         gui.EvalBar.Engine = engine; end
            if ~isempty(gui.EvalView),        gui.EvalView.Engine = engine; end
            if ~isempty(gui.SpecEvalView),    gui.SpecEvalView.Engine = engine; end
            if ~isempty(gui.SpectroEvalView), gui.SpectroEvalView.Engine = engine; end
            if ~isempty(gui.ModSpecEvalView), gui.ModSpecEvalView.Engine = engine; end
            
            % 5. Restore active tab indices if present in UIState
            if ~isempty(cfg) && isfield(cfg, 'UIState')
                us = cfg.UIState;
                if isfield(us, 'LeftTabIdx') && ~isempty(gui.Tabs) && us.LeftTabIdx <= length(gui.Tabs.Panels)
                    gui.Tabs.select_tab(us.LeftTabIdx);
                end
                if isfield(us, 'EvalTabIdx') && ~isempty(gui.EvalTabs) && us.EvalTabIdx <= length(gui.EvalTabs.Panels)
                    gui.EvalTabs.select_tab(us.EvalTabIdx);
                end
            end
                        % Restore SQI Thresholds if saved in JSON
            if ~isempty(cfg) && isfield(cfg, 'SQI') && isfield(cfg.SQI, 'Thresholds')
                th = cfg.SQI.Thresholds;
                if ~isempty(gui.EvalView) && ismethod(gui.EvalView, 'set_thresholds')
                    mVal = 0.2; if isfield(th, 'mSQI'), mVal = th.mSQI; end
                    bVal = 0.6; if isfield(th, 'bSQI'), bVal = th.bSQI; end
                    gui.EvalView.set_thresholds(mVal, bVal);
                end
            end

            % 6. Refresh Time/Freq plots & re-fit axes bounds
            gui.refresh_plots();
            gui.reset_axes_limits();
        end
        
        function reset_defaults(obj, gui)
            if exist(obj.SessionFile, 'file') == 2
                delete(obj.SessionFile);
            end
            gui.Engine = xtune(360);
            gui.Engine.generate_demo_ecg(5);
            gui.Engine.run();
            
            obj.sync_gui(gui, []);
            if ~isempty(gui.Tabs),     gui.Tabs.select_tab(1); end
            if ~isempty(gui.EvalTabs), gui.EvalTabs.select_tab(1); end
            if ~isempty(gui.Logger)
                gui.Logger.write_log('INFO', 'Reset all parameters & filters to factory defaults.');
            end
        end
    end
end
