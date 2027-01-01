# xtune CLI, Batch & Standalone Deployment Guide (`xtune_app` / `xtune_batch`)
The **xtune CLI & Batch Deployment** suite enables script-driven, headless, and multi-record evaluation of ECG filter pipelines tuned in `xtune_gui`. Built on a single unified OOP filter codebase (`BaseFilter`, `MAFilter`, `FIRFilter`, `SGolFilter`, `FilterChain`), it runs identically in both **MATLAB** and **GNU Octave**—loading JSON configurations exported from the GUI, accepting `.mat`/`.csv` files or direct **PhysioNet MITDB record IDs**, overriding noise levels via command-line arguments, running category-based MITDB batch sweeps, and exporting unified `<tag>` bundles of `.txt` SQI reports and PNG figures.
> **Interactive GUI Documentation:** For the interactive 3-column filter tuning workbench (`run_xtune_demo`), see **[README.md](README.md)**.

## Modular CLI & Batch Architecture
```text
Entry Points:
├── xtune_app.m             # Lean single-record CLI wrapper -> xtune_cli.run(...)
├── xtune_batch.m           # Lean batch runner wrapper -> MITDBBatchRunner
└── batch_run.m             # 6 one-argument preset batch configurations (1..6)

Core CLI & Batch Classes:
├── xtune_cli.m             # Path initialization, CLI option parser & single-run orchestrator
├── CLIInputLoader.m        # Loads .mat (MATLAB binary & Octave ASCII), .csv, or MITDB record_id + noise overrides
├── MITDBBatchRunner.m      # Filters MITDB records by clinical category/list & generates master batch summary
├── FilterChain.m           # Composite filter pipeline instantiated from exported JSON
│   ├── BaseFilter.m        # Unified abstract DSP filter base class (apply, process, freqResponse)
│   ├── MAFilter.m          # Moving Average baseline/lowpass stage
│   ├── FIRFilter.m         # Windowed FIR bandstop/bandpass stage
│   └── SGolFilter.m        # Savitzky-Golay polynomial smoothing stage
├── ReportGenerator.m       # Builds <tag>, evaluates 3-way SQI metrics, checks thresholds & writes <tag>_sqi_report.txt
│   └── BaseECGService.m    # Cross-platform spectral, modulation-spectral & SQI engine
└── PlotExporter.m          # Interactive verification plots & configurable-DPI 4-domain PNG exporter
```

## Single-Record CLI Usage (`xtune_app`)
* **Run with a `.mat` or `.csv` ECG file:**
  ```matlab
  [y, chain, sqiReport] = xtune_app('xtune_tuned_config_100_nominal.json', 'ecg_input_100_nominal.mat');
  ```
* **Run directly with a PhysioNet MITDB `record_id` (`'100'`, `'105'`, `'207'`, `'mitdb:119'`, or numeric `100`):**
  ```matlab
  [y, chain, sqiReport] = xtune_app('xtune_tuned_config_100_nominal.json', '100');
  ```
* **Override noise levels and plot resolution (`DPI`, default `600`):**
  ```matlab
  xtune_app('xtune_tuned_config_100_nominal.json', '100', ...
      'DPI', 600, 'PowerlineAmp', 0.9, 'WhiteNoiseAmp', 0.32);
  ```
  Writes `<tag>_sqi_report.txt` alongside `<tag>_timedomain.png`, `<tag>_spectraldomain.png`, `<tag>_spectrogram.png`, and `<tag>_modspectrogram.png`.

## MITDB Category Batch Usage (`xtune_batch` & `batch_run`)
* **Flexible batch calls (`xtune_batch` — defaults to `150 DPI` and `'Quiet', true`):**
  ```matlab
  summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'All');          % All 48 MITDB records
  summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Normal');       % Single category keyword
  summary = xtune_batch('xtune_tuned_config_100_nominal.json', {'100', '105'}); % Explicit record/category list
  summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Ventricular', 'DPI', 300, 'PowerlineAmp', 0.8);
  summary = xtune_batch('xtune_tuned_config_100_nominal.json', 'Normal', 'SkipPlots', true); % Ultra-fast .txt only
  ```
* **One-argument preset runner (`batch_run`):**
  ```matlab
  summary = batch_run(1);   % Preset 1: All 48 MITDB records (150 DPI)
  summary = batch_run(2);   % Preset 2: 'Normal' category with 150 DPI PNG plots
  summary = batch_run(3);   % Preset 3: Explicit record list {'100', '105', '207'}
  summary = batch_run(4);   % Preset 4: 'Ventricular' category + CLI noise overrides
  summary = batch_run(5);   % Preset 5: Ultra-fast SQI-only sweep across all 48 records ('SkipPlots', true)
  summary = batch_run(6);   % Preset 6: Ultra-fast SQI-only sweep for 'Normal' category only ('SkipPlots', true)
  ```

## Supported CLI & Batch Options

