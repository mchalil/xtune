# xtune — Interactive ECG Signal Conditioning & Filter Tuning Workbench
**xtune** is an object-oriented, cross-platform DSP filter design, interactive tuning, and objective signal quality evaluation framework compatible with both **GNU Octave** and **MATLAB**.
* **Interactive Workbench (`xtune_gui`):** Load synthetic or clinical PhysioNet MITDB ECG recordings, inject physiological and power-line interference, tune multi-stage filter pipelines (`MAFilter`, `FIRFilter`, `SGolFilter`), inspect individual stage Bode responses, benchmark 3-way **SQI (`mSQI` & `bSQI` with configurable thresholds)**, **PSD**, **STFT Spectrogram**, and **2D Modulated Spectrogram**, and export tuned pipelines to JSON.
* **Standalone CLI & Batch Deployment (`xtune_app` / `xtune_batch` / `batch_run`):** For headless, command-line, and category-based MITDB batch execution in **MATLAB** and **GNU Octave**, see **[README_CLI.md](README_CLI.md)**.

## Key Features
### 1. Left Column — Persistent Controls & Modular Filter Tabs
* **Always-Visible Noise & Stage Controls (`ParamControlUI`):** Adjust **DC Offset** (`-2.0` to `+2.0 mV`), **Baseline Wander** (`0` to `1.5 mV`), **50 Hz / 60 Hz Power-Line Hum** (`0` to `1.0 mV`), and **White Gaussian Noise** (`0` to `0.5 mV RMS`) across all tabs; reset extra interference with **Zero Extra Noise**; and toggle individual filter stages (`MA`, `FIR`, `SGol`).
* **Compact Data & Filter Tabs (`DataIOUI`, `MAFilterUI`, `FIRFilterUI`, `SGolFilterUI`):** Generate 5-second synthetic P-QRS-T waveforms, load external `.mat`/`.csv` recordings, save input waveforms (`.mat` or `.csv`), load any of the 48 categorized **PhysioNet MITDB** records via pure-Octave/MATLAB WFDB Format 212 decoding (`WFDBECGService`), and inspect each stage's dual-Y-axis **Magnitude (dB, blue)** and **Phase (deg, gray)** Bode response (`BaseFilterUI`).

### 2. Middle Column — Live Time & Frequency Plots (`xtune_gui`)
* **Time-Domain ECG Waveform:** Overlays the raw/noisy input ECG (gray) and filtered ECG output (blue) with locked axes and a **Fit Axes** reset button.
* **Frequency-Domain Magnitude Spectrum:** Overlays the raw input FFT magnitude spectrum (gray) and filtered output spectrum (red) in dB.

### 3. Right Column — Multi-Tab Evaluation Suite, System Log & Action Bar
* **4-Tab Objective Evaluation Suite (`EvalTabs`):**
  * **`SQI` (`SQIEvalUI`):** 3-way comparison (`Original` vs. `Noisy` vs. `Filtered`) across **mSQI**, **bSQI**, **ModSpec**, **basSQI**, **pliSQI**, and **pSQI** on a grouped bar chart, with editable **mSQI Thresh** (default `0.20`) and **bSQI Thresh** (default `0.60`) reference lines and **red alert card borders** when either drops below threshold.
  * **`Spectrum` (`SpectralEvalUI`):** 3-way Power Spectral Density (`dB/Hz`) comparison and 50/60 Hz band attenuation readout.
  * **`Spectrogram` (`SpectrogramEvalUI`):** Stacked time-frequency STFT spectrograms for Original, Noisy, and Filtered signals.
  * **`ModSpec` (`ModSpecEvalUI`):** Side-by-side 2D Modulated Spectrograms (`Modulation Freq` vs. `ECG Freq`) computed as part of `mSQI`.
* **Scrollable System Log (`SystemLogUI`) & Action Bar (`EvalActionBarUI`):** Logs timestamped status messages, MITDB clinical categories, and full numeric SQI comparison tables; supports **Save JSON**, **Load JSON**, **Reset**, **Save & Exit** (auto-persisting `.xtune_last_session.json`), and **Run**.

