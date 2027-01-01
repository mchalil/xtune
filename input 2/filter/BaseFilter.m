classdef BaseFilter < handle
    % Unified DSP filter base class compatible with both GNU Octave and MATLAB.
    properties
        Name = 'BaseFilter';
        Fs = 360;
        Enabled = true;
        ZeroPhase = true;
    end
    
    methods
        function obj = BaseFilter(name, fs, enabled, zeroPhase)
            if nargin >= 1 && ~isempty(name),      obj.Name = name; end
            if nargin >= 2 && ~isempty(fs),        obj.Fs = fs; end
            if nargin >= 3 && ~isempty(enabled),   obj.Enabled = logical(enabled); end
            if nargin >= 4 && ~isempty(zeroPhase), obj.ZeroPhase = logical(zeroPhase); end
        end
        
        function design(obj)
            % Override in subclasses
        end
        
        function y = apply(obj, x)
            if ~obj.Enabled
                y = x;
                return;
            end
            y = obj.filterImpl(x);
        end
        
        function y = process(obj, x)
            % Alias for apply()
            y = obj.apply(x);
        end
        
        function [H, f] = freqResponse(obj, nfft)
            if nargin < 2 || isempty(nfft), nfft = 2048; end
            f = linspace(0, obj.Fs / 2, nfft)';
            if ~obj.Enabled
                H = ones(size(f));
                return;
            end
            H = obj.freqzImpl(f);
        end
    end
    
    methods (Access = protected)
        function y = filterImpl(obj, x)
            y = x;
        end
        
        function H = freqzImpl(obj, f)
            H = ones(size(f));
        end
    end
end
