function st = prepareICAInDialog(d, dlg, opts)
%prepareICAInDialog  Work out dataset D's ICA model with the progress dialog DLG showing it.
%   ST = prepareICAInDialog(D, DLG) does what the first read of a
%   recording with ICA denoising on does without a word
%   (EphysDataset.prepareICA: a sample of the recording read and the
%   components fitted, or the model kept in <Name>_ica.mat read back),
%   under the dialog the work is shown with: DLG (a uiprogressdlg) goes
%   determinate and says how far the fit is and the time left. ST is the
%   ICA state, [] when ICA is off for D (nothing happens then).
%   prepareICAInDialog(D, DLG, Refresh=true) fits again even when a model
%   is held (the ICA components window's Fit again). DLG may be [] (no
%   progress shown).
%
%   See also EphysDataset.prepareICA, onICAComponents, prepareWCARInDialog.
arguments
    d (1,1) EphysDataset
    dlg = []
    opts.Refresh (1,1) logical = false
end
st = [];
if ~d.icaOn()
    return
end
clock = ProgressClock();
st = d.prepareICA(Refresh=opts.Refresh, ...
    ProgressFcn=@(done, total, msg) show(dlg, clock, done / max(total, 1), msg));
end


function show(dlg, clock, frac, msg)
if isempty(dlg) || ~isvalid(dlg); return; end
dlg.Indeterminate = "off";
dlg.Value = min(max(frac, 0), 1);
dlg.Message = char(clock.message(msg, frac));
drawnow limitrate;
end