## Complete Project File Structure
```text
xtune/
├── README.md               # Interactive GUI documentation & prompt history
├── README_CLI.md           # Standalone MATLAB/Octave CLI, batch & deployment guide
├── xtune.m                 # Main DSP pipeline orchestrator
├── xtune_gui.m             # Top-level 3-column workbench GUI (auto-adds ./filter)
├── TabManager.m            # Portable tab container for GNU Octave
├── SystemLogUI.m           # Scrollable timestamped log console component
├── IOControlUI.m           # Base UI controller for Data & Param views
├── DataIOUI.m              # Data source, MITDB selector, and input save UI
├── ParamControlUI.m        # Persistent noise sliders & stage toggles
├── BaseFilterUI.m          # Shared dual-axis Magnitude/Phase plot view
├── MAFilterUI.m            # Moving Average controls & frequency response
├── FIRFilterUI.m           # FIR notch controls & frequency response
├── SGolFilterUI.m          # Savitzky-Golay controls & frequency response
├── create_filter_ui.m      # Factory function mapping filters to UI views
├── EvalUI.m                # Base 3-way evaluation view with framed alert cards
├── SQIEvalUI.m             # mSQI & bSQI evaluation view with threshold lines
├── SpectralEvalUI.m        # 3-way Power Spectral Density evaluation view
├── SpectrogramEvalUI.m     # 3-way STFT Spectrogram evaluation view
├── ModSpecEvalUI.m         # 3-way 2D Modulated Spectrogram evaluation view
├── EvalActionBarUI.m       # Save JSON | Load JSON | Reset | Save & Exit | Run bar
├── ConfigManager.m         # Pure model JSON serialization/deserialization
├── SessionManager.m        # Auto-session persistence & GUI widget sync
├── BaseECGService.m        # Cross-platform ECG artifact, PSD, STFT, ModSpec & SQI engine
├── SyntheticECGService.m   # Mathematical P-QRS-T ECG generator
├── WFDBECGService.m        # Pure-Octave/MATLAB MITDB Format 212 reader & clinical classifier
├── SignalIO.m              # Signal buffers, .mat/.csv I/O, and service sync
├── xtune_app.m             # Lean single-record CLI entry point -> xtune_cli.run()
├── xtune_batch.m           # Lean MITDB category/list batch entry point -> MITDBBatchRunner
├── batch_run.m             # 6 one-argument preset batch configurations (1..6)
├── xtune_cli.m             # Path setup (including ./filter), CLI option parser & runner
├── CLIInputLoader.m        # Loads .mat (binary & Octave ASCII), .csv, or MITDB record_id + noise
├── MITDBBatchRunner.m      # Category/list batch executor & master summary report writer
├── ReportGenerator.m       # <tag> builder, 3-way SQI evaluator & <tag>_sqi_report.txt writer
├── PlotExporter.m          # Interactive verification plots & configurable-DPI 4-domain PNG exporter
├── OutputManager.m         # Static utility to organize or delete generated <tag> artifacts
└── filter/                 # Cross-platform DSP filter classes (GNU Octave & MATLAB)
    ├── BaseFilter.m        # Unified abstract DSP filter base class
    ├── MAFilter.m          # Moving Average baseline/lowpass filter
    ├── FIRFilter.m         # Windowed FIR bandstop/bandpass filter
    ├── SGolFilter.m        # Savitzky-Golay polynomial smoothing filter
    └── FilterChain.m       # Unified composite filter chain (JSON loader, process, Bode plot)
```

## Launching & Archiving
1. Open **GNU Octave** or **MATLAB**, `cd` to the `xtune` folder, and launch the GUI directly:
   ```matlab
   xtune_gui
   ```
   *(If you modify any `.m` class file during a session, reload with `close all; clear classes; xtune_gui`.)*
2. Run standalone CLI or batch evaluations in **MATLAB** or **GNU Octave** (see **[README_CLI.md](README_CLI.md)**):
   ```matlab
   xtune_app('xtune_tuned_config_100_nominal.json', '100');
   summary = batch_run(6);
   ```
3. Archive all project files (including the `./filter/` subfolder):
   ```matlab
   zip('xtune_project.zip', {'*.m', '*.md', 'filter/*.m'})
   ```

## GUI Design Evolution (Prompt History)
1. **Interactive Noise Controls:** Added slider controls for DC offset, baseline wander, power-line hum, white noise, and a 50 Hz / 60 Hz selector.
2. **Modular I/O & Parameter Controllers:** Extracted I/O controls into `IOControlUI`, split into `DataIOUI` (`Data`) and `ParamControlUI` (`Params`).
3. **Service-Oriented Signal Layer:** Separated signal buffering/I/O (`SignalIO`) from domain waveform/artifact services (`BaseECGService`, `SyntheticECGService`, `WFDBECGService`).
4. **MITDB Clinical Categorization & Status Feedback:** Added a dropdown for all 48 MIT-BIH records with clinical category descriptions, loading/error status indicators, and a scrollable log console.
5. **Plot Stability & Input Export:** Locked time- and frequency-domain plot axes during slider updates and added `.mat`/`.csv` input export.
6. **Filter Bode Plots (`BaseFilterUI`):** Added individual filter frequency response plots displaying Magnitude (blue) and Phase (gray) on a shared dual-axis plot.
7. **Always-Visible Parameter & Evaluation Panels:** Kept `ParamControlUI` and the Evaluation suite persistently visible across all tabs.
8. **3-Way Objective Quality Evaluation (`mSQI` & `bSQI`):** Built `EvalUI` and `SQIEvalUI` comparing Original, Noisy, and Filtered signals across `mSQI` and `bSQI`, plus `SpectralEvalUI`, `SpectrogramEvalUI`, and `ModSpecEvalUI`.
9. **Modular Persistence & Logging (`ConfigManager`, `SessionManager`, `SystemLogUI`):** Extracted JSON save/load into `ConfigManager`, session auto-save/restore (`Save & Exit`, `Reset`) into `SessionManager`, and log console handling into `SystemLogUI`.
10. **3-Column Layout & Quality Threshold Alerts:** Placed controls on the left, time/frequency plots in the middle, and the evaluation suite, system log, and `Save JSON | Load JSON | Reset | Save & Exit | Run` bar on the right, with editable `mSQI` (`0.20`) and `bSQI` (`0.60`) horizontal threshold lines and red alert borders.
11. **Filter Core Isolation & Direct Entry (`./filter/` & `xtune_gui`):** Moved core non-UI DSP filter classes into `./filter/` with automatic path initialization directly inside `xtune_gui`.
