classdef EvalActionBarUI < handle
    % Shared bottom-right action bar:
    % "Save JSON" | "Load JSON" | "Reset" | "Save & Exit" | "Run"
    properties
        ParentFig = [];
        Engine = [];
        EvalViews = {};
        ConfigMgr = [];
        OnConfigLoadedCallback = [];
        OnResetDefaultsCallback = [];
        OnExitCallback = [];
        OnLogCallback = [];
        IsBusy = false;
        
        Panel = [];
        BtnRun = [];
        DefaultBtnColor = [0.94 0.94 0.94];
    end
    
    methods
        function obj = EvalActionBarUI(parentFig, pos, engine, evalViews, onLoadedCb, onResetCb, onExitCb, onLogCb)
            obj.ParentFig = parentFig;
            obj.Engine = engine;
            obj.EvalViews = evalViews;
            obj.ConfigMgr = ConfigManager();
            if nargin > 4, obj.OnConfigLoadedCallback = onLoadedCb; end
            if nargin > 5, obj.OnResetDefaultsCallback = onResetCb; end
            if nargin > 6, obj.OnExitCallback = onExitCb; end
            if nargin > 7, obj.OnLogCallback = onLogCb; end
            obj.build(pos);
        end
        
        function build(obj, pos)
            obj.Panel = uipanel('Parent', obj.ParentFig, 'BorderType', 'etchedin', ...
                'Units', 'normalized', 'Position', pos);
            
            uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Save JSON', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.01 0.12 0.195 0.76], ...
                'Callback', @(~,~) obj.on_save_json());
            
            uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Load JSON', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.215 0.12 0.195 0.76], ...
                'Callback', @(~,~) obj.on_load_json());
            
            uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Reset', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.42 0.12 0.14 0.76], ...
                'Callback', @(~,~) obj.on_reset_defaults());
            
            uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Save & Exit', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.57 0.12 0.22 0.76], ...
                'Callback', @(~,~) obj.on_exit());
            
            obj.BtnRun = uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Run', 'FontWeight', 'bold', 'FontSize', 8.5, ...
                'Units', 'normalized', 'Position', [0.80 0.12 0.19 0.76], ...
                'Callback', @(~,~) obj.on_evaluate_all());
            obj.DefaultBtnColor = get(obj.BtnRun, 'BackgroundColor');
        end
        
        function write_log(obj, level, msg)
            if ~isempty(obj.OnLogCallback)
                obj.OnLogCallback(level, msg);
            end
        end
        
        function on_evaluate_all(obj)
            if obj.IsBusy, return; end
            obj.IsBusy = true;
            set(obj.BtnRun, 'String', 'Running...', 'Enable', 'off', ...
                'BackgroundColor', [0.90 0.25 0.25], 'ForegroundColor', [1 1 1]);
            drawnow();
            
            try
                for i = 1:length(obj.EvalViews)
                    v = obj.EvalViews{i};
                    if ~isempty(v) && ismethod(v, 'refresh')
                        v.refresh();
                    end
                end
                obj.write_log('INFO', 'Evaluated SQI, Spectrum, Spectrogram & ModSpec.');
            catch err
                obj.write_log('ERROR', sprintf('Evaluation failed: %s', err.message));
            end
            
            set(obj.BtnRun, 'String', 'Run', 'Enable', 'on', ...
                'BackgroundColor', obj.DefaultBtnColor, 'ForegroundColor', [0 0 0]);
            obj.IsBusy = false;
            drawnow();
        end
        
        function on_save_json(obj)
            [fname, fpath] = uiputfile({'*.json', 'JSON Config (*.json)'}, ...
                'Save Tuned Configuration & SQI', 'xtune_tuned_config.json');
            if isequal(fname, 0), return; end
            [~, base, ext] = fileparts(fname);
            if isempty(ext), fname = [base '.json']; end
            
            lastReport = [];
            if ~isempty(obj.EvalViews)
                v1 = obj.EvalViews{1};
                if isprop(v1, 'LastReport') && ~isempty(v1.LastReport)
                    lastReport = v1.LastReport;
                end
                if ismethod(v1, 'read_thresholds')
                    [mTh, bTh] = v1.read_thresholds();
                    lastReport.Thresholds = struct('mSQI', mTh, 'bSQI', bTh);
                end
            end

            
            try
                fullp = fullfile(fpath, fname);
                obj.ConfigMgr.save_json(obj.Engine, fullp, lastReport);
                obj.write_log('INFO', sprintf('Saved JSON config & SQI to %s', fname));
            catch err
                obj.write_log('ERROR', sprintf('Save JSON failed: %s', err.message));
            end
        end
        
        function on_load_json(obj)
            [fname, fpath] = uigetfile({'*.json', 'JSON Config (*.json)'}, ...
                'Load Tuned Configuration');
            if isequal(fname, 0), return; end
            
            try
                fullp = fullfile(fpath, fname);
                obj.ConfigMgr.load_json(obj.Engine, fullp);
                obj.write_log('INFO', sprintf('Loaded JSON config: %s', fname));
                
                if ~isempty(obj.OnConfigLoadedCallback)
                    obj.OnConfigLoadedCallback();
                end

                cfg = obj.ConfigMgr.load_json(obj.Engine, fullp);
                obj.write_log('INFO', sprintf('Loaded JSON config: %s', fname));
                
                if isfield(cfg, 'SQI') && isfield(cfg.SQI, 'Thresholds') && ~isempty(obj.EvalViews)
                    th = cfg.SQI.Thresholds;
                    v1 = obj.EvalViews{1};
                    if ismethod(v1, 'set_thresholds')
                        mVal = 0.2; if isfield(th, 'mSQI'), mVal = th.mSQI; end
                        bVal = 0.6; if isfield(th, 'bSQI'), bVal = th.bSQI; end
                        v1.set_thresholds(mVal, bVal);
                    end
                end


                obj.on_evaluate_all();
            catch err
                obj.write_log('ERROR', sprintf('Load JSON failed: %s', err.message));
            end
        end
        
        function on_reset_defaults(obj)
            if ~isempty(obj.OnResetDefaultsCallback)
                obj.OnResetDefaultsCallback();
            end
        end
        
        function on_exit(obj)
            if ~isempty(obj.OnExitCallback)
                obj.OnExitCallback();
            elseif ~isempty(obj.ParentFig) && ishandle(obj.ParentFig)
                close(obj.ParentFig);
            end
        end
    end
end
