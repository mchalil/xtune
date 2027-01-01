Digital Filter Design, Implementation and Domain specific Performance Evaluation
================================================================================
--------------------------------------------------------------------------------
1. Introduction 
===============
Filtering is one of the most common signal processing operations. It can be
 performed in the time domain, frequency domain, or other domains such as 
sub-band or wavelet domains. Filtering is typically applied to data to 
select or eliminate specific sections or bands, or to remove fast or slow 
changes. It can also be used to equalize gains or phases. In this task, 
we use filtering for noise reduction by selecting a known frequency band 
and blocking the rest.

The key factor in designing a filter is selecting the right type. This 
decision is based on the signal, its nature, and the specific 
requirements of the processing stage following the filter.
In this example, we use filtering for ECG pre-processing. Standards 
typically do not specify how to handle input data pre-processing, yet in 
practice, it is critical. Consider the possible variations between 
real-world device data and data collected under controlled lab conditions. 
These variations can be caused by sensor quality, humidity, temperature, 
power supply interference, subject movement, signal breaks, clipping, pops, 
and other artifacts.

2. Input and Output 
===================
input 1: ECG test signal 
-------
.dat
ECG samples from MITDB is used as input signal. https://physionet.org/content/mitdb/1.0.0/
Copyright : Open Data Commons Attribution License (ODC-By) v1.0

.m 
MSQI Toolbox : https://github.com/MuSAELab/amplitude-modulation-analysis-matlab.git  under MIT License 


input 2: tools boxes and m files 
-------

bsqi_wrapper.m : wrpper for mSQI toolbox 
PhysioNet-Cardiovascular-Signal-Toolbox : https://github.com/cliffordlab/PhysioNet-Cardiovascular-Signal-Toolbox.git under BSD 3-Clause License

setup.m : script to set the paths for the toolboxes 

ecg_pp.m : gemini generated  filter functions, manually code helper functions for data reading, plotting, str computation and the call framework. 

get_fir_coeff.m : gemini generated  filter coeff design functions 

    fir_coef_design code generated with gemini. following prompts are used 
     - pl give me an FIR filter of the order 128 matlabcode for ECG pre-processing 5 Hz and 15Hz
     - make it a function to get coefficient. say get_fir_coeff(f_low,f_high, fs, order)
     - on plot : please make x axis same for both mag and phase

prepare_report.m : a script to prepare txt report from the test tate and json files 

output1 : test report file 
-------
the report includes the SQI (Both AMA and Phyionet ) values for applicable cases, SNR values for all cases, filter type and respective parameters 

the report also contains the filter tunned parameters


output2 : time domain plots 
-------
plots of original input, noise added signal, filtered signals. 2 second zoomed plots are added to visualize the QRS, for all cases. 


output3 : sprctral domain plots 
-------
spectrogram of original input, noise added signal, filtered signals. 

output4: final tuning app 
-------
this matlab script to perform tuning. this script make calls to toolboxes and other functions in input2. 

output5: readme 
-------
readme talks about the tuning setup and procedure. this also gives indroduction about the overall signal processing aspect of this task. 

output6: filter parameters 
--------
parameters after tuning



3. Process 
==========


a. Design Approach:
-------------------
Moving Average, Savitzky–Golay filter, FIR fitlers are the basic filter types 
selected. 

b. Tuning Overview:
-------------------
select the noise level (for testing) such that SQI levels go lower for 
signal_noisy . apply filters and measure the  SQI levels for the signal_filtered . at this point AMA SQI(mSQI)shall be  higher than that with signal_noisy. 

c. How to use the demo package:
------------------------------
a. unzip the zip files to a folder 
b. ensure that octave is installed
c. open terminal and run following command to to set toolbox paths
    make setpath 
d. to run the test with specified parameters run the following command
    make run 

