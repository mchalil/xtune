classdef WFDBECGService < BaseECGService
    % Domain service for reading WFDB Format 212 (.hea/.dat) records (e.g., MITDB)
    % with clinical/artifact categorization for filter tuning engineers.
    properties (Constant)
        MITDBRecords = { ...
            '100', '101', '102', '103', '104', '105', '106', '107', '108', '109', ...
            '111', '112', '113', '114', '115', '116', '117', '118', '119', '121', ...
            '122', '123', '124', '200', '201', '202', '203', '205', '207', '208', ...
            '209', '210', '212', '213', '214', '215', '217', '219', '220', '221', ...
            '222', '223', '228', '230', '231', '232', '233', '234' ...
        };

        MITDBCategories = { ...
            'Normal Sinus Rhythm (Clean Baseline)', ...         % 100
            'Normal Sinus Rhythm (Mild Drift)', ...             % 101
            'Paced Rhythm (Sharp Pacemaker Spikes)', ...        % 102
            'Normal Sinus Rhythm (High Amplitude R)', ...       % 103
            'Paced / Fusion Rhythm (Pacemaker Spikes)', ...     % 104
            'Severe Baseline Wander & Muscle Noise', ...        % 105
            'Frequent PVCs & Ventricular Bigeminy', ...         % 106
            'Paced Rhythm (Complete Heart Block)', ...          % 107
            'Baseline Drift & Sinus Arrhythmia', ...            % 108
            'Left Bundle Branch Block (Wide QRS)', ...          % 109
            'Left Bundle Branch Block (Wide QRS)', ...          % 111
            'Normal Sinus Rhythm (50/60Hz Hum)', ...            % 112
            'Normal Sinus Rhythm (Tall Peaked T-Waves)', ...    % 113
            'SVEBs & Inverted QRS Morphology', ...              % 114
            'Normal Sinus Rhythm (Clean Reference)', ...        % 115
            'Frequent PVCs & High R-Wave', ...                  % 116
            'Normal Sinus Rhythm (Low Amplitude)', ...          % 117
            'Right Bundle Branch Block (RBBB)', ...             % 118
            'Frequent PVCs & Ventricular Trigeminy', ...        % 119
            'Normal Sinus Rhythm (Baseline Drift)', ...         % 121
            'Normal Sinus Rhythm (Clean Reference)', ...        % 122
            'Normal Sinus Rhythm (Occasional PVCs)', ...        % 123
            'Right Bundle Branch Block & Nodal Rhythm', ...     % 124
            'Frequent Multiform PVCs & Bigeminy', ...           % 200
            'Atrial Fibrillation & Nodal Beats', ...            % 201
            'Atrial Fibrillation / Flutter', ...                % 202
            'Complex Arrhythmia & Muscle Artifact', ...         % 203
            'Ventricular Tachycardia & Fusion Beats', ...       % 205
            'Ventricular Flutter / RBBB / LBBB', ...            % 207
            'Frequent PVCs & Couplets', ...                     % 208
            'Supraventricular Tachycardia (SVT)', ...           % 209
            'Atrial Fibrillation & PVCs', ...                   % 210
            'Right Bundle Branch Block (RBBB)', ...             % 212
            'Complex Ventricular & Fusion Arrhythmia', ...      % 213
            'Left Bundle Branch Block & PVCs', ...              % 214
            'Frequent PVCs & Ventricular Couplets', ...         % 215
            'Paced Rhythm & PVCs (Pacemaker Spikes)', ...       % 217
            'Atrial Fibrillation & Blocked APCs', ...           % 219
            'Normal Sinus Rhythm & APCs', ...                   % 220
            'Atrial Fibrillation & Ventricular Bigeminy', ...   % 221
            'Atrial Flutter / Nodal Rhythm & Drift', ...        % 222
            'Ventricular Tachycardia & Bigeminy', ...           % 223
            'Frequent PVCs & Severe Baseline Artifact', ...     % 228
            'Pre-excitation (WPW) & Sinus Rhythm', ...          % 230
            'AV Block (2nd Degree) & RBBB', ...                 % 231
            'Sinus Bradycardia & Long Pauses', ...              % 232
            'Frequent PVCs & Ventricular Tachycardia', ...      % 233
            'Normal Sinus Rhythm & Junctional Escape' ...       % 234
        };
    end

    properties
        DatabaseName = 'mitdb';
        DataDir = 'mitdb';
        BaseURL = ['https://physionet.org', '/files/mitdb/1.0.0/']; %'https://physionet.org';
    end

    methods
        function obj = WFDBECGService(fs, dataDir)
            obj@BaseECGService(fs);
            if nargin > 1 && ~isempty(dataDir)
                obj.DataDir = dataDir;
            end
        end

        function catStr = get_record_category(obj, recId)
            recId = strtrim(num2str(recId));
            idx = find(strcmp(WFDBECGService.MITDBRecords, recId), 1);
            if ~isempty(idx)
                catStr = WFDBECGService.MITDBCategories{idx};
            else
                catStr = 'Unclassified WFDB Record';
            end
        end

        function [sig_mV, t, fs, label, category] = read_record(obj, recId, durationSec, channel)
            if nargin < 2 || isempty(recId), recId = '100'; end
            if nargin < 3 || isempty(durationSec), durationSec = 10; end
            if nargin < 4 || isempty(channel), channel = 1; end

            recId = num2str(recId);
            category = obj.get_record_category(recId);

            if ~exist(obj.DataDir, 'dir')
                mkdir(obj.DataDir);
            end

            heaFile = fullfile(obj.DataDir, [recId '.hea']);
            datFile = fullfile(obj.DataDir, [recId '.dat']);

            % Auto-fetch from PhysioNet if not cached locally
            if ~exist(heaFile, 'file') || ~exist(datFile, 'file')
                fprintf('Fetching %s record %s [%s] from PhysioNet...\n', ...
                    upper(obj.DatabaseName), recId, category);
                urlwrite([obj.BaseURL recId '.hea'], heaFile);
                urlwrite([obj.BaseURL recId '.dat'], datFile);
            end

            % 1. Parse WFDB .hea header
            fidH = fopen(heaFile, 'r');
            if fidH < 0
                error('WFDBECGService:HeaderOpenFailed', 'Could not open %s', heaFile);
            end
            lines = {};
            while ~feof(fidH)
                ln = strtrim(fgetl(fidH));
                if ischar(ln) && ~isempty(ln) && ln(1) ~= '#'
                    lines{end+1} = ln;
                end
            end
            fclose(fidH);

            hdrTokens = strsplit(lines{1});
            fs = str2double(hdrTokens{3});
            obj.Fs = fs;

            sigLineIdx = min(length(lines), 1 + channel);
            sigTokens = strsplit(lines{sigLineIdx});
            gainStr = sigTokens{3};

            gMatch = regexp(gainStr, '^([0-9.+-]+)', 'tokens');
            gain = 200;
            if ~isempty(gMatch), gain = str2double(gMatch{1}{1}); end

            bMatch = regexp(gainStr, '\(([0-9.+-]+)\)', 'tokens');
            if ~isempty(bMatch)
                baseline = str2double(bMatch{1}{1});
            elseif length(sigTokens) >= 5
                baseline = str2double(sigTokens{5});
            else
                baseline = 1024;
            end

            leadName = sigTokens{end};

            % 2. Decode WFDB Format 212 (3 bytes per 2-channel sample pair)
            numSamples = round(durationSec * fs);
            fidD = fopen(datFile, 'rb');
            if fidD < 0
                error('WFDBECGService:DataOpenFailed', 'Could not open %s', datFile);
            end
            rawBytes = fread(fidD, 3 * numSamples, 'uint8=>double');
            fclose(fidD);

            nPairs = floor(length(rawBytes) / 3);
            b = reshape(rawBytes(1:3*nPairs), 3, nPairs);

            if channel == 1
                adu = b(1, :) + bitand(b(2, :), 15) * 256;
            else
                adu = b(3, :) + floor(b(2, :) / 16) * 256;
            end
            adu(adu >= 2048) = adu(adu >= 2048) - 4096;

            sig_mV = (adu - baseline) / gain;
            t = (0:length(sig_mV)-1) / fs;
            label = sprintf('%s %s (%s)', upper(obj.DatabaseName), recId, leadName);
        end
    end
end

