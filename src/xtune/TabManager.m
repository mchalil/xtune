classdef TabManager < handle
    properties
        Container = [];
        Buttons = {};
        Panels = {};
        Titles = {};
        ActiveIndex = 1;
    end
    
    methods
        function obj = TabManager(parentFig, pos)
            if nargin < 2
                pos = [0.01 0.21 0.34 0.77];
            end
            obj.Container = uipanel('Parent', parentFig, ...
                'Units', 'normalized', 'Position', pos, ...
                'BorderType', 'etchedin');
        end
        
        function pnl = add_tab(obj, titleStr)
            idx = length(obj.Panels) + 1;
            obj.Titles{idx} = titleStr;
            
            pnl = uipanel('Parent', obj.Container, ...
                'Units', 'normalized', 'Position', [0.01 0.01 0.98 0.91], ...
                'BorderType', 'none', 'Visible', 'off');
            obj.Panels{idx} = pnl;
            
            btn = uicontrol('Parent', obj.Container, 'Style', 'pushbutton', ...
                'String', titleStr, 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.01 0.925 0.19 0.065], ...
                'Callback', @(~,~) obj.select_tab(idx));
            obj.Buttons{idx} = btn;
            
            obj.relayout_buttons();
            if idx == 1
                obj.select_tab(1);
            end
        end
        
        function relayout_buttons(obj)
            n = length(obj.Buttons);
            if n == 0, return; end
            w = 0.98 / n;
            for i = 1:n
                x = 0.01 + (i - 1) * w;
                set(obj.Buttons{i}, 'Position', [x, 0.925, w, 0.065]);
            end
        end
        
        function select_tab(obj, idx)
            obj.ActiveIndex = idx;
            for i = 1:length(obj.Panels)
                if i == idx
                    set(obj.Panels{i}, 'Visible', 'on');
                    set(obj.Buttons{i}, 'FontWeight', 'bold', ...
                        'BackgroundColor', [0.82 0.89 0.98]);
                else
                    set(obj.Panels{i}, 'Visible', 'off');
                    set(obj.Buttons{i}, 'FontWeight', 'normal', ...
                        'BackgroundColor', [0.94 0.94 0.94]);
                end
            end
        end
    end
end
