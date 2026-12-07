function [st, fitted] = prepareICAInDialog(d, dlg, opts)
%prepareICAInDialog  Work out dataset D's ICA model with the progress dialog DLG showing it.
%   ST = prepareICAInDialog(D, DLG) does what the first read of a
%   recording with ICA denoising on does without a word
%   (EphysDataset.prepareICA: a sample of the recording read and the
%   components fitted, or the model kept in <Name>_ica.mat read back),
%   under the dialog the work is shown with: DLG (a uiprogressdlg) goes
%   determinate and shows each phase in turn, reading the fit sample, then
%   the fit (Picard's iteration and gradient, or rica's fit), its bar
%   and time left (ProgressClock) starting again at each phase. ST is the
%   ICA state, [] when ICA is off for D (nothing happens then).
%   prepareICAInDialog(D, DLG, Refresh=true) fits again even when a model
%   is held (the ICA components window's Fit again). DLG may be [] (no
%   progress shown).
%   prepareICAInDialog(D, DLG, Heading=H) puts the line H above each
%   message (Fit ticked: which dataset of how many, onICAFitTicked).
%   [ST, FITTED] = prepareICAInDialog(...) also says whether the model was
%   fitted here (true) or was held or read back from <Name>_ica.mat
%   (false; prepareICA reports progress only while it fits).
%
%   A dialog made with "Cancelable", "on" stops the work at its next
%   report once Cancel is pressed (every Picard iteration; rica only
%   between its fits): error prepareICAInDialog:Canceled, and nothing is
%   kept (no model, no <Name>_ica.mat).
%
%   See also EphysDataset.prepareICA, onICAComponents, onICAFitTicked, prepareWCARInDialog.
arguments
    d (1,1) EphysDataset
    dlg = []
    opts.Refresh (1,1) logical = false
    opts.Heading (1,1) string = ""
end
st = [];
fitted = false;
if ~d.icaOn()
    return
end
clock = ProgressClock();
phase = "";
st = d.prepareICA(Refresh=opts.Refresh, ProgressFcn=@show);

    function show(~, ~, msg, info)
        %show  One report of prepareICA: INFO.phase and the fraction within it.
        fitted = true;
        if isempty(dlg) || ~isvalid(dlg); return; end
        if info.phase ~= phase
            phase = info.phase;
            clock.restart();   % the time left of this phase, not of the one before
        end
        frac = min(max(info.fraction, 0), 1);
        dlg.Indeterminate = "off";
        dlg.Value = frac;
        txt = clock.message(msg, frac);
        if opts.Heading ~= ""
            txt = opts.Heading + newline + txt;
        end
        dlg.Message = char(txt);
        drawnow limitrate;
        if dlg.CancelRequested
            error('prepareICAInDialog:Canceled', 'The ICA fit of %s was canceled.', d.Name);
        end
    end
end
