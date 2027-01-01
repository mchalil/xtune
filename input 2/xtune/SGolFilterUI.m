classdef SGolFilterUI < BaseFilterUI
    properties
        LblOrder = [];
        SldOrder = [];
        LblFrame = [];
        SldFrame = [];
    end
    
    methods
        function obj = SGolFilterUI(parentTab, filterObj, onChangeCb)
            obj@BaseFilterUI(parentTab, filterObj, onChangeCb);
            obj.build();
        end
        
        function build(obj)
            obj.LblOrder = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Polynomial Order: %d', obj.FilterObj.PolyOrder), ...
                'Units', 'normalized', 'Position', [0.06 0.90 0.88 0.045], ...
                'HorizontalAlignment', 'left');
            
            obj.SldOrder = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 1, 'Max', 5, 'Value', obj.FilterObj.PolyOrder, ...
                'Units', 'normalized', 'Position', [0.06 0.845 0.88 0.045], ...
                'Callback', @(~,~) obj.on_change());
            
            obj.LblFrame = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Frame Length: %d samples', obj.FilterObj.FrameLen), ...
                'Units', 'normalized', 'Position', [0.06 0.775 0.88 0.045], ...
                'HorizontalAlignment', 'left');
            
            obj.SldFrame = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 5, 'Max', 51, 'Value', obj.FilterObj.FrameLen, ...
                'Units', 'normalized', 'Position', [0.06 0.72 0.88 0.045], ...
                'Callback', @(~,~) obj.on_change());
            
            obj.build_freq_plots([0.16 0.12 0.68 0.52], [-60, 5], 'SGol Frequency Response', obj.FilterObj.Fs / 2);

        end
        
        function [f, mag_db, phase_deg] = compute_freqz(obj)
            obj.FilterObj.design();
            B = sgolay(obj.FilterObj.PolyOrder, obj.FilterObj.FrameLen);
            mid = (obj.FilterObj.FrameLen + 1) / 2;
            b_sgol = B(mid, :);
            [h, f] = freqz(b_sgol, 1, 1024, obj.FilterObj.Fs);
            mag_db = 20 * log10(abs(h) + eps);
            
            w = 2 * pi * f / obj.FilterObj.Fs;
            h_zero_phase = h .* exp(1j * w * (mid - 1));
            phase_deg = angle(h_zero_phase) * (180 / pi);
        end
        
        function on_change(obj)
            obj.FilterObj.PolyOrder = round(get(obj.SldOrder, 'Value'));
            obj.FilterObj.FrameLen = round(get(obj.SldFrame, 'Value'));
            obj.FilterObj.design();
            
            set(obj.LblOrder, 'String', sprintf('Polynomial Order: %d', obj.FilterObj.PolyOrder));
            set(obj.LblFrame, 'String', sprintf('Frame Length: %d samples', obj.FilterObj.FrameLen));
            
            obj.notify_change();
        end
    end
end
