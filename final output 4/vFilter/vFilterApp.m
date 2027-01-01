classdef vFilterApp < vBaseFilterApp
    properties

    end

    methods
        function obj = vFilterApp(json)
          obj@vBaseFilterApp(json)
        end

        function y = filter(obj, x, frame_size)
          params_ma1 = obj.get_exported_prameters(1);
          params_fir1 = obj.get_exported_prameters(2); params_fir1.CutoffFreq = params_fir1.CutoffFreq/(obj.system.fs/2);
          params_sgol1 = obj.get_exported_prameters(3);

          oMa1 = vMAFilter(params_ma1);
          oFIR1 = vFIRFilter(params_fir1);
          oSGol1 = vSGolFilter(params_sgol1);

          N = length(x);
          y = zeros(1, N);

          for start_idx = 1:frame_size:N
            end_idx = min(start_idx + frame_size, N);
            frame = x(start_idx:end_idx);
            baseline = oMa1.process(frame);
            notchout = oFIR1.process(frame - baseline);
            y1 = oSGol1.process(notchout);
            y(start_idx:end_idx) = y1;
          endfor
        endfunction

    end


    methods (Static)
        function tst(json, record_name)
          app = vFilterApp(json);
          duration = 120;
          frame_size = 256;
          [original, noisy] = app.getInput(record_name, duration);
          filtered = app.filter(noisy, frame_size);
          app.validate(original, noisy, filtered, 1, sprintf('tag-%s-%s', json, record_name));
        endfunction
    end
end