| Option Name | Default (Single / Batch) | Description |
| :--- | :--- | :--- |
| **`'DPI'`** / **`'ResolutionDPI'`** | `600` / `150` | PNG export resolution in dots per inch |
| **`'Quiet'`** / **`'NoGui'`** | `false` / `true` | Suppresses interactive figure popups during execution |
| **`'SkipPlots'`** / **`'NoPlots'`** | `false` / `false` | Skips PNG plot generation for ultra-fast `.txt`-only SQI sweeps |
| **`'DCOffset'`** | From JSON | Overrides constant baseline offset (`mV`) |
| **`'BaselineWanderAmp'`** | From JSON | Overrides low-frequency respiratory drift amplitude (`mV`) |
| **`'WanderFreqHz'`** | From JSON | Overrides baseline wander frequency (`Hz`) |
| **`'PowerlineAmp'`** | From JSON | Overrides 50/60 Hz mains interference amplitude (`mV`) |
| **`'PowerlineNoiseFreq'`** | From JSON | Overrides mains frequency (`50` or `60 Hz`) |
| **`'WhiteNoiseAmp'`** | From JSON | Overrides additive white Gaussian noise RMS amplitude (`mV`) |

## Sample Batch Summary Output (`<jsonBase>_cat_Normal_batch_summary.txt`)
```text
================================================================================
xtune MITDB Batch Summary | Filter: "Normal" | Config: xtune_tuned_config_100_nominal.json
Total Records: 12 | Passed: 12 | Alert/Failed: 0
================================================================================
Rec   mSQI(Noisy->Filt)   bSQI(Noisy->Filt)   SNR Gain   Status                   Category
--------------------------------------------------------------------------------
100    57.1% ->  81.8%    0.480 -> 1.000     +3.2 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Clean Baseline)
101    55.9% ->  83.8%    0.545 -> 0.700     +3.4 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Mild Drift)
103    65.6% ->  85.2%    0.957 -> 1.000     +5.6 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (High Amplitude R)
112    45.2% ->  83.9%    0.444 -> 1.000     -5.5 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (50/60Hz Hum)
113    58.8% ->  82.5%    0.778 -> 1.000     +3.6 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Tall Peaked T-Waves)
115    62.9% ->  84.2%    0.900 -> 1.000     -0.3 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Clean Reference)
117    40.0% ->  81.0%    0.400 -> 1.000     -5.0 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Low Amplitude)
121    44.5% ->  86.0%    0.250 -> 1.000     -4.2 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Baseline Drift)
122    67.8% ->  88.9%    0.867 -> 0.966     -4.7 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Clean Reference)
123    64.7% ->  86.3%    0.571 -> 1.000     -5.2 dB   PASS (Above Thresholds)  Normal Sinus Rhythm (Occasional PVCs)
220    65.0% ->  84.7%    1.000 -> 1.000     -2.0 dB   PASS (Above Thresholds)  Normal Sinus Rhythm & APCs
234    63.6% ->  86.6%    0.621 -> 0.966    +10.5 dB   PASS (Above Thresholds)  Normal Sinus Rhythm & Junctional Escape
```

## CLI & Batch Evolution (Prompt History)
1. **Unified Filter Base & Composite Class (`BaseFilter` & `FilterChain`):** Created a cross-platform filter hierarchy (`BaseFilter`, `MAFilter`, `FIRFilter`, `SGolFilter`, `FilterChain`) whose constructor accepts JSON files exported from `xtune_gui`, providing `process(x)` and dual-axis `viewFreqResponse()` (`yyaxis` in MATLAB / `plotyy` in Octave).
2. **Standalone Runner & Octave ASCII `.mat` Compatibility (`xtune_app`):** Built `xtune_app` with input loading, `chain.process(x)`, input/output plotting, and automatic fallback parsing for GNU Octave ASCII `.mat` files.
3. **Command-Line Noise Overrides (`xtune_cli`):** Added support for passing noise parameters (`DCOffset`, `BaselineWanderAmp`, `PowerlineAmp`, `PowerlineNoiseFreq`, `WhiteNoiseAmp`) via Name-Value pairs or struct to override JSON noise levels.
4. **Dedicated SQI Report Generator & Tag Builder (`ReportGenerator`):** Extracted 3-way SQI calculation, threshold verification (`PASS` vs. `ALERT`), `<tag>` construction (`build_tag`), and `SystemLogUI`-formatted `.txt` report generation into `ReportGenerator.m`.
5. **Direct MITDB `record_id` Input Support (`CLIInputLoader` / `SignalIO`):** Extracted input loading into `CLIInputLoader.m` so any non-file `record_id` (e.g., `'100'`) is fetched directly using the existing `SignalIO.load_mitdb()` / `WFDBECGService` interface.
6. **Configurable-DPI Multi-Domain PNG Export (`PlotExporter`):** Extracted interactive figure rendering (`plot_io`) and configurable-DPI PNG export (`<tag>_timedomain.png`, `<tag>_spectraldomain.png`, `<tag>_spectrogram.png`, `<tag>_modspectrogram.png`) into `PlotExporter.m`, unified with `<tag>_sqi_report.txt`.
7. **Category-Based MITDB Batch Runner & Presets (`MITDBBatchRunner`, `xtune_batch`, `batch_run`):** Extracted MITDB clinical category filtering, multi-record execution (`150 DPI` default, `'Quiet'` mode, `'SkipPlots'` fast sweep), and master summary reporting into `MITDBBatchRunner.m`, exposed via `xtune_batch.m` and `batch_run(1..6)`.
