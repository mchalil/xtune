classdef FIRFilter < BaseFilter
    % Unified Windowed FIR filter (Octave + MATLAB) supporting JSON struct or direct args.
    properties
        Order = 160;
        CutoffFreq = [48 52];
        FilterType = 'stop';
        b = [];
    end
    
    methods
        function obj = FIRFilter(arg1, arg2, cutoffFreq, filterType, zeroPhase, enabled)
            % Supports:
            %   FIRFilter(stageStruct, fs)
            %   FIRFilter(fs, order, cutoffFreq, filterType, zeroPhase, enabled)
            fsVal = 360;
            if nargin >= 1 && isstruct(arg1)
                if nargin >= 2 && ~isempty(arg2), fsVal = arg2; end
            elseif nargin >= 1 && ~isempty(arg1)
                fsVal = arg1;
            end
            obj@BaseFilter('FIR_Notch', fsVal, true, true);
            
            if nargin >= 1 && isstruct(arg1)
                s = arg1;
                if isfield(s, 'Name'),       obj.Name = s.Name; end
                if isfield(s, 'Enabled'),    obj.Enabled = logical(s.Enabled); end
                if isfield(s, 'ZeroPhase'),  obj.ZeroPhase = logical(s.ZeroPhase); end
                if isfield(s, 'Order'),      obj.Order = round(s.Order); end
                if isfield(s, 'CutoffFreq'), obj.CutoffFreq = s.CutoffFreq(:)'; end
                if isfield(s, 'FilterType'), obj.FilterType = s.FilterType; end
            else
                if nargin >= 2 && ~isempty(arg2),       obj.Order = round(arg2); end
                if nargin >= 3 && ~isempty(cutoffFreq), obj.CutoffFreq = cutoffFreq(:)'; end
                if nargin >= 4 && ~isempty(filterType), obj.FilterType = filterType; end
                if nargin >= 5 && ~isempty(zeroPhase),  obj.ZeroPhase = logical(zeroPhase); end
                if nargin >= 6 && ~isempty(enabled),    obj.Enabled = logical(enabled); end
            end
            obj.design();
        end
        
        function design(obj)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            ord = max(4, round(obj.Order));
            if mod(ord, 2) ~= 0, ord = ord + 1; end
            obj.Order = ord;
            
            nyq = obj.Fs / 2;
            wn = min(0.99, max(0.001, obj.CutoffFreq / nyq));
            obj.b = fir1(ord, wn, obj.FilterType, hamming(ord + 1));
        end
    end
    
    methods (Access = protected)
        function y = filterImpl(obj, x)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            if isempty(obj.b), obj.design(); end
            isRow = (size(x, 1) == 1 && size(x, 2) > 1);
            xCol = x(:);
            if obj.ZeroPhase && length(xCol) > 3 * length(obj.b)
                yCol = filtfilt(obj.b, 1, xCol);
            else
                yCol = filter(obj.b, 1, xCol);
            end
            y = yCol;
            if isRow, y = y.'; end
        end
        
        function H = freqzImpl(obj, f)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            if isempty(obj.b), obj.design(); end
            H = freqz(obj.b, 1, f, obj.Fs);
            if obj.ZeroPhase
                H = abs(H).^2;
            end
        end
    end
end
