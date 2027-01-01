classdef vBaseFilter < handle
  properties
    coeffs;
    zi

  endproperties
  methods
    function obj = vBaseFilter()
      obj.zi = [];

    end
    function y = process(obj, x)
      [y, obj.zi] = filter (obj.coeffs, 1, x, obj.zi);
    endfunction
  end

  methods (Static)
       function coeffs = vandermonde_matrix(FrameLen, PolyOrder, idx)
        m = (FrameLen - 1) / 2;
        k = (-m:m)';
        pinv_V = pinv(k .^ (0:PolyOrder));
        coeffs = pinv_V(idx, :);
    end
  endmethods
end

