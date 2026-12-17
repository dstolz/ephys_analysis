function tf = icaChosenByHand(obj)
%icaChosenByHand  Whether dataset DS's ICA components were chosen by a person on a known model.
%   TF = icaChosenByHand(DS) is true while a choice is set (ICARemove, or
%   ICARemoveSource, so a reviewed "remove none" counts), it was not made by
%   icaSuggest (ICARemoveSource not "suggested": "manual", or components set
%   by a script without a source) and the model it was made on is named
%   (ICAModelKey not ""). Such a choice locks its model (icaCuratedState):
%   prepareICA never fits it again on its own.
%
%   See also icaCuratedState, EphysDataset.prepareICA.

tf = (~isempty(obj.ICARemove) || obj.ICARemoveSource ~= "") && obj.ICARemoveSource ~= "suggested" ...
    && obj.ICAModelKey ~= "";
end
