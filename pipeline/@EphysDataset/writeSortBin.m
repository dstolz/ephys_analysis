function rec = writeSortBin(obj, opts)
%writeSortBin  Write the .bin a sort reads, its artifact intervals blanked.
%   REC = ds.writeSortBin() is what runKilosort and runSpikeInterface do
%   before they write a run's files: the artifact intervals are checked
%   (blanking that would erase more than EphysDataset.MaxSilencedFraction
%   of the recording is refused), then toBin writes ds.BinFile (Reuse: a
%   .bin of these data and settings is kept). REC is ds.Processing.bin
%   afterwards, the record of how the .bin was made ([] when none).
%
%   While ds.BinFilter is on (the default) the .bin is written band-pass
%   filtered from ds.BinHighpassHz to ds.BinLowpassHz (300-6000 Hz by
%   default; a high-pass alone when BinLowpassHz is 0): a zero-phase
%   4th-order Butterworth, each chunk filtered with its neighbors in view
%   (toBin FilterEdgeMode "overlap"), so no chunk boundary leaves a filter
%   transient. phy, which reads the .bin, then shows the spike band the
%   sorter sorted; the sorter filters it again as it always does (Kilosort4
%   at highpass_cutoff), which changes little. params.py keeps
%   hp_filtered = False: that flag says the file is Kilosort4's whitened
%   copy (readPhyWaveforms).
%
%   Writing the .bin is most of the time a sort takes before it can start,
%   so it is a call of its own: EphysPipeline.runSorting runs it on a
%   worker of the process pool (parfeval) while the next dataset's
%   artifacts are found, then keeps REC in the dataset's Processing.bin
%   and calls runKilosort / runSpikeInterface with BinWritten=true, which
%   write the run's files only. The caller takes the sort lock (RunLock)
%   first, as runKilosort does.
%
%   Options
%     ArtifactIntervals  [k x 2] seconds to blank ([] = none; default NaN =
%                        ds.artifactIntervals(): manual + auto when enabled)
%     Provenance         ephysProvenance() of the run writing it ([] = made here)
%     Caller             the function named in the error identifier
%                        (EphysDataset:<Caller>:MostlySilenced; default
%                        "runKilosort")
%     What               the sorter named in the error message (default
%                        "Kilosort4")
%
%   See also EphysDataset.runKilosort, EphysDataset.runSpikeInterface,
%   EphysDataset.toBin, EphysPipeline.runSorting.

arguments
    obj (1,1) EphysDataset
    opts.ArtifactIntervals double = NaN
    opts.Provenance = []
    opts.Caller (1,1) string = "runKilosort"
    opts.What (1,1) string = "Kilosort4"
end

[iv, given] = explicitIntervals(opts.ArtifactIntervals);
if ~given
    iv = obj.artifactIntervals();
end
if isnan(obj.Fs) || isempty(obj.PerFile); obj.refreshMetadata(); end
[share, covered] = EphysDataset.silencedFraction(iv, obj.NumSamples / obj.Fs);
if share > EphysDataset.MaxSilencedFraction
    error("EphysDataset:" + opts.Caller + ":MostlySilenced", ...
        ['Artifact blanking would erase %.0f%% of the recording (%d period(s), %.4g of %.4g s; ' ...
         'limit %.0f%%). %s would find no spikes. Check the artifact detector settings ' ...
         'or turn off artifact silencing for this dataset.'], 100 * share, size(iv, 1), ...
        covered, obj.NumSamples / obj.Fs, opts.What, 100 * EphysDataset.MaxSilencedFraction);
end
args = [{'ArtifactIntervals', iv, 'Provenance', opts.Provenance, ...
    'Reuse', true}, filterArgs(obj)];   % Reuse: a .bin of these data and settings is kept
obj.toBin(args{:});
rec = obj.Processing.bin;
end


function args = filterArgs(obj)
%filterArgs  toBin's write-filter options for ds.BinFilter / BinHighpassHz / BinLowpassHz.
%   A zero-phase 4th-order Butterworth band-pass (a high-pass when
%   BinLowpassHz is 0), each chunk filtered with its neighbors in view
%   (FilterEdgeMode "overlap") over as many samples as the filter takes to
%   forget an edge (filterPad), so no chunk boundary leaves a transient a
%   sorter would take for a spike.
args = {};
if ~obj.BinFilter
    return
end
lo = obj.BinHighpassHz;
hi = obj.BinLowpassHz;
if hi > 0
    if hi <= lo
        error('EphysDataset:writeSortBin:BadBand', ...
            'The .bin''s low-pass cut-off (BinLowpassHz, %g Hz) must be above its high-pass cut-off (BinHighpassHz, %g Hz), or 0 for none.', hi, lo);
    end
    if hi >= obj.Fs / 2
        error('EphysDataset:writeSortBin:LowpassAboveNyquist', ...
            ['The .bin''s low-pass cut-off (BinLowpassHz, %g Hz) must be below half the sample rate (%g Hz). ' ...
             'Lower it, or set it to 0 for a high-pass only.'], hi, obj.Fs / 2);
    end
    type = "bandpass";
    cutoff = [lo hi];
else
    type = "highpass";
    cutoff = lo;
end
args = {'Filter', true, 'FilterType', type, 'FilterCutoff', cutoff, 'FilterOrder', 4, ...
    'FilterEdgeMode', "overlap", 'OverlapSamples', filterPad(type, cutoff, obj.Fs, 1e-6)};
end
