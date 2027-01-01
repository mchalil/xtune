classdef MAFilter < BaseFilter
    % Unified Moving Average filter (Octave + MATLAB) supporting JSON struct or direct args.
    properties
        WindowSize = 216;
        Mode = 'baseline_remove';
        b = [];
    end
    
    methods
        function obj = MAFilter(arg1, arg2, mode, zeroPhase, enabled)
            % Supports:
            %   MAFilter(stageStruct, fs)
            %   MAFilter(fs, windowSize, mode, zeroPhase, enabled)
            fsVal = 360;
            if nargin >= 1 && isstruct(arg1)
                if nargin >= 2 && ~isempty(arg2), fsVal = arg2; end
            elseif nargin >= 1 && ~isempty(arg1)
                fsVal = arg1;
            end
            obj@BaseFilter('MA_Baseline', fsVal, true, true);
            
            if nargin >= 1 && isstruct(arg1)
                s = arg1;
                if isfield(s, 'Name'),      obj.Name = s.Name; end
                if isfield(s, 'Enabled'),   obj.Enabled = logical(s.Enabled); end
                if isfield(s, 'ZeroPhase'), obj.ZeroPhase = logical(s.ZeroPhase); end
                if isfield(s, 'WindowSize')
                    obj.WindowSize = max(1, round(s.WindowSize));
                elseif isfield(s, 'WindowSec')
                    obj.WindowSize = max(1, round(s.WindowSec * fsVal));
                end
                if isfield(s, 'Mode'), obj.Mode = s.Mode; end
            else
                if nargin >= 2 && ~isempty(arg2),      obj.WindowSize = max(1, round(arg2)); end
                if nargin >= 3 && ~isempty(mode),      obj.Mode = mode; end
                if nargin >= 4 && ~isempty(zeroPhase), obj.ZeroPhase = logical(zeroPhase); end
                if nargin >= 5 && ~isempty(enabled),   obj.Enabled = logical(enabled); end
            end
            obj.design();
        end
        
        function design(obj)
            M = max(1, round(obj.WindowSize));
            if obj.ZeroPhase && mod(M, 2) == 0
                M = M + 1;
            end
            obj.WindowSize = M;
            h_lp = ones(1, M) / M;
            if strcmpi(obj.Mode, 'baseline_remove')
                h_hp = -h_lp;
                centerIdx = ceil(M / 2);
                h_hp(centerIdx) = h_hp(centerIdx) + 1;
                obj.b = h_hp;
            else
                obj.b = h_lp;
            end
        end
    end
    
    methods (Access = protected)
        function y = filterImpl(obj, x)
            if isempty(obj.b), obj.design(); end
            isRow = (size(x, 1) == 1 && size(x, 2) > 1);
            xCol = x(:);
            M = obj.WindowSize;
            
            if obj.ZeroPhase
                pad = floor(M / 2);
                xPad = [flipud(xCol(1:min(pad, end))); xCol; flipud(xCol(max(1, end-pad+1):end))];
                ma = conv(xPad, ones(M, 1) / M, 'same');
                ma = ma(pad + 1 : pad + length(xCol));
            else
                ma = filter(ones(M, 1) / M, 1, xCol);
            end
            
            if strcmpi(obj.Mode, 'baseline_remove')
                yCol = xCol - ma;
            else
                yCol = ma;
            end
            y = yCol;
            if isRow, y = y.'; end
        end
        
        function H = freqzImpl(obj, f)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            if isempty(obj.b), obj.design(); end
            H = freqz(obj.b, 1, f, obj.Fs);
        end
    end
end
