classdef vBaseFilterApp < handle
    properties
        % common parameters
        system;

        % xtune parameter read from exported json
        cfg;

        record_name;
        sqi;
        frame_size;

        plotInfo;

        duration;

        json_file;
        status;
    end

    methods
        function obj = vBaseFilterApp(json)

            fprintf('[ XTUNE ] : Instantiating Application Instance ...\n');

            % load octave DSP toolbox
              if exist('OCTAVE_VERSION', 'builtin')
                  pkg load signal;
              end

              % for repeated results set seed
              rng(42);

              % load xtune json exported file
              try
                 cfg = jsondecode(fileread(json));
                 obj.json_file = json;
              catch err
                 fprintf('vBaseFilterApp : json load : %s\n', err.message);
                  obj.status = -1;
                 return;
              end
              obj.cfg = cfg;

              obj.system.fs = 360;

              obj.sqi.thr.msqi = 0.2;
              obj.sqi.thr.bsqi = 0.6;
              obj.record_name = '100';

              obj.frame_size = 256;
              obj.plotInfo.start = 20;
              obj.plotInfo.span = 10;
              obj.duration = 100;

              obj.status = 1;
      end



        function delete(obj)
          fprintf('[ XTUNE ] : Application Closing... Status %d\n', obj.status);
        end


        function [orignal, noisy] = getInput(obj, record_name, duration)

                obj.record_name = record_name;
                disp(obj.cfg.Noise);

                io = SignalIO(obj.system.fs);

                cfg = obj.cfg;
                noise = cfg.Noise;


                %io.set_noise_params(noiselevels)
                io.load_mitdb( record_name, duration, 1);
                % overide nosie levels
                io.WFDBService.DCOffset = noise.DCOffset;
                io.WFDBService.BaselineWanderAmp = noise.BaselineWanderAmp;
                io.WFDBService.WanderFreqHz = noise.WanderFreqHz;
                io.WFDBService.PowerlineAmp = noise.PowerlineAmp;
                io.WFDBService.PowerlineNoiseFreq = noise.PowerlineNoiseFreq;
                io.WFDBService.WhiteNoiseAmp = noise.WhiteNoiseAmp;

                io.apply_noise();
                orignal = io.BaseSignal;
                noisy = io.RawSignal;
        end



        function [param] = get_exported_prameters(obj, idx)
          param = obj.cfg.Pipeline.Stages{idx, 1};
        end

      function [report] = validate(obj, orignal, noisy, filtered, ui, tag)

                vBaseFilterApp.plot_ecg_strips(orignal, noisy, filtered, obj.system.fs, obj.plotInfo.start , obj.plotInfo.span, {'org ECG', 'Noisy', 'Filtered (MA + FIR + SGol)'}, tag);

                [sqi.msqi, sqi.hr_est] = BaseECGService.compute_msqi(filtered(:), obj.system.fs);
                [sqi.bsqi_min, sqi.bsqi, sqi.bsqi_std, sqi.SQI_values] = BaseECGService.bsqi_wrapper1(filtered(:), obj.system.fs, obj.record_name);
                [res, message ] = vBaseFilterApp.thr_check(sqi, obj.sqi.thr);
                fprintf('%s\n', message);

              report.res = res;
              report.message = message;
              report.sqi = sqi;
        end
    end
    methods (Static)

        function [res, message] = thr_check(sqi, thr)
            res = 0; % 0 = Pass, 1 = mSQI Fail, 2 = bSQI Fail, 3 = Both Fail
            reasons = {};

            if sqi.msqi < thr.msqi
                res = res + 1;
                reasons{end+1} = sprintf('mSQI too low (%.2f < %.2f)', sqi.msqi, thr.msqi);
            end

            if sqi.bsqi < thr.bsqi
                res = res + 2;
                reasons{end+1} = sprintf('bSQI too low (%.3f < %.3f)', sqi.bsqi, thr.bsqi);
            end

            % Consistent summary string of measured values vs thresholds
            summary = sprintf('[mSQI: %.3f (thr: %.3f) | bSQI: %.3f (thr: %.3f), min = %.3f | HR: %.1f bpm]  ', ...
                            sqi.msqi, thr.msqi, sqi.bsqi, thr.bsqi, sqi.bsqi_min, sqi.hr_est);

            if res == 0
                message = sprintf('[ XTUNE ] : PASS %s - Signal quality meets all thresholds.', summary);
            else
                message = sprintf('[ XTUNE ] : FAIL (code=%d) %s - Reason: %s.', res, summary, strjoin(reasons, '; '));
            end
        end



        function plot_ecg_strips(sig1, sig2, sig3, fs, startSec, fixedTimeSec, labels, tag)

            % Plot three ECG signals in stacked rows over [startSec, startSec + fixedTimeSec],
            % plus a 4th overview row showing the full signal with the active window shaded.
            if nargin < 4 || isempty(fs), fs = 360; end
            if nargin < 5 || isempty(startSec), startSec = 0.0; end
            if nargin < 6 || isempty(fixedTimeSec), fixedTimeSec = 5.0; end

            if nargin < 7 || isempty(labels)
                labels = {'Signal 1 (Raw ECG)', 'Signal 2 (Stage Output)', 'Signal 3 (Final Filtered ECG)'};
            end

            signals = {sig1(:)', sig2(:)', sig3(:)'};
            colors  = {[0.45 0.45 0.45], [0.00 0.45 0.74], [0.85 0.33 0.10]};

            % Compute common max duration and clamp [xMin, xMax] safely
            durations = cellfun(@(s) (length(s) - 1) / fs, signals);
            commonMaxT = max(0, min(durations));

            xMin = max(0, min(startSec, max(0, commonMaxT - fixedTimeSec)));
            xMax = min(commonMaxT, xMin + fixedTimeSec);
            if xMax <= xMin
                xMin = 0;
                xMax = max(commonMaxT, fixedTimeSec);
            end

            ax = zeros(1, 3);
            figure('Name', sprintf('ECG Horizontal Strips - %s', tag), 'NumberTitle', 'off', ...
                'Color', 'w', 'Units', 'normalized', 'Position', [0.08 0.06 0.84 0.86]);

            y_lo = floor(min([sig1(:),; sig2(:); sig3(:)]));
            y_hi = ceil(max([sig1(:),; sig2(:); sig3(:)]));
            % --- Top 3 Rows: Fixed-Window Horizontal Strips ---
            for k = 1:3
                s = signals{k};
                t = (0:(length(s) - 1)) / fs;

                ax(k) = subplot(4, 1, k);
                plot(ax(k), t, s, 'Color', colors{k}, 'LineWidth', 1.1);
                grid(ax(k), 'on');
                xlim(ax(k), [xMin, xMax]);
                set(ax(k), 'XTick', xMin:0.2:xMax); % Standard 0.2 s (200 ms) major ECG grid ticks
                ylabel(ax(k), 'mV');
                title(ax(k), labels{k}, 'FontWeight', 'bold', 'FontSize', 14);

                if k < 3
                    set(ax(k), 'XTickLabel', []);
                else
                    xlabel(ax(k), sprintf('Strip Time (s) [%.1f - %.1f s | 0.2 s Grid]', xMin, xMax));
                end
            end

              linkaxes(ax, 'x'); % Sync zoom/pan across the 3 fixed-window strips

              % --- 4th Row: Full-Length Signal Overview ---
              sFull = signals{3};
              tFull = (0:(length(sFull) - 1)) / fs;
              fullMaxT = max(tFull);

              axFull = subplot(4, 1, 4);
              plot(axFull, tFull, sFull, 'Color', [0.15 0.35 0.20], 'LineWidth', 0.9);
              hold(axFull, 'on');

              % Shade the active window [xMin, xMax] on the full recording
              yl = ylim(axFull);
              patch(axFull, [xMin xMax xMax xMin], [yl(1) yl(1) yl(2) yl(2)], [0.95 0.85 0.20], ...
                  'FaceAlpha', 0.25, 'EdgeColor', [0.80 0.60 0.00], 'LineStyle', '--');
              hold(axFull, 'off');

              grid(axFull, 'on');
              xlim(axFull, [0, max(fullMaxT, xMax)]);
              ylabel(axFull, 'mV');
              xlabel(axFull, sprintf('Full Recording Time (0.0 - %.1f s)', fullMaxT));
              title(axFull, sprintf('Full Signal Overview (Shaded Window: %.1f - %.1f ) ',  xMin, xMax), ...
                  'FontWeight', 'bold', 'Interpreter', 'None');

            %  ylim([y_lo, y_hi]);
          end

    end

end

