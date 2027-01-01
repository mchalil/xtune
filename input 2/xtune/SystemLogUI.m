classdef SystemLogUI < handle
    % Reusable scrollable System Log UI component for status, warning, and error messages.
    properties
        ParentFig = [];
        Panel = [];
        TxtLog = [];
        LogLines = {};
        MaxLines = 100;
    end
    
    methods
        function obj = SystemLogUI(parentFig, pos, titleStr)
            if nargin < 2 || isempty(pos)
                pos = [0.01 0.02 0.20 0.18];
            end
            if nargin < 3 || isempty(titleStr)
                titleStr = 'System Log';
            end
            obj.ParentFig = parentFig;
            obj.build(pos, titleStr);
        end
        
        function build(obj, pos, titleStr)
            obj.Panel = uipanel('Parent', obj.ParentFig, 'Title', titleStr, ...
                'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', pos);
            
            obj.TxtLog = uicontrol('Parent', obj.Panel, 'Style', 'edit', ...
                'Max', 2, 'Min', 0, ...
                'Units', 'normalized', 'Position', [0.03 0.05 0.94 0.76], ...
                'HorizontalAlignment', 'left', ...
                'BackgroundColor', [0.98 0.98 0.98], ...
                'FontName', 'Monospaced', 'FontSize', 8.5, ...
                'String', {});
            
            uicontrol('Parent', obj.Panel, 'Style', 'pushbutton', ...
                'String', 'Clear', 'FontSize', 7.5, ...
                'Units', 'normalized', 'Position', [0.76 0.83 0.21 0.14], ...
                'Callback', @(~,~) obj.clear());
            
            obj.write_log('INFO', 'xtune ready.');
        end
        
        function write_log(obj, level, msg)
            if isempty(obj.TxtLog) || ~ishandle(obj.TxtLog)
                return;
            end
            ts = datestr(now, 'HH:MM:SS');
            lvl = upper(level);
            if iscell(msg)
                for k = 1:length(msg)
                    obj.LogLines{end+1} = sprintf('[%s] [%s] %s', ts, lvl, msg{k});
                end
            else
                obj.LogLines{end+1} = sprintf('[%s] [%s] %s', ts, lvl, msg);
            end
            
            if length(obj.LogLines) > obj.MaxLines
                obj.LogLines = obj.LogLines(end - obj.MaxLines + 1 : end);
            end
            set(obj.TxtLog, 'String', obj.LogLines);
            drawnow();
        end
        
        function clear(obj)
            obj.LogLines = {};
            if ~isempty(obj.TxtLog) && ishandle(obj.TxtLog)
                set(obj.TxtLog, 'String', {});
            end
        end
        
        function cb = get_callback(obj)
            cb = @(lvl, msg) obj.write_log(lvl, msg);
        end
    end
end
