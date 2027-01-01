classdef FIRFilterUI < BaseFilterUI
    properties
        CenterFreq = 50;
        HalfBW = 2.0;
        Chk60Hz = [];
        LblOrder = [];
        SldOrder = [];
        LblBW = [];
        SldBW = [];
    end
    
    methods
        function obj = FIRFilterUI(parentTab, filterObj, onChangeCb)
            obj@BaseFilterUI(parentTab, filterObj, onChangeCb);
            if numel(filterObj.CutoffFreq) == 2
                obj.CenterFreq = mean(filterObj.CutoffFreq);
                obj.HalfBW = (filterObj.CutoffFreq(2) - filterObj.CutoffFreq(1)) / 2;
            end
            obj.build();
        end
        
        function build(obj)
            is60 = (round(obj.CenterFreq) == 60);
            obj.Chk60Hz = uicontrol('Parent', obj.ParentTab, 'Style', 'checkbox', ...
                'String', '60 Hz Notch (Unchecked = 50 Hz)', ...
                'Value', is60, 'Units', 'normalized', ...
                'Position', [0.06 0.91 0.88 0.05], ...
                'Callback', @(~,~) obj.on_change());
            
            obj.LblOrder = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('FIR Order: %d', obj.FilterObj.Order), ...
                'Units', 'normalized', 'Position', [0.06 0.855 0.88 0.04], ...
                'HorizontalAlignment', 'left');
            
            obj.SldOrder = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 40, 'Max', 300, 'Value', obj.FilterObj.Order, ...
                'Units', 'normalized', 'Position', [0.06 0.81 0.88 0.04], ...
                'Callback', @(~,~) obj.on_change());
            
            obj.LblBW = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Stopband Half-Width: +/- %.1f Hz', obj.HalfBW), ...
                'Units', 'normalized', 'Position', [0.06 0.755 0.88 0.04], ...
                'HorizontalAlignment', 'left');
            
            obj.SldBW = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 0.5, 'Max', 5.0, 'Value', obj.HalfBW, ...
                'Units', 'normalized', 'Position', [0.06 0.71 0.88 0.04], ...
                'Callback', @(~,~) obj.on_change());
            
            obj.build_freq_plots([0.16 0.12 0.68 0.50], [-80, 5], 'FIR Frequency Response');
        end
        
        function [f, mag_db, phase_deg] = compute_freqz(obj)
            if isempty(obj.FilterObj.b), obj.FilterObj.design(); end
            [h, f] = freqz(obj.FilterObj.b, 1, 1024, obj.FilterObj.Fs);
            if obj.FilterObj.ZeroPhase
                mag_db = 20 * log10(abs(h).^2 + eps);
                phase_deg = zeros(size(f));
            else
                mag_db = 20 * log10(abs(h) + eps);
                phase_deg = unwrap(angle(h)) * (180 / pi);
            end
        end
        
        function sync_from_model(obj)
            if numel(obj.FilterObj.CutoffFreq) == 2
                obj.CenterFreq = mean(obj.FilterObj.CutoffFreq);
                obj.HalfBW = (obj.FilterObj.CutoffFreq(2) - obj.FilterObj.CutoffFreq(1)) / 2;
            end
            set(obj.Chk60Hz,  'Value', round(obj.CenterFreq) == 60);
            set(obj.SldOrder, 'Value', max(40, min(300, obj.FilterObj.Order)));
            set(obj.SldBW,    'Value', max(0.5, min(5.0, obj.HalfBW)));
            set(obj.LblOrder, 'String', sprintf('FIR Order: %d', obj.FilterObj.Order));
            set(obj.LblBW,    'String', sprintf('Stopband Half-Width: +/- %.1f Hz', obj.HalfBW));
            obj.update_freq_plots();
        end
        
        function on_change(obj)
            if logical(get(obj.Chk60Hz, 'Value'))
                obj.CenterFreq = 60;
            else
                obj.CenterFreq = 50;
            end
            
            ord = round(get(obj.SldOrder, 'Value'));
            if mod(ord, 2) ~= 0, ord = ord + 1; end
            obj.HalfBW = get(obj.SldBW, 'Value');
            
            obj.FilterObj.Order = ord;
            obj.FilterObj.CutoffFreq = [obj.CenterFreq - obj.HalfBW, obj.CenterFreq + obj.HalfBW];
            obj.FilterObj.design();
            
            set(obj.LblOrder, 'String', sprintf('FIR Order: %d', obj.FilterObj.Order));
            set(obj.LblBW, 'String', sprintf('Stopband Half-Width: +/- %.1f Hz', obj.HalfBW));
            
            obj.notify_change();
        end
    end
end
