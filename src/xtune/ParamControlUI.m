classdef ParamControlUI < IOControlUI
    % Persistent Parameter & Stage Control view: Noise Injection Sliders & Pipeline Stage Toggles.
    properties
        LblDC = [];
        SldDC = [];
        LblWander = [];
        SldWander = [];
        Chk60Hz = [];
        LblHum = [];
        SldHum = [];
        LblAWGN = [];
        SldAWGN = [];
        StageChks = {};
    end
    
    methods
        function obj = ParamControlUI(parentTab, engine, onChangeCb, onLogCb)
            if nargin < 4, onLogCb = []; end
            obj@IOControlUI(parentTab, engine, onChangeCb, [], onLogCb);
            obj.build();
        end
        
        function build(obj)
            svc = obj.Engine.IO.ActiveService;
            
            % Section 1: Noise & Artifact Injection
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '1. Noise Injection', 'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.885 0.90 0.045], ...
                'HorizontalAlignment', 'left');
            
            % DC Offset Slider
            obj.LblDC = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('DC Offset: %.2f mV', svc.DCOffset), 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.835 0.90 0.038], ...
                'HorizontalAlignment', 'left');
            obj.SldDC = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', -2.0, 'Max', 2.0, 'Value', svc.DCOffset, ...
                'Units', 'normalized', 'Position', [0.05 0.795 0.90 0.038], ...
                'Callback', @(~,~) obj.on_noise_changed());
            
            % Baseline Wander Slider
            obj.LblWander = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Baseline Wander: %.2f mV', svc.BaselineWanderAmp), 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.74 0.90 0.038], ...
                'HorizontalAlignment', 'left');
            obj.SldWander = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 0.0, 'Max', 1.5, 'Value', svc.BaselineWanderAmp, ...
                'Units', 'normalized', 'Position', [0.05 0.70 0.90 0.038], ...
                'Callback', @(~,~) obj.on_noise_changed());
            
            % Power-Line Frequency Checkbox
            is60 = (round(svc.PowerlineNoiseFreq) == 60);
            obj.Chk60Hz = uicontrol('Parent', obj.ParentTab, 'Style', 'checkbox', ...
                'String', 'Use 60 Hz Hum (Unchecked = 50 Hz)', 'FontSize', 9, ...
                'Value', is60, 'Units', 'normalized', ...
                'Position', [0.05 0.635 0.90 0.05], ...
                'Callback', @(~,~) obj.on_noise_changed());
            
            obj.LblHum = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('Power Hum (%dHz): %.2f mV', ...
                svc.PowerlineNoiseFreq, svc.PowerlineAmp), 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.585 0.90 0.038], ...
                'HorizontalAlignment', 'left');
            obj.SldHum = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 0.0, 'Max', 1.0, 'Value', svc.PowerlineAmp, ...
                'Units', 'normalized', 'Position', [0.05 0.545 0.90 0.038], ...
                'Callback', @(~,~) obj.on_noise_changed());
            
            % White Noise Slider
            obj.LblAWGN = uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', sprintf('White Noise (RMS): %.3f mV', svc.WhiteNoiseAmp), 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.49 0.90 0.038], ...
                'HorizontalAlignment', 'left');
            obj.SldAWGN = uicontrol('Parent', obj.ParentTab, 'Style', 'slider', ...
                'Min', 0.0, 'Max', 0.5, 'Value', svc.WhiteNoiseAmp, ...
                'Units', 'normalized', 'Position', [0.05 0.45 0.90 0.038], ...
                'Callback', @(~,~) obj.on_noise_changed());
            
            % Quick Zero-Noise Button
            uicontrol('Parent', obj.ParentTab, 'Style', 'pushbutton', ...
                'String', 'Zero Extra Noise', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.37 0.90 0.06], ...
                'Callback', @(~,~) obj.on_zero_noise());
            
            % Section 2: Dynamic Filter Stage Enable/Bypass Toggles
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '2. Active Filter Stages', 'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.29 0.90 0.045], ...
                'HorizontalAlignment', 'left');
            
            numStages = length(obj.Engine.Pipeline.Stages);
            if length(obj.Engine.StageEnabled) ~= numStages
                obj.Engine.StageEnabled = true(1, numStages);
            end
            obj.StageChks = cell(1, numStages);
            
            for i = 1:numStages
                stg = obj.Engine.Pipeline.Stages{i};
                yPos = 0.225 - (i - 1) * 0.065;
                obj.StageChks{i} = uicontrol('Parent', obj.ParentTab, 'Style', 'checkbox', ...
                    'String', sprintf('Stage %d: %s', i, stg.Name), 'FontSize', 9, ...
                    'Value', obj.Engine.StageEnabled(i), ...
                    'Units', 'normalized', 'Position', [0.05 yPos 0.90 0.05], ...
                    'Callback', @(~,~) obj.on_stage_toggled());
            end
        end
        
        function sync_from_model(obj)
            svc = obj.Engine.IO.ActiveService;
            set(obj.SldDC,     'Value', max(-2.0, min(2.0, svc.DCOffset)));
            set(obj.SldWander, 'Value', max(0.0,  min(1.5, svc.BaselineWanderAmp)));
            set(obj.SldHum,    'Value', max(0.0,  min(1.0, svc.PowerlineAmp)));
            set(obj.SldAWGN,   'Value', max(0.0,  min(0.5, svc.WhiteNoiseAmp)));
            set(obj.Chk60Hz,   'Value', round(svc.PowerlineNoiseFreq) == 60);
            
            set(obj.LblDC,     'String', sprintf('DC Offset: %.2f mV', svc.DCOffset));
            set(obj.LblWander, 'String', sprintf('Baseline Wander: %.2f mV', svc.BaselineWanderAmp));
            set(obj.LblHum,    'String', sprintf('Power Hum (%dHz): %.2f mV', ...
                svc.PowerlineNoiseFreq, svc.PowerlineAmp));
            set(obj.LblAWGN,   'String', sprintf('White Noise (RMS): %.3f mV', svc.WhiteNoiseAmp));
            
            for i = 1:min(length(obj.StageChks), length(obj.Engine.StageEnabled))
                set(obj.StageChks{i}, 'Value', logical(obj.Engine.StageEnabled(i)));
            end
        end
        
        function on_noise_changed(obj)
            io  = obj.Engine.IO;
            svc = io.ActiveService;
            
            svc.DCOffset          = get(obj.SldDC, 'Value');
            svc.BaselineWanderAmp = get(obj.SldWander, 'Value');
            svc.PowerlineAmp      = get(obj.SldHum, 'Value');
            svc.WhiteNoiseAmp     = get(obj.SldAWGN, 'Value');
            
            if logical(get(obj.Chk60Hz, 'Value'))
                svc.PowerlineNoiseFreq = 60;
            else
                svc.PowerlineNoiseFreq = 50;
            end
            
            set(obj.LblDC,     'String', sprintf('DC Offset: %.2f mV', svc.DCOffset));
            set(obj.LblWander, 'String', sprintf('Baseline Wander: %.2f mV', svc.BaselineWanderAmp));
            set(obj.LblHum,    'String', sprintf('Power Hum (%dHz): %.2f mV', ...
                svc.PowerlineNoiseFreq, svc.PowerlineAmp));
            set(obj.LblAWGN,   'String', sprintf('White Noise (RMS): %.3f mV', svc.WhiteNoiseAmp));
            
            io.apply_noise();
            obj.trigger_callback();
        end
        
        function on_zero_noise(obj)
            set(obj.SldDC, 'Value', 0);
            set(obj.SldWander, 'Value', 0);
            set(obj.SldHum, 'Value', 0);
            set(obj.SldAWGN, 'Value', 0);
            obj.on_noise_changed();
            obj.write_log('INFO', 'Cleared all synthetic noise sliders to 0.');
        end
        
        function on_stage_toggled(obj)
            for i = 1:length(obj.StageChks)
                obj.Engine.StageEnabled(i) = logical(get(obj.StageChks{i}, 'Value'));
            end
            obj.trigger_callback();
        end
    end
end
