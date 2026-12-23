function reason = figureLayerError(ME)
%figureLayerError  A figure layer's skip reason from an error its data raised, or the error again.
%   REASON = figureLayerError(ME) is the message of ME when it says the
%   dataset lacks what a layer or a panel's own epochs need (no unit left
%   after the selection, no event of a line, no column, no value, no
%   probe map, a signal's baseline with no sample in the window, a rate's or
%   PSTH's baseline its measure cannot use (a probability's not as long as
%   the window, a z-score's of fewer than two bins), windows shorter than a
%   unit correlation's bin, a signal
%   filter that cannot run at the rate the signal is read at; for the
%   Chronux panels no trial or segment left, a pair or field channel not
%   at hand, a moving window longer than the epoch, a result over its
%   limit, settings chronuxSettings refuses, ...; for a phase coherence
%   panel a moving window longer than the epoch, no frequency in fpass,
%   a result over its limit; for an STRF panel a stimulus file that is
%   missing or unreadable, a presentation log that does not match the
%   stimulus line, no stimgen to rebuild an envelope, settings rippleStrf
%   refuses; for the trial panels a
%   trial selection that cannot be applied, a measure with no value or
%   whose trial parameter is missing or not numeric): the
%   layer (or the panel) is skipped with it and the
%   rest of the figure is still computed. ChronuxDataset:NoChronux (the
%   toolbox is not on the MATLAB path) gives "Chronux is not on the path".
%   Any other error, and above all
%   EphysAnalysisRunner:Canceled, is rethrown.
%
%   See also EphysAnalysisRunner.computeFigure, figureSkipReason.

skippable = ["selectUnits:NoUnits" "selectUnits:NoDetected" "selectUnits:NoneLeft" ...
    "selectChannels:NoSignal" "selectChannels:BadChannels" ...
    "resolveEvents:NoEvents" "resolveEvents:NoLine" "resolveEvents:NoTrials" "resolveEvents:NoParam" "resolveEvents:BadParam" ...
    "epochEvents:NoLine" "epochEvents:NoTrials" "epochIntervals:NoOffsets" "epochTable:NoEpochs" "epochTable:NoColumn" ...
    "probeMapValues:NoProbe" "spikePSTH:BadWindow" "spikePSTH:NoneModulated" "tuningCurve:NoValues" ...
    "firingRate:BadBaseline" "spikePSTH:BadBaseline" "unitCorrelation:BadWindow" ...   % a baseline the measure cannot use; no window as long as a bin
    "evokedPotential:BadBaseline" "SignalFilter:Unusable" ...   % a filter's cutoff at or above the Nyquist frequency of the rate read
    "chronuxCoherence:BadPair" "chronuxSpikeField:NoField" "chronuxUnitCoherence:BadPair" "chronuxSpecgram:Short" ...
    "chronuxSpecgram:TooLarge" "chronuxSpikeSpecgram:Short" "chronuxSpikeSpecgram:TooLarge" ...
    "chronuxSpikeField:Short" "chronuxSpikeField:TooLarge" "chronuxUnitCoherence:Short" "chronuxUnitCoherence:TooLarge" "chronuxCoherence:Short" "chronuxCoherence:TooLarge" "chronuxTimeBase:NoTrials" ...
    "chronuxTimeBase:BadValue" "chronuxSettings:BadValue" "chronuxSettings:Baseline" ...
    "chronuxNormalize:NoBaseline" "chronuxParams:Fpass" ...   % no window wholly inside the baseline; fpass above the layer's Nyquist
    "phaseCoherence:Short" "phaseCoherence:Fpass" "phaseCoherence:TooLarge" ...   % a phase coherence panel's
    "rippleStimuli:NoFile" "rippleStimuli:BadFile" "rippleStimuli:Ref" "rippleStimuli:Count" "rippleStimuli:Timing" ...
    "rippleStimuli:Item" "rippleStimuli:NoParam" "rippleStimuli:NoStimgen" "rippleStimuli:Regenerated" ...
    "rippleStrf:NoStimgen" "rippleStrf:MixedStimuli" "rippleStrf:Grid" "rippleStrf:Skip" "rippleStrf:MaxLag" ...
    "rippleStrf:Overlap" "rippleStrf:NoStimulus" ...   % an STRF panel's: its stimulus file, its match to the line, its settings
    "stimgen:DMR:GeneratorVersion" "stimgen:DMR:NotADmrRecord" "stimgen:TORC:NotATorcRecord" ...   % a record stimgen cannot read
    "selectTrials:NoTrials" "selectTrials:NoParam" "selectTrials:NoRespCode" "selectTrials:TooManyGroups" ...
    "trialSelection:BadFilter" "trialMeasure:NoValues" "trialMeasure:NoParam" "trialMeasure:BadParam"];   % a trial panel's selection and measures
if string(ME.identifier) == "ChronuxDataset:NoChronux"   % the spectral panels: the toolbox, not the data
    reason = "Chronux is not on the path";
    return
end
if ~ismember(string(ME.identifier), skippable)
    rethrow(ME);
end
reason = string(ME.message);
end
