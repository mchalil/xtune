classdef MITDBBatchRunner < handle
    % Dedicated batch evaluation runner for PhysioNet MIT-BIH Arrhythmia Database (MITDB)
    % records filtered by clinical category or explicit record/category list.
    properties
        JsonFile = 'xtune_tuned_config.json';
        DefaultDPI = 150;
    end
    
    methods
        function obj = MITDBBatchRunner(jsonFile, defaultDpi)
            if nargin >= 1 && ~isempty(jsonFile),   obj.JsonFile = jsonFile; end
            if nargin >= 2 && ~isempty(defaultDpi), obj.DefaultDPI = defaultDpi; end
        end
        
        function [matchedRecs, matchedCats] = find_records(~, categoryFilter)
            if nargin < 2 || isempty(categoryFilter)
                categoryFilter = 'All';
            end
            allRecs = WFDBECGService.MITDBRecords;
            allCats = WFDBECGService.MITDBCategories;
            
            matchedRecs = {};
            matchedCats = {};
            filterNorm = lower(strtrim(categoryFilter));
            
            for i = 1:length(allRecs)
                if strcmp(filterNorm, 'all') || ~isempty(strfind(lower(allCats{i}), filterNorm))
                    matchedRecs{end + 1} = allRecs{i}; %#ok<AGROW>
                    matchedCats{end + 1} = allCats{i}; %#ok<AGROW>
                end
            end
            
            if isempty(matchedRecs)
                uniqCats = unique(allCats);
                error('MITDBBatchRunner:CategoryNotFound', ...
                    'No MITDB records matched "%s". Available categories:\n  - %s', ...
                    categoryFilter, strjoin(uniqCats, '\n  - '));
            end
        end
        
        function batchSummary = run_category(obj, categoryFilter, varargin)
            xtune_cli.init_paths();
            if nargin < 2 || isempty(categoryFilter)
                categoryFilter = 'All';
            end
            [matchedRecs, matchedCats] = obj.find_records(categoryFilter);
            runArgs = [{'Quiet', true, 'DPI', obj.DefaultDPI}, varargin];
            batchSummary = obj.execute_records(categoryFilter, matchedRecs, matchedCats, runArgs);
        end
        
        function batchSummary = run_list(obj, items, varargin)
            xtune_cli.init_paths();
            allRecs = WFDBECGService.MITDBRecords;
            allCats = WFDBECGService.MITDBCategories;
            
            matchedRecs = {};
            matchedCats = {};
            for m = 1:length(items)
                token = strtrim(num2str(items{m}));
                idxExact = find(strcmpi(allRecs, token), 1);
                if ~isempty(idxExact)
                    matchedRecs{end + 1} = allRecs{idxExact}; %#ok<AGROW>
                    matchedCats{end + 1} = allCats{idxExact}; %#ok<AGROW>
                else
                    [rSub, cSub] = obj.find_records(token);
                    matchedRecs = [matchedRecs, rSub]; %#ok<AGROW>
                    matchedCats = [matchedCats, cSub]; %#ok<AGROW>
                end
            end
            
            [~, uniqIdx] = unique(matchedRecs, 'stable');
            matchedRecs = matchedRecs(uniqIdx);
            matchedCats = matchedCats(uniqIdx);
            
            labelStr = strjoin(cellfun(@num2str, items, 'UniformOutput', false), '+');
            runArgs = [{'Quiet', true, 'DPI', obj.DefaultDPI}, varargin];
            batchSummary = obj.execute_records(labelStr, matchedRecs, matchedCats, runArgs);
        end
    end
    
    methods (Access = private)
        function batchSummary = execute_records(obj, labelStr, matchedRecs, matchedCats, runArgs)
            ts = datestr(now, 'HH:MM:SS');
            fprintf('[%s] [BATCH] Filter "%s" matched %d MITDB records: %s\n', ...
                ts, labelStr, length(matchedRecs), strjoin(matchedRecs, ', '));
            
            results = cell(1, length(matchedRecs));
            passCount = 0;
            for k = 1:length(matchedRecs)
                recId = matchedRecs{k};
                fprintf('\n[%s] [BATCH] (%d/%d) Processing MITDB %s (%s)...\n', ...
                    datestr(now, 'HH:MM:SS'), k, length(matchedRecs), recId, matchedCats{k});
                try
                    [~, ~, rep] = xtune_cli.run(obj.JsonFile, recId, runArgs{:});
                    results{k} = rep;
                    if ~isempty(strfind(rep.Status, 'PASS'))
                        passCount = passCount + 1;
                    end
                catch err
                    fprintf('[%s] [ERROR] MITDB %s failed: %s\n', datestr(now, 'HH:MM:SS'), recId, err.message);
                    results{k} = struct('Error', err.message, 'Status', 'ERROR');
                end
            end
            
            summaryFile = obj.write_summary_report(labelStr, matchedRecs, matchedCats, results, passCount);
            
            batchSummary = struct( ...
                'Category', labelStr, ...
                'Records', {matchedRecs}, ...
                'Categories', {matchedCats}, ...
                'Reports', {results}, ...
                'Passed', passCount, ...
                'Total', length(matchedRecs), ...
                'SummaryFile', summaryFile);
        end
        
        function summaryFile = write_summary_report(obj, labelStr, matchedRecs, matchedCats, results, passCount)
            [~, jBase, ~] = fileparts(obj.JsonFile);
            catSlug = regexprep(strtrim(labelStr), '[^a-zA-Z0-9_-]', '_');
            summaryFile = sprintf('%s_cat_%s_batch_summary.txt', jBase, catSlug);
            
            sumLines = { ...
                sprintf('================================================================================'), ...
                sprintf('xtune MITDB Batch Summary | Filter: "%s" | Config: %s', labelStr, obj.JsonFile), ...
                sprintf('Total Records: %d | Passed: %d | Alert/Failed: %d', ...
                    length(matchedRecs), passCount, length(matchedRecs) - passCount), ...
                sprintf('================================================================================'), ...
                sprintf('Rec   mSQI(Noisy->Filt)   bSQI(Noisy->Filt)   SNR Gain   Status                   Category'), ...
                sprintf('--------------------------------------------------------------------------------') ...
            };
            
            for k = 1:length(matchedRecs)
                rep = results{k};
                if isfield(rep, 'Error')
                    sumLines{end + 1} = sprintf('%-5s ERROR: %s', matchedRecs{k}, rep.Error); %#ok<AGROW>
                else
                    snrStr = 'N/A';
                    if ~isnan(rep.Quality.SNR_Gain_dB)
                        snrStr = sprintf('%+5.1f dB', rep.Quality.SNR_Gain_dB);
                    end
                    sumLines{end + 1} = sprintf('%-5s %5.1f%% -> %5.1f%%    %5.3f -> %5.3f    %-9s  %-23s  %s', ...
                        matchedRecs{k}, rep.Noisy.mSQI, rep.Filtered.mSQI, ...
                        rep.Noisy.bSQI, rep.Filtered.bSQI, snrStr, rep.Status, matchedCats{k}); %#ok<AGROW>
                end
            end
            
            fid = fopen(summaryFile, 'w');
            fprintf('\n');
            for k = 1:length(sumLines)
                fprintf('%s\n', sumLines{k});
                if fid >= 0, fprintf(fid, '%s\n', sumLines{k}); end
            end
            if fid >= 0, fclose(fid); end
            fprintf('[%s] [BATCH] Saved master summary to %s\n', datestr(now, 'HH:MM:SS'), summaryFile);
        end
    end
end
