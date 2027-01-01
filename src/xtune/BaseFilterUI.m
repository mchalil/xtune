classdef BaseFilterUI < handle
    % Base UI class providing a shared dual-Y-axis Magnitude (blue) & Phase (gray)
    % frequency response plot and change notification for all filter tab views.
    properties
        FilterObj = [];
        ParentTab = [];
        OnChangeCallback = [];
        
        AxMag = [];
        AxPhase = [];
        LineMag = [];
        LinePhase = [];
        YLimMag = [-60, 5];
        XMaxFreq = 100;
        TitleStr = 'Frequency Response';
    end
    
    methods
        function obj = BaseFilterUI(parentTab, filterObj, onChangeCb)
            obj.ParentTab = parentTab;
            obj.FilterObj = filterObj;
            obj.OnChangeCallback = onChangeCb;
        end
        
        function build_freq_plots(obj, plotPos, yLimMag, titleStr, xMaxFreq)
            if nargin < 2 || isempty(plotPos),  plotPos = [0.16 0.12 0.68 0.54]; end
            if nargin < 3 || isempty(yLimMag),  yLimMag = [-60, 5]; end
            if nargin < 4 || isempty(titleStr), titleStr = 'Frequency Response (Mag & Phase)'; end
            if nargin < 5 || isempty(xMaxFreq), xMaxFreq = min(100, obj.FilterObj.Fs / 2); end
            
            obj.YLimMag  = yLimMag;
            obj.TitleStr = titleStr;
            obj.XMaxFreq = xMaxFreq;
            
            [f, mag_db, phase_deg] = obj.compute_freqz();
            xlim_vec = [0, obj.XMaxFreq];
            
            blue_rgb = [0.0 0.35 0.85];
            gray_rgb = [0.55 0.55 0.55];
            
            % 1. Left Y-Axis: Magnitude (dB) in Blue
            obj.AxMag = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', plotPos, 'Box', 'off', 'YAxisLocation', 'left');
            obj.LineMag = line('Parent', obj.AxMag, 'XData', f, 'YData', mag_db, ...
                'Color', blue_rgb, 'LineWidth', 1.4);
            set(obj.AxMag, 'XLim', xlim_vec, 'YLim', obj.YLimMag, ...
                'XLimMode', 'manual', 'YLimMode', 'manual', ...
                'YColor', blue_rgb);
            ylabel(obj.AxMag, 'Mag (dB)');
            xlabel(obj.AxMag, 'Frequency (Hz)');
            title(obj.AxMag, obj.TitleStr);
            grid(obj.AxMag, 'on');
            
            % 2. Right Y-Axis: Phase (deg) in Gray (Transparent overlaid axes)
            obj.AxPhase = axes('Parent', obj.ParentTab, 'Units', 'normalized', ...
                'Position', plotPos, 'Color', 'none', 'Box', 'off', ...
                'YAxisLocation', 'right', 'XTick', [], 'HitTest', 'off');
            obj.LinePhase = line('Parent', obj.AxPhase, 'XData', f, 'YData', phase_deg, ...
                'Color', gray_rgb, 'LineWidth', 1.1, 'LineStyle', '--');
            set(obj.AxPhase, 'XLim', xlim_vec, 'YLim', [-200, 200], ...
                'XLimMode', 'manual', 'YLimMode', 'manual', ...
                'YColor', gray_rgb);
            ylabel(obj.AxPhase, 'Phase (deg)');
        end
        
        function [f, mag_db, phase_deg] = compute_freqz(obj)
            pkg load signal;
            f = linspace(0, obj.FilterObj.Fs / 2, 512)';
            mag_db = zeros(size(f));
            phase_deg = zeros(size(f));
        end
        
        function sync_from_model(obj)
            obj.update_freq_plots();
        end
        
        function update_freq_plots(obj)
            if isempty(obj.LineMag) || ~ishandle(obj.LineMag)
                return;
            end
            [f, mag_db, phase_deg] = obj.compute_freqz();
            set(obj.LineMag,   'XData', f(:), 'YData', mag_db(:));
            set(obj.LinePhase, 'XData', f(:), 'YData', phase_deg(:));
            drawnow();
        end
        
        function notify_change(obj)
            obj.update_freq_plots();
            if ~isempty(obj.OnChangeCallback)
                obj.OnChangeCallback();
            end
        end
    end
end