function kinds = datasetFileKinds()
%datasetFileKinds  The kinds of file the datasets table marks, in the columns of datasetFileMarks.
%   Each signal (DatasetOutputs.SignalTypes: LFP, MUA, SPIKE, AUX, CSD),
%   then behavior, sorting and spikes. refreshDatasetsTable finds a kind's
%   column by its name, so the list may grow.
%
%   See also datasetFileMarks.
kinds = [DatasetOutputs.SignalTypes "behavior" "sorting" "spikes"];
end
