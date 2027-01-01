classdef vMAFilter < vBaseFilter
  properties

  endproperties
  methods
    function obj = vMAFilter(params)
      obj@vBaseFilter();
      obj.coeffs = ones(1, params.WindowSize)/params.WindowSize;
    end

  end

end

