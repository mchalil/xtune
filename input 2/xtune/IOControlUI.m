classdef IOControlUI < handle
    % Base UI controller for I/O and Parameter tabs.
    % Holds shared Engine references and common logging / plot-refresh helpers.
    properties
        ParentTab = [];
        Engine = [];
        OnChangeCallback = [];
        OnFitAxesCallback = [];
        OnLogCallback = [];
    end
    
    methods
        function obj = IOControlUI(parentTab, engine, onChangeCb, onFitAxesCb, onLogCb)
            obj.ParentTab = parentTab;
            obj.Engine = engine;
            if nargin > 2, obj.OnChangeCallback = onChangeCb; end
            if nargin > 3, obj.OnFitAxesCallback = onFitAxesCb; end
            if nargin > 4, obj.OnLogCallback = onLogCb; end
        end
        
        function write_log(obj, level, msg)
            if ~isempty(obj.OnLogCallback)
                obj.OnLogCallback(level, msg);
            end
        end

        
        function trigger_callback(obj)
            if ~isempty(obj.OnChangeCallback)
                obj.OnChangeCallback();
            end
        end
        
        function request_fit_axes(obj)
            if ~isempty(obj.OnFitAxesCallback)
                obj.OnFitAxesCallback();
            end
        end
    end
end
