classdef vFIRFilter < vBaseFilter
  properties

  endproperties
  methods
    function obj = vFIRFilter(params)
      obj@vBaseFilter();
      obj.coeffs = fir1(params.Order, params.CutoffFreq, params.FilterType);
    end

  end

end

