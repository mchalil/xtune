classdef MAFilterUI < BaseFilterUI
    properties
        LblWin = [];
        SldWin = [];
        ChkLowpass = [];
    end
    
    methods
        function obj = MAFilterUI(parentTab, filterObj, onChangeCb)
            obj@BaseFilterUI(parentTab, filterObj, onChangeCb);
            obj.build();
        end
        
        function build(obj)
            winSec = obj.FilterObj.WindowSize / obj.FilterObj.Fs;
            
            obj.LblWin = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Window: %.2f s (%d samples)', winSec, obj.FilterObj.WindowSize), ...
                'Units', 'normalized', 'Position', [0.06 0.90 0.88 0.045], ...
                'HorizontalAlignment', 'left');
            
            obj.SldWin = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 0.02, 'Max', 1.50, 'Value', max(0.02, min(1.50, winSec)), ...
                'Units', 'normalized', 'Position', [0.06 0.845 0.88 0.045], ...
                'Callback', @(~,~) obj.on_change());
            
            isLP = strcmpi(obj.FilterObj.Mode, 'lowpass');
            obj.ChkLowpass = uicontrol('Parent', obj.ParentTab, 'Style', 'checkbox', ...
                'String', 'Lowpass Mode (Unchecked = Baseline Remove)', ...
                'Value', isLP, 'Units', 'normalized', ...
                'Position', [0.06 0.77 0.88 0.055], ...
                'Callback', @(~,~) obj.on_change());
            
            % Delegate Magnitude + Phase plot creation to BaseFilterUI
                obj.build_freq_plots([0.16 0.12 0.68 0.56], [-60, 5], 'MA Frequency Response');

        end
        
        function [f, mag_db, phase_deg] = compute_freqz(obj)
            if isempty(obj.FilterObj.b), obj.FilterObj.design(); end
            b_lp = obj.FilterObj.b;
            
            if strcmpi(obj.FilterObj.Mode, 'baseline_remove')
                N = length(b_lp);
                b_eff = -b_lp;
                mid = ceil(N / 2);
                b_eff(mid) = b_eff(mid) + 1;
            else
                b_eff = b_lp;
            end
            
            [h, f] = freqz(b_eff, 1, 1024, obj.FilterObj.Fs);
            if obj.FilterObj.ZeroPhase
                mag_db = 20 * log10(abs(h).^2 + eps);
                phase_deg = zeros(size(f));
            else
                mag_db = 20 * log10(abs(h) + eps);
                phase_deg = unwrap(angle(h)) * (180 / pi);
            end
        end
        
        function on_change(obj)
            winSec = get(obj.SldWin, 'Value');
            obj.FilterObj.WindowSize = max(1, round(winSec * obj.FilterObj.Fs));
            
            if logical(get(obj.ChkLowpass, 'Value'))
                obj.FilterObj.Mode = 'lowpass';
            else
                obj.FilterObj.Mode = 'baseline_remove';
            end
            
            obj.FilterObj.design();
            set(obj.LblWin, 'String', sprintf('Window: %.2f s (%d samples)', ...
                obj.FilterObj.WindowSize / obj.FilterObj.Fs, obj.FilterObj.WindowSize));
            
            obj.notify_change();
        end

                function sync_from_model(obj)
            winSec = obj.FilterObj.WindowSize / obj.FilterObj.Fs;
            set(obj.SldWin, 'Value', max(0.02, min(1.50, winSec)));
            set(obj.ChkLowpass, 'Value', strcmpi(obj.FilterObj.Mode, 'lowpass'));
            set(obj.LblWin, 'String', sprintf('Window: %.2f s (%d samples)', ...
                winSec, obj.FilterObj.WindowSize));
            obj.update_freq_plots();
        end

        
    end
end
