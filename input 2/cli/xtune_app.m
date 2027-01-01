function [result, y, chain, sqiReport] = xtune_app(jsonFile, dataFile, varargin)
% XTUNE_APP High-level runner orchestrating xtune_cli, FilterChain, PlotExporter, and ReportGenerator.
% Exports <tag>_sqi_report.txt and PNGs (<tag>_timedomain.png, _spectraldomain.png,
% _spectrogram.png, _modspectrogram.png) at configurable resolution ('DPI', default 600).
%
%   Usage:
%       xtune_app('xtune_tuned_config_100_nominal.json', '100');
%       xtune_app('xtune_tuned_config_100_nominal.json', '100', 'DPI', 300);
%       xtune_app('xtune_tuned_config_100_nominal.json', '100', 'DPI', 1200, ...
%                 'PowerlineAmp', 0.9, 'WhiteNoiseAmp', 0.12);

result = '';

    if exist('/Users/work/mercor/DSPTasks/Deliverables/input 2', 'dir') == 7
        addpath('/Users/work/mercor/DSPTasks/Deliverables/input 2');
    end
    if exist('/Users/work/mercor/DSPTasks/Deliverables/input 2/filter', 'dir') == 7
        addpath('/Users/work/mercor/DSPTasks/Deliverables/input 2/filter');
    end

% XTUNE_APP Lean CLI entry point delegating execution to xtune_cli.
    if nargin < 1, jsonFile = ''; end
    if nargin < 2, dataFile = ''; end
    tic;
    [y, chain, sqiReport, tag] = xtune_cli.run(jsonFile, dataFile, varargin{:});
    % Use the returned tag directly:
    disp(tag);

    OutputManager.organize(tag, pwd, jsonFile, sqiReport.ReportFile);
    OutputManager.delete(tag);


    %summary = xtune_batch('xtune_tuned_config_100_nominal.json');
    %summary = batch_run(6);

    toc
    close all;
    result = 'Test Completed';
end

% 1. All 48 MITDB records (default):
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'All');
%
%     2. Single MITDB clinical category keyword (case-insensitive substring match):
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Normal');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Ventricular');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Bundle Branch');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Atrial');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Paced');
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Baseline Wander');
%
%     3. Multiple categories OR explicit list of MITDB record IDs (cell array):
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', {'Normal', 'Paced'});
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', {'100', '105', '207'});
%
%     4. Batch options + CLI noise overrides (Name-Value pairs or struct):
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Normal', ...
%              'DPI', 150, 'PowerlineAmp', 0.80, 'WhiteNoiseAmp', 0.12);
%
%     5. Ultra-fast SQI-only sweep (skips PNG rendering, writes .txt reports & summary):
%          summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'All', 'SkipPlots', true);


function batchSummary = xtune_batch(jsonFile, categoryFilter, varargin)
% XTUNE_BATCH Lean batch runner delegating MITDB category evaluation to MITDBBatchRunner.
%   Usage:
%       summary = xtune_batch('xtune_tuned_config_100_nominal.json');
%       summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Normal');
%       summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Ventricular', 'DPI', 300);

    if nargin < 1 || isempty(jsonFile), jsonFile = 'xtune_tuned_config.json'; end
    if nargin < 2 || isempty(categoryFilter), categoryFilter = 'All'; end

    xtune_cli.init_paths();
    runner = MITDBBatchRunner(jsonFile);
    batchSummary = runner.run_category(categoryFilter, varargin{:});
end

function batchSummary = batch_run(option, jsonFile)
% BATCH_RUN Convenience preset launcher covering all xtune_batch invocation cases.
%
%   Usage:
%       summary = batch_run(1);   % Case 1: All 48 MITDB records (default 150 DPI)
%       summary = batch_run(2);   % Case 2: Single MITDB category ('Normal') with plots
%       summary = batch_run(3);   % Case 3: Explicit record/category list ({'100', '105', '207'})
%       summary = batch_run(4);   % Case 4: Category + custom DPI & CLI noise overrides
%       summary = batch_run(5);   % Case 5: Ultra-fast SQI-only sweep across all 48 records ('SkipPlots', true)
%       summary = batch_run(6);   % Case 6: Ultra-fast SQI-only sweep for 'Normal' category only ('SkipPlots', true)
%       summary = batch_run(6, 'my_custom_config.json');

    if nargin < 1 || isempty(option), option = 1; end
    if nargin < 2 || isempty(jsonFile), jsonFile = 'xtune_tuned_config_100_nominal.json'; end

    switch lower(num2str(option))
        case {'1', 'all'}
            % Case 1: All 48 MITDB records using JSON noise settings
            batchSummary = xtune_batch(jsonFile, 'All');

        case {'2', 'normal', 'category'}
            % Case 2: Single MITDB clinical category keyword with PNG plots
            batchSummary = xtune_batch(jsonFile, 'Normal');

        case {'3', 'list', 'records'}
            % Case 3: Explicit list of MITDB record IDs (or cell array of categories)
            batchSummary = xtune_batch(jsonFile, {'100', '105', '207'});

        case {'4', 'noise', 'override'}
            % Case 4: Category + custom DPI & CLI noise overrides
            batchSummary = xtune_batch(jsonFile, 'Ventricular', ...
                'DPI', 150, 'PowerlineAmp', 0.80, 'WhiteNoiseAmp', 0.12);

        case {'5', 'fast', 'skipplots'}
            % Case 5: Ultra-fast SQI-only sweep across all 48 records (no PNGs)
            batchSummary = xtune_batch(jsonFile, 'All', 'SkipPlots', true);

        case {'6', 'normal_fast', 'fast_normal'}
            % Case 6: Ultra-fast SQI-only sweep for 'Normal' category only (no PNGs)
            batchSummary = xtune_batch(jsonFile, 'Normal', 'SkipPlots', true);

        otherwise
            error('batch_run:UnknownOption', ...
                'Unknown option "%s". Choose 1..6 (or ''all'', ''normal'', ''list'', ''noise'', ''fast'', ''normal_fast'').', ...
                num2str(option));
    end
end
