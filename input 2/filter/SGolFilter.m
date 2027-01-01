classdef SGolFilter < BaseFilter
    % Unified Savitzky-Golay filter (Octave + MATLAB) supporting JSON struct or direct args.
    properties
        PolyOrder = 3;
        FrameLen = 15;
        b = [];
    end
    
    methods
        function obj = SGolFilter(arg1, arg2, frameLen, enabled)
            % Supports:
            %   SGolFilter(stageStruct, fs)
            %   SGolFilter(fs, polyOrder, frameLen, enabled)
            fsVal = 360;
            if nargin >= 1 && isstruct(arg1)
                if nargin >= 2 && ~isempty(arg2), fsVal = arg2; end
            elseif nargin >= 1 && ~isempty(arg1)
                fsVal = arg1;
            end
            obj@BaseFilter('SGol_Smooth', fsVal, true, true);
            
            if nargin >= 1 && isstruct(arg1)
                s = arg1;
                if isfield(s, 'Name'),      obj.Name = s.Name; end
                if isfield(s, 'Enabled'),   obj.Enabled = logical(s.Enabled); end
                if isfield(s, 'PolyOrder'), obj.PolyOrder = round(s.PolyOrder); end
                if isfield(s, 'FrameLen'),  obj.FrameLen  = round(s.FrameLen); end
            else
                if nargin >= 2 && ~isempty(arg2),     obj.PolyOrder = round(arg2); end
                if nargin >= 3 && ~isempty(frameLen), obj.FrameLen = round(frameLen); end
                if nargin >= 4 && ~isempty(enabled),  obj.Enabled = logical(enabled); end
            end
            obj.design();
        end
        
        function design(obj)
            flen = max(3, round(obj.FrameLen));
            if mod(flen, 2) == 0, flen = flen + 1; end
            pord = min(flen - 1, max(1, round(obj.PolyOrder)));
            
            obj.FrameLen = flen;
            obj.PolyOrder = pord;
            
            half = (flen - 1) / 2;
            n = (-half:half)';
            V = bsxfun(@power, n, 0:pord);
            B = V * pinv(V);
            obj.b = B(half + 1, :);
        end
    end
    
    methods (Access = protected)
        function y = filterImpl(obj, x)
            if exist('OCTAVE_VERSION', 'builtin'), pkg load signal; end
            if isempty(obj.b), obj.design(); end
            isRow = (size(x, 1) == 1 && size(x, 2) > 1);
            xCol = x(:);
            yCol = sgolayfilt(xCol, obj.PolyOrder, obj.FrameLen);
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
