classdef vSGolFilter < vBaseFilter
  properties

  endproperties
  methods
    function obj = vSGolFilter(params)
      obj@vBaseFilter();
          m = (params.FrameLen - 1) / 2;
          k = (-m:m)';
          pinv_V = pinv(k .^ (0:params.PolyOrder));
          obj.coeffs = pinv_V(1, :);
    end

  end
end

