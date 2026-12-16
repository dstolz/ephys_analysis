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
%   progress shown: the fit runs to its end).
%   DLG may also be a function that makes the dialog, DLG = @() uiprogressdlg(...):
%   it is called at the first report, so the dialog shows only while a
%   fit runs (prepareICA reports nothing when the model is held or read
%   back), and closed here when the work ends, whatever the outcome (the
%   Artifacts plot: artICAModel).
%   prepareICAInDialog(D, DLG, Heading=H) puts the line H above each
%   message (Fit ticked: which dataset of how many, onICAFitTicked).
%   [ST, FITTED] = prepareICAInDialog(...) also says whether the model was
%   fitted here (true) or was held or read back from <Name>_ica.mat
%   (false; prepareICA reports progress only while it fits).
%   prepareICAInDialog(D, DLG, Pipeline=P), P a function giving an
%   EphysPipeline (the app's buildPipeline): while the automatic
%   detection is placed before ICA, a fit leaves out the periods it finds,
%   and takes them from that pipeline (artifactIntervalsFor): the
%   detection kept in the app's store (what Detect / Preview found, or an
%   earlier fit), else in <Name>_artifacts.json, else detected now under
%   the dialog (the detection's progress, then the fit's) and kept. P is
%   called only when a fit needs the periods. Without P, or when P fails
%   (the project not scanned under the config's root, say), the fit
%   detects on its own, as prepareICA does, and keeps nothing.
%
%   A dialog made with "Cancelable", "on" stops the work at its next
%   report once Cancel is pressed (every Picard iteration; rica only
%   between its fits): error prepareICAInDialog:Canceled, and nothing is
%   kept (no model, no <Name>_ica.mat). So does a dialog that was given
%   and is gone (deleted, or its figure closed: the ICA components window
%   closed during its Fit again), since nobody is left to see or cancel
%   the fit.
%
%   See also EphysDataset.prepareICA, onICAComponents, onICAFitTicked.
arguments
    d (1,1) EphysDataset
    dlg = []
    opts.Refresh (1,1) logical = false
    opts.Heading (1,1) string = ""
    opts.Pipeline = []
end
st = [];
fitted = false;
if ~d.icaOn()
    return
end
given = ~isempty(dlg);                      % a dialog (or its maker) was given: its loss cancels
make = [];
if isa(dlg, 'function_handle')
    make = dlg;                             % made at the first report, closed here
    dlg = [];
end
% Set when show makes the dialog. Its task holds the dialog itself, not a
% nested function: a nested function run from onCleanup could read this
% workspace after MATLAB has already cleared it.
closer = [];
clock = ProgressClock();
phase = "";
periods = {};
if ~isempty(opts.Pipeline)
    periods = {'ArtifactPeriods', @detected};   % asked by prepareICA only for a fit, and only while the detection comes before ICA
end
st = d.prepareICA('Refresh', opts.Refresh, 'ProgressFcn', @show, periods{:});

    function iv = detected()
        %detected  The periods the fit leaves out: the manual ones, and the
        %   automatic detection's taken through the pipeline (kept, or
        %   detected now and kept), its progress shown as the fit's first phase.
        report = @(done, total, msg) show(done, total, "ICA: artifact detection before the fit, " + string(msg), ...
            struct('phase', "detection", 'fraction', done / max(total, 1)));
        pipe = [];
        try
            pipe = opts.Pipeline();
        catch
        end
        if isempty(pipe)   % no pipeline: as prepareICA's own (artifactIntervals), kept nowhere
            iv = d.artifactIntervals(ProgressFcn=@(i, n, name) report(i - 1, n, string(name)));
            return
        end
        iv = pipe.artifactIntervalsFor(d, report);
    end

    function show(~, ~, msg, info)
        %show  One report of prepareICA: INFO.phase and the fraction within it.
        fitted = true;
        if ~isempty(make)
            dlg = make();
            make = [];
            closer = onCleanup(@() closeIfValid(dlg));   % closed when the work ends, whatever the outcome
        end
        if ~given; return; end
        if isempty(dlg) || ~isvalid(dlg)
            error('prepareICAInDialog:Canceled', ...
                'The ICA fit of %s was canceled: its progress dialog was closed.', d.Name);
        end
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
        if ~isvalid(dlg)
            error('prepareICAInDialog:Canceled', ...
                'The ICA fit of %s was canceled: its progress dialog was closed.', d.Name);
        end
        if dlg.CancelRequested
            error('prepareICAInDialog:Canceled', 'The ICA fit of %s was canceled.', d.Name);
        end
    end
end

function closeIfValid(dlg)
%closeIfValid  The dialog made here (DLG given as a function), closed if it is still open.
if ~isempty(dlg) && isvalid(dlg)
    close(dlg);
end
end
