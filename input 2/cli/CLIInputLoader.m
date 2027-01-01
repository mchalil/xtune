classdef CLIInputLoader < handle
    % Dedicated CLI ECG input loader & noise override injector.
    % Supports binary MATLAB .mat, GNU Octave ASCII .mat, .csv files,
    % and direct PhysioNet MITDB record IDs via SignalIO / WFDBECGService.
    methods
        function [x, xOrig, t, srcLabel, catLabel, noiseInfo] = load(obj, dataSource, chain, noiseOverrides, length)
            if nargin < 4, noiseOverrides = struct(); end
            if isnumeric(dataSource) && isscalar(dataSource)
                dataSource = num2str(dataSource);
            end
            if isempty(dataSource)
                error('CLIInputLoader:DataNotFound', 'No ECG data file or MITDB record ID specified.');
            end

            fsOut = chain.Fs;
            catLabel = 'External User File';
            isMitdbRec = false;
            hasPrebakedNoise = false;

            if exist(dataSource, 'file') == 2
                [~, ~, ext] = fileparts(dataSource);
                if strcmpi(ext, '.json')
                    error('CLIInputLoader:InvalidDataFile', ...
                        'Second argument must be a .mat/.csv file or MITDB record ID, not a .json file.');
                elseif strcmpi(ext, '.mat')
                    try
                        s = load(dataSource);
                    catch
                        s = obj.load_octave_ascii_mat(dataSource);
                    end
                    if isfield(s, 'Fs'), fsOut = s.Fs; end
                    if isfield(s, 'SignalCategory') && ischar(s.SignalCategory)
                        catLabel = s.SignalCategory;
                    elseif isfield(chain.Config, 'Input') && isfield(chain.Config.Input, 'SignalCategory')
                        catLabel = chain.Config.Input.SignalCategory;
                    end

                    if isfield(s, 'RawSignal')
                        x = s.RawSignal(:)';
                    elseif isfield(s, 'ecg')
                        x = s.ecg(:)';
                    elseif isfield(s, 'signal')
                        x = s.signal(:)';
                    else
                        flds = fieldnames(s);
                        x = s.(flds{1})(:)';
                    end

                    if isfield(s, 'BaseSignal') && length(s.BaseSignal) == length(x)
                        xOrig = s.BaseSignal(:)';
                        hasPrebakedNoise = true;
                    else
                        xOrig = x;
                    end

                    if isfield(s, 'TimeVec') && length(s.TimeVec) == length(x)
                        t = s.TimeVec(:)';
                    else
                        t = (0:length(x)-1) / fsOut;
                    end
                else
                    mat = dlmread(dataSource);
                    if size(mat, 2) >= 2
                        t = mat(:, 1)';
                        x = mat(:, 2)';
                        dt = mean(diff(t));
                        if dt > 0, fsOut = round(1 / dt); end
                    else
                        x = mat(:, 1)';
                        t = (0:length(x)-1) / fsOut;
                    end
                    xOrig = x;
                end
                srcLabel = dataSource;
            else
                recId = regexprep(strtrim(dataSource), '^mitdb[:/]', '', 'ignorecase');
                isMitdbRec = true;
                io = SignalIO(chain.Fs);
                io.load_mitdb(recId, length, 1);
                xOrig    = io.BaseSignal(:)';
                t        = io.TimeVec(:)';
                fsOut    = io.Fs;
                catLabel = io.SignalCategory;
                x        = xOrig;
                srcLabel = sprintf('MITDB %s', recId);
            end

            if ~isempty(fsOut) && fsOut ~= chain.Fs
                warning('CLIInputLoader:FsMismatch', ...
                    'Data Fs (%g Hz) differs from JSON Fs (%g Hz). Updating chain Fs.', fsOut, chain.Fs);
                chain.Fs = fsOut;
                chain.design();
            end

            svc = BaseECGService(chain.Fs);
            if isfield(chain.Config, 'Noise')
                n = chain.Config.Noise;
                if isfield(n, 'DCOffset'),           svc.DCOffset = n.DCOffset; end
                if isfield(n, 'BaselineWanderAmp'),  svc.BaselineWanderAmp = n.BaselineWanderAmp; end
                if isfield(n, 'WanderFreqHz'),       svc.WanderFreqHz = n.WanderFreqHz; end
                if isfield(n, 'PowerlineAmp'),       svc.PowerlineAmp = n.PowerlineAmp; end
                if isfield(n, 'PowerlineNoiseFreq'), svc.PowerlineNoiseFreq = n.PowerlineNoiseFreq; end
                if isfield(n, 'WhiteNoiseAmp'),      svc.WhiteNoiseAmp = n.WhiteNoiseAmp; end
            end

            overrideFields = fieldnames(noiseOverrides);
            hasOverrides = ~isempty(overrideFields);
            if hasOverrides
                for k = 1:length(overrideFields)
                    fn = overrideFields{k};
                    if isprop(svc, fn)
                        svc.(fn) = noiseOverrides.(fn);
                    else
                        warning('CLIInputLoader:UnknownNoiseParam', 'Ignoring unknown noise parameter: %s', fn);
                    end
                end
                x = svc.inject_artifacts(xOrig, t);
            elseif isMitdbRec || ~hasPrebakedNoise
                x = svc.inject_artifacts(xOrig, t);
            end

            noiseInfo = struct( ...
                'Overridden', hasOverrides, ...
                'DCOffset', svc.DCOffset, ...
                'BaselineWanderAmp', svc.BaselineWanderAmp, ...
                'WanderFreqHz', svc.WanderFreqHz, ...
                'PowerlineAmp', svc.PowerlineAmp, ...
                'PowerlineNoiseFreq', svc.PowerlineNoiseFreq, ...
                'WhiteNoiseAmp', svc.WhiteNoiseAmp);
        end
    end

    methods (Access = private)
        function s = load_octave_ascii_mat(~, filename)
            s = struct();
            fid = fopen(filename, 'r');
            if fid < 0, error('Cannot open %s', filename); end
            rawLines = textscan(fid, '%s', 'Delimiter', '\n', 'Whitespace', '');
            fclose(fid);
            lines = rawLines{1};

            currName = '';
            currType = '';
            numBuf = [];
            for k = 1:length(lines)
                ln = strtrim(lines{k});
                if startsWith(ln, '# name:')
                    if ~isempty(currName) && ~isempty(numBuf)
                        s.(currName) = numBuf;
                    end
                    currName = strtrim(strrep(ln, '# name:', ''));
                    currType = '';
                    numBuf = [];
                elseif startsWith(ln, '# type:')
                    currType = strtrim(strrep(ln, '# type:', ''));
                elseif startsWith(ln, '#') || isempty(ln)
                    continue;
                elseif contains(currType, 'matrix') || contains(currType, 'scalar')
                    vals = sscanf(ln, '%f');
                    if ~isempty(vals)
                        numBuf = [numBuf; vals]; %#ok<AGROW>
                    end
                end
            end
            if ~isempty(currName) && ~isempty(numBuf)
                s.(currName) = numBuf;
            end
        end
    end
end
