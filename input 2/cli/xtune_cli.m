classdef xtune_cli
    % Dedicated Command-Line Interface parser and orchestrator for xtune.
    methods (Static)
        function [y, chain, sqiReport, tag] = run(jsonFile, dataFile, varargin)
            xtune_cli.init_paths();
            [jsonFile, dataFile, reportFile, dpi, quietMode, skipPlots, noiseOverrides] = ...
                xtune_cli.parse_args(jsonFile, dataFile, varargin{:});

            assert(exist(jsonFile, 'file') == 2, 'JSON configuration file not found: %s', jsonFile);
            chain = FilterChain(jsonFile);

            loader = CLIInputLoader();
            duration = 100; % sec
            [x, xOrig, t, srcLabel, catLabel, noiseInfo] = loader.load(dataFile, chain, noiseOverrides, duration);
            y = chain.process(x);

            plotter = PlotExporter(chain.Fs, dpi);
            if ~quietMode
                plotter.plot_io(t, x, y, srcLabel);
                chain.viewFreqResponse(100);
            end

            reporter = ReportGenerator(chain.Fs);
            tag = reporter.build_tag(jsonFile, dataFile, noiseOverrides);
            if isempty(reportFile)
                reportFile = sprintf('%s_sqi_report.txt', tag);
            end

            sqiReport = reporter.generate(chain, xOrig, x, y, srcLabel, catLabel, noiseInfo, reportFile);
            sqiReport.Tag = tag;
            sqiReport.ResolutionDPI = dpi;
            if ~skipPlots
                range = 1:10*chain.Fs;
                sqiReport.PlotFiles = plotter.save_domain_plots(xOrig(range), x(range), y(range), t(range), tag);
            else
                sqiReport.PlotFiles = {};
            end
        end

        function init_paths()
            thisDir = fileparts(mfilename('fullpath'));
            baseDirs = { ...
                thisDir, ...
                fullfile(thisDir, 'filter') ...
            };
            for i = 1:length(baseDirs)
                if exist(baseDirs{i}, 'dir') == 7
                    addpath(baseDirs{i});
                end
            end
        end

        function [jsonFile, dataSource, reportFile, dpi, quietMode, skipPlots, noiseOverrides] = parse_args(jsonFile, dataSource, varargin)
            if nargin < 1 || isempty(jsonFile), jsonFile = 'xtune_tuned_config.json'; end
            if nargin < 2, dataSource = ''; end
            if isnumeric(dataSource) && isscalar(dataSource)
                dataSource = num2str(dataSource);
            end

            reportFile = '';
            dpi = 600;
            quietMode = false;
            skipPlots = false;
            noiseOverrides = struct();

            args = varargin;
            if isempty(args)
                return;
            end

            % Optional positional reportFile as 3rd argument (.txt or odd number of trailing args)
            if ischar(args{1}) && (endsWith(lower(args{1}), '.txt') || mod(length(args), 2) == 1)
                reportFile = args{1};
                args = args(2:end);
            end

            if isempty(args)
                return;
            end

            rawOpts = struct();
            if length(args) == 1 && isstruct(args{1})
                rawOpts = args{1};
            elseif mod(length(args), 2) == 0
                for k = 1:2:length(args)
                    rawOpts.(args{k}) = args{k + 1};
                end
            else
                error('xtune_cli:InvalidArgs', ...
                    'Pass options as a struct or Name-Value pairs (e.g., ''DPI'', 300, ''PowerlineAmp'', 0.5).');
            end

            flds = fieldnames(rawOpts);
            for k = 1:length(flds)
                fn = flds{k};
                if any(strcmpi(fn, {'DPI', 'ResolutionDPI'}))
                    dpi = rawOpts.(fn);
                elseif any(strcmpi(fn, {'Quiet', 'NoGui', 'BatchMode'}))
                    quietMode = logical(rawOpts.(fn));
                elseif any(strcmpi(fn, {'SkipPlots', 'NoPlots'}))
                    skipPlots = logical(rawOpts.(fn));
                else
                    noiseOverrides.(fn) = rawOpts.(fn);
                end
            end
        end
    end
end
