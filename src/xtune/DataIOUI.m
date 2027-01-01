classdef DataIOUI < IOControlUI
    % Compact Data tab view: Demo ECG, .MAT/.CSV File I/O, MITDB Loader, and Save Input.
    % Signal category and source metadata are logged directly to SystemLogUI.
    properties
        PopMITDB = [];
        BtnLoadMITDB = [];
        DefaultBtnColor = [0.94 0.94 0.94];
    end
    
    methods
        function obj = DataIOUI(parentTab, engine, onChangeCb, onFitAxesCb, onLogCb)
            if nargin < 4, onFitAxesCb = []; end
            if nargin < 5, onLogCb = []; end
            obj@IOControlUI(parentTab, engine, onChangeCb, onFitAxesCb, onLogCb);
            obj.build();
        end
        
        function build(obj)
            % Row 1: Synthetic & Local File Sources
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '1. Signal Source & Export', 'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.87 0.90 0.08], ...
                'HorizontalAlignment', 'left');
            
            uicontrol('Parent', obj.ParentTab, 'Style', 'pushbutton', ...
                'String', 'Demo ECG (5s)', 'FontSize', 8.5, ...
                'Units', 'normalized', 'Position', [0.05 0.72 0.29 0.13], ...
                'Callback', @(~,~) obj.on_demo_ecg());
            
            uicontrol('Parent', obj.ParentTab, 'Style', 'pushbutton', ...
                'String', 'Load File', 'FontSize', 8.5, ...
                'Units', 'normalized', 'Position', [0.355 0.72 0.29 0.13], ...
                'Callback', @(~,~) obj.on_load_file());
            
            uicontrol('Parent', obj.ParentTab, 'Style', 'pushbutton', ...
                'String', 'Save Input', 'FontSize', 8.5, ...
                'Units', 'normalized', 'Position', [0.66 0.72 0.29 0.13], ...
                'Callback', @(~,~) obj.on_save_input());
            
            % Row 2: PhysioNet MITDB Record Selector & Load Button
            uicontrol('Parent', obj.ParentTab, 'Style', 'text', ...
                'String', '2. PhysioNet MITDB Record', 'FontWeight', 'bold', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.54 0.90 0.08], ...
                'HorizontalAlignment', 'left');
            
            recLabels = cell(1, length(WFDBECGService.MITDBRecords));
            for k = 1:length(recLabels)
                recLabels{k} = sprintf('%s - %s', ...
                    WFDBECGService.MITDBRecords{k}, WFDBECGService.MITDBCategories{k});
            end
            
            obj.PopMITDB = uicontrol('Parent', obj.ParentTab, 'Style', 'popupmenu', ...
                'String', recLabels, 'Value', 1, 'FontSize', 8.5, ...
                'Units', 'normalized', 'Position', [0.05 0.39 0.90 0.12], ...
                'Callback', @(~,~) obj.on_mitdb_preview());
            
            obj.BtnLoadMITDB = uicontrol('Parent', obj.ParentTab, 'Style', 'pushbutton', ...
                'String', 'Load Selected MITDB Record', 'FontSize', 9, ...
                'Units', 'normalized', 'Position', [0.05 0.18 0.90 0.15], ...
                'Callback', @(~,~) obj.on_load_mitdb());
            obj.DefaultBtnColor = get(obj.BtnLoadMITDB, 'BackgroundColor');
        end
        
        function log_signal_metadata(obj, prefix)
            if nargin < 2, prefix = 'Active'; end
            io = obj.Engine.IO;
            obj.write_log('INFO', sprintf('%s: %s | Fs=%d Hz | N=%d', ...
                prefix, io.SourceLabel, obj.Engine.Fs, length(io.RawSignal)));
            obj.write_log('INFO', sprintf('Category: %s', io.SignalCategory));
        end
        
        function on_mitdb_preview(obj)
            idx = get(obj.PopMITDB, 'Value');
            recId = WFDBECGService.MITDBRecords{idx};
            catStr = WFDBECGService.MITDBCategories{idx};
            obj.write_log('INFO', sprintf('Selected MITDB %s: %s', recId, catStr));
        end
        
        function on_load_mitdb(obj)
            idx = get(obj.PopMITDB, 'Value');
            recId = WFDBECGService.MITDBRecords{idx};
            
            set(obj.BtnLoadMITDB, 'String', 'Loading...', ...
                'BackgroundColor', [0.90 0.25 0.25], ...
                'ForegroundColor', [1 1 1], ...
                'FontWeight', 'bold');
            obj.write_log('INFO', sprintf('Fetching MITDB record %s...', recId));
            drawnow();
            
            try
                obj.Engine.load_mitdb(recId, 100, 1);
                
                set(obj.BtnLoadMITDB, 'String', 'Load Selected MITDB Record', ...
                    'BackgroundColor', obj.DefaultBtnColor, ...
                    'ForegroundColor', [0 0 0], ...
                    'FontWeight', 'normal');
                
                obj.log_signal_metadata(sprintf('Loaded MITDB %s', recId));
                obj.trigger_callback();
                obj.request_fit_axes();
            catch err
                set(obj.BtnLoadMITDB, 'String', 'Load Failed (Retry)', ...
                    'BackgroundColor', [0.90 0.25 0.25], ...
                    'ForegroundColor', [1 1 1], ...
                    'FontWeight', 'bold');
                obj.write_log('ERROR', sprintf('MITDB %s failed: %s', recId, err.message));
            end
        end
        
        function on_demo_ecg(obj)
            set(obj.BtnLoadMITDB, 'String', 'Load Selected MITDB Record', ...
                'BackgroundColor', obj.DefaultBtnColor, ...
                'ForegroundColor', [0 0 0], ...
                'FontWeight', 'normal');
            obj.Engine.generate_demo_ecg(5);
            obj.log_signal_metadata('Generated Demo');
            obj.trigger_callback();
            obj.request_fit_axes();
        end
        
        function on_load_file(obj)
            [fname, fpath] = uigetfile({'*.mat;*.csv', 'ECG Data (*.mat, *.csv)'}, 'Select ECG File');
            if isequal(fname, 0), return; end
            try
                fullp = fullfile(fpath, fname);
                obj.Engine.IO.load_from_file(fullp, obj.Engine.Fs);
                obj.log_signal_metadata('Loaded File');
                obj.trigger_callback();
                obj.request_fit_axes();
            catch err
                obj.write_log('ERROR', sprintf('File load failed (%s): %s', fname, err.message));
            end
        end
        
        function on_save_input(obj)
            [fname, fpath, fltIdx] = uiputfile( ...
                {'*.mat', 'MAT-File (*.mat)'; '*.csv', 'CSV-File (*.csv)'}, ...
                'Save Input ECG Signal', 'ecg_input.mat');
            if isequal(fname, 0), return; end
            
            [~, baseName, ext] = fileparts(fname);
            if isempty(ext)
                if fltIdx == 2
                    fname = [baseName '.csv'];
                else
                    fname = [baseName '.mat'];
                end
            end
            
            try
                fullp = fullfile(fpath, fname);
                obj.Engine.IO.save_input_to_file(fullp);
                obj.write_log('INFO', sprintf('Saved input signal to %s', fname));
            catch err
                obj.write_log('ERROR', sprintf('Save input failed: %s', err.message));
            end
        end
    end
end
