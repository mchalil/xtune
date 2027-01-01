classdef OutputManager
    % Static utility class for organizing or deleting generated xtune artifacts by <tag>.
    % Compatible with both MATLAB and GNU Octave.
    methods (Static)
        function stats = organize(tag, srcDir, jsonFile, reportFile)
            % Moves generated artifacts for <tag> into categorized output folders:
            %   - Report files  -> ./final output 1
            %   - Time-domain   -> ./final output 2
            %   - Spectral      -> ./final output 3
            %   - JSON config   -> ./final output 6
            if nargin < 1 || isempty(tag),      tag = '*'; end
            if nargin < 2 || isempty(srcDir),   srcDir = pwd; end
            if nargin < 3,                      jsonFile = ''; end
            if nargin < 4,                      reportFile = ''; end

            dirReports  = fullfile(srcDir, '../final output 1');
            dirTime     = fullfile(srcDir, '../final output 2');
            dirSpectral = fullfile(srcDir, '../final output 3');
            dirJson     = fullfile(srcDir, '../final output 6');

            OutputManager.ensure_dir(dirReports);
            OutputManager.ensure_dir(dirTime);
            OutputManager.ensure_dir(dirSpectral);
            OutputManager.ensure_dir(dirJson);

            % 1. Move Report File -> ./final output 1
            nReports = 0;
            if ~isempty(reportFile) && exist(reportFile, 'file') == 2
                [~, rName, rExt] = fileparts(reportFile);
                destRep = fullfile(dirReports, [rName rExt]);
                [ok, msg] = movefile(reportFile, destRep, 'f');
                if ok
                    nReports = nReports + 1;
                else
                    warning('OutputManager:ReportMoveFailed', 'Could not move %s: %s', reportFile, msg);
                end
            end
            repPatterns = {sprintf('%s_sqi_report.txt', tag), sprintf('%s_batch_summary.txt', tag)};
            nReports = nReports + OutputManager.move_matching(srcDir, repPatterns, dirReports);

            % 2. Move Time-Domain Plot -> ./final output 2
            timePatterns = {sprintf('%s_timedomain.png', tag)};
            nTime = OutputManager.move_matching(srcDir, timePatterns, dirTime);

            % 3. Move Spectral-Related Plots -> ./final output 3
            specPatterns = { ...
                sprintf('%s_spectraldomain.png', tag), ...
                sprintf('%s_spectrogram.png', tag), ...
                sprintf('%s_modspectrogram.png', tag) ...
            };
            nSpectral = OutputManager.move_matching(srcDir, specPatterns, dirSpectral);

            % 4. Copy/Move JSON Config -> ./final output 6
            nJson = 0;
            if ~isempty(jsonFile) && exist(jsonFile, 'file') == 2
                [~, jName, jExt] = fileparts(jsonFile);
                destJson = fullfile(dirJson, [jName jExt]);
                [ok, msg] = copyfile(jsonFile, destJson, 'f');
                if ok
                    nJson = 1;
                else
                    warning('OutputManager:JsonCopyFailed', 'Could not copy %s: %s', jsonFile, msg);
                end
            else
                if strcmp(tag, '*')
                    jsonPatterns = {'*.json'};
                else
                    jsonPatterns = {sprintf('%s*.json', tag)};
                end
                nJson = OutputManager.move_matching(srcDir, jsonPatterns, dirJson);
            end

            ts = datestr(now, 'HH:MM:SS');
            fprintf('[%s] [ORGANIZE] Tag "%s": %d report(s) -> final output 1 | %d time -> final output 2 | %d spectral -> final output 3 | %d json -> final output 6\n', ...
                ts, tag, nReports, nTime, nSpectral, nJson);

            stats = struct( ...
                'Tag', tag, ...
                'ReportsMoved', nReports, ...
                'TimePlotsMoved', nTime, ...
                'SpectralPlotsMoved', nSpectral, ...
                'JsonArchived', nJson, ...
                'Folders', struct('Reports', dirReports, 'Time', dirTime, 'Spectral', dirSpectral, 'Json', dirJson));
        end

        function stats = delete(tag, srcDir, reportFile)
            % Deletes generated artifacts matching <tag> across srcDir and ./final output * folders.
            if nargin < 1 || isempty(tag)
                error('OutputManager:MissingTag', 'Provide a valid <tag> or ''*'' to delete generated files.');
            end
            if nargin < 2 || isempty(srcDir), srcDir = pwd; end
            if nargin < 3,                    reportFile = ''; end

            searchDirs = { ...
                srcDir            };

            nReports  = 0;
            nTime     = 0;
            nSpectral = 0;

            if ~isempty(reportFile) && exist(reportFile, 'file') == 2
                delete(reportFile);
                nReports = nReports + 1;
            end

            repPatterns  = {sprintf('%s_sqi_report.txt', tag), sprintf('%s_batch_summary.txt', tag)};
            timePatterns = {sprintf('%s_timedomain.png', tag)};
            specPatterns = { ...
                sprintf('%s_spectraldomain.png', tag), ...
                sprintf('%s_spectrogram.png', tag), ...
                sprintf('%s_modspectrogram.png', tag) ...
            };

            for d = 1:length(searchDirs)
                if exist(searchDirs{d}, 'dir') ~= 7
                    continue;
                end
                nReports  = nReports  + OutputManager.delete_matching(searchDirs{d}, repPatterns);
                nTime     = nTime     + OutputManager.delete_matching(searchDirs{d}, timePatterns);
                nSpectral = nSpectral + OutputManager.delete_matching(searchDirs{d}, specPatterns);
            end

            ts = datestr(now, 'HH:MM:SS');
            fprintf('[%s] [CLEANUP] Tag "%s": deleted %d report(s), %d time plot(s), %d spectral plot(s)\n', ...
                ts, tag, nReports, nTime, nSpectral);

            stats = struct( ...
                'Tag', tag, ...
                'ReportsDeleted', nReports, ...
                'TimePlotsDeleted', nTime, ...
                'SpectralPlotsDeleted', nSpectral);
        end
    end

    methods (Static, Access = private)
        function ensure_dir(folderPath)
            if exist(folderPath, 'dir') ~= 7
                mkdir(folderPath);
            end
        end

        function count = move_matching(srcDir, patterns, destDir)
            count = 0;
            for p = 1:length(patterns)
                files = dir(fullfile(srcDir, patterns{p}));
                for k = 1:length(files)
                    if files(k).isdir
                        continue;
                    end
                    srcFile  = fullfile(srcDir, files(k).name);
                    destFile = fullfile(destDir, files(k).name);
                    [ok, msg] = movefile(srcFile, destFile, 'f');
                    if ok
                        count = count + 1;
                    else
                        warning('OutputManager:MoveFailed', ...
                            'Could not move %s: %s', files(k).name, msg);
                    end
                end
            end
        end

        function count = delete_matching(targetDir, patterns)
            count = 0;
            for p = 1:length(patterns)
                files = dir(fullfile(targetDir, patterns{p}));
                for k = 1:length(files)
                    if files(k).isdir
                        continue;
                    end
                    targetFile = fullfile(targetDir, files(k).name);
                    if exist(targetFile, 'file') == 2
                        delete(targetFile);
                        count = count + 1;
                    end
                end
            end
        end
    end
end
