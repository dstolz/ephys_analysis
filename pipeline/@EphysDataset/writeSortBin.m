function rec = writeSortBin(obj, opts)
%writeSortBin  Write the .bin a sort reads, its artifact intervals blanked.
%   REC = ds.writeSortBin() is what runKilosort and runSpikeInterface do
%   before they write a run's files: the artifact intervals are checked
%   (blanking that would erase more than EphysDataset.MaxSilencedFraction
%   of the recording is refused), then toBin writes ds.BinFile (Reuse: a
%   .bin of these data and settings is kept). REC is ds.Processing.bin
%   afterwards, the record of how the .bin was made ([] when none).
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
obj.toBin(ArtifactIntervals=iv, Provenance=opts.Provenance, Reuse=true);   % a .bin of these data and settings is kept
rec = obj.Processing.bin;
end
