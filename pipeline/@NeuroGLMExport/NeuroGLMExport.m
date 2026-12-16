classdef NeuroGLMExport
    % NeuroGLMExport  Hand this pipeline's trials to the neuroGLM toolbox, and fit its Poisson GLM.
    %   neuroGLM (Pillow lab, github.com/pillowlab/neuroGLM) is the reference
    %   implementation of Park, Meister, Huk & Pillow, Nat. Neurosci. 2014:
    %   a trial-based Poisson GLM whose spike rate is exp(sum of kernels
    %   convolved with task events + spike history). It stores the data as
    %   an "experiment" struct (buildGLM.initExperiment) with one element of
    %   expt.trial per trial, builds a design matrix from a "design
    %   specification" (buildGLM.initDesignSpec, addCovariate*) and leaves
    %   the regression to you.
    %
    %   This class packages the pipeline's data into that experiment struct
    %   and runs the common steps around it:
    %     experiment    whole-session spike times, event times, the periods
    %                   lines are on, per-trial values and continuous
    %                   signals, cut into trials over given spans
    %                                         -> expt (buildGLM's struct)
    %     designSpec    a default design: a kernel per event (raised
    %                   cosines), each of its own length, kernels on the
    %                   boxcar of a line's pulses, spike history, optional
    %                   coupling, raw continuous covariates, kernels split
    %                   by group              -> dspec
    %     fit           the design matrix, the binned response and a Poisson
    %                   GLM (glmfit, or matRegress + fminunc with a ridge
    %                   prior)                -> F (weights, kernels,
    %                   bits per spike, dm, y)
    %     predict       the model's rate on any trials, per trial
    %     split         the trials to fit and the trials to hold out: a block
    %                   of consecutive trials, never one overlapping a fitted
    %                   trial (splitTrials)
    %     lockedEvents  the pairs of events a fixed time apart on nearly every
    %                   trial: where their kernels overlap only the sum of the
    %                   two is determined (the paper: variable timing is what
    %                   tells task components apart)
    %   sessionDataNeuroGLM (analysis/) feeds experiment from a sessionData
    %   struct (EphysDatasetBrowser's B.Sessions).
    %
    %   neuroGLM is needed for everything here (hasNeuroGLM / requireNeuroGLM
    %   tell you whether it is on the path; it is not bundled). fit has two
    %   routes: glmfit (Statistics and Machine Learning Toolbox; maximum
    %   likelihood) and neuroGLM's own matRegress (glms.neglog.poisson
    %   minimized by fminunc of the Optimization Toolbox) with the paper's
    %   ridge prior and evidence optimization (hasMatRegress /
    %   requireMatRegress).
    %   As the other exporters, this class shares no code with FieldTripExport
    %   or ChronuxDataset.
    %
    %   Conventions
    %   -----------
    %   - Time inside a trial is in ms from the trial's start (neuroGLM's
    %     unitOfTime 'ms'), binned at BinMs (1 ms by default, as the paper).
    %     expt.binfun(t) = (t == 0) + ceil(t / binSize) is bin 1 at t = 0.
    %   - Every input time is a second on one clock, the signals' and
    %     spikes' continuous clock (sample k at (k-1)/Fs); the caller moves
    %     digital-event times there first (sessionData's eventsContinuous /
    %     toContinuous).
    %   - A trial's duration is rounded down to whole bins; the spikes and
    %     events at or after its end are left out; an event exactly at the
    %     start is at 0.
    %   - Continuous signals are resampled to the bin rate (1000 / BinMs Hz,
    %     resample of the Signal Processing Toolbox when the rates differ)
    %     and cut so that row k of a trial is the bin starting at
    %     (k-1) * BinMs; trials running off a signal are dropped. With a
    %     continuous signal each trial's start is snapped once to that bin
    %     grid, round(start * fsBin) / fsBin (fsBin = 1000 / BinMs Hz), so
    %     the spikes and events are binned from the same edge as the
    %     signal's rows (else they would sit up to half a bin apart); the
    %     snapped span is expt.trial(k).span. Without one the start is kept.
    %   - Variable labels are MATLAB field names (matlab.lang.makeValidName,
    %     made unique); the callers keep the original names in expt.param.
    %   - neuroGLM builds the design matrix one trial at a time: a kernel
    %     stops at its trial's end (an acausal one starts at its start), and
    %     the spike history starts empty in every trial, also when the
    %     trials tile the session.
    %
    %   See also sessionDataNeuroGLM, FieldTripExport, ChronuxDataset.

    methods (Static)
        function [expt, keep] = experiment(spans, opts)
            %experiment  A neuroGLM experiment struct: trials cut over spans from whole-session data.
            %   [expt, keep] = NeuroGLMExport.experiment(spans, Spikes=, Events=, Values=, Continuous=, ...)
            %   spans is [nTrials x 2] [start stop] s on the continuous
            %   clock. Each row becomes one element of expt.trial, with
            %   duration = floor((stop - start) * 1000 / BinMs) * BinMs ms.
            %   Options
            %     BinMs       bin size, ms (1)
            %     Spikes      struct: label -> column of spike times, s; each
            %                 a registered spike train (times in ms from the
            %                 trial's start, inside [0 duration))
            %     Events      struct: label -> column of event times, s; each
            %                 a registered timing variable (0 or more per
            %                 trial)
            %     Values      table with nTrials rows: each column a
            %                 registered value (a string column stays string)
            %     Intervals   struct: label -> [k x 2] [start stop] s, the
            %                 periods something is on (a digital line's
            %                 pulses); each a registered value holding, per
            %                 trial, the [m x 2] periods inside it, ms from
            %                 the trial's start, cut at the trial's edges
            %                 (designSpec's Boxcars). Rows with a NaN or a
            %                 stop not after its start are left out
            %     Continuous  struct: label -> struct(data=[N x d], fs=Hz),
            %                 row k at (k-1)/fs; each a registered continuous
            %                 variable of d dimensions, resampled to the bin
            %                 rate and cut per trial ([nBins x d])
            %     Id          expt.id ("" = neuroGLM's time@host)
            %     Param       struct stored in expt.param (anything useful)
            %     Describe    struct: label -> a longer description (else the
            %                 label)
            %   keep marks the rows of spans that became trials (a trial is
            %   dropped only when a continuous signal does not cover it, or
            %   its duration is shorter than one bin). expt.trial(k) also
            %   carries span (its [start stop] s on the continuous clock; the
            %   start snapped to the bin grid when Continuous is given).
            arguments
                spans (:,2) double
                opts.BinMs (1,1) double {mustBePositive} = 1
                opts.Spikes (1,1) struct = struct()
                opts.Events (1,1) struct = struct()
                opts.Values table = table()
                opts.Intervals (1,1) struct = struct()
                opts.Continuous (1,1) struct = struct()
                opts.Id (1,1) string = ""
                opts.Param = struct()
                opts.Describe (1,1) struct = struct()
            end
            NeuroGLMExport.requireNeuroGLM();
            n = size(spans, 1);
            if ~isempty(opts.Values) && height(opts.Values) ~= n
                error('NeuroGLMExport:BadValues', 'Values has %d rows but there are %d spans.', height(opts.Values), n);
            end
            binMs = opts.BinMs;
            if opts.Id == ""; id = []; else; id = char(opts.Id); end
            expt = buildGLM.initExperiment('ms', binMs, id, opts.Param);
            desc = @(lab) NeuroGLMExport.describe(opts.Describe, lab);

            spikeLabels = string(fieldnames(opts.Spikes)).';
            eventLabels = string(fieldnames(opts.Events)).';
            valueLabels = string(opts.Values.Properties.VariableNames);
            intervalLabels = string(fieldnames(opts.Intervals)).';
            contLabels  = string(fieldnames(opts.Continuous)).';
            labs = [spikeLabels eventLabels valueLabels intervalLabels contLabels];
            bad = labs(~arrayfun(@isvarname, labs));
            if ~isempty(bad)
                error('NeuroGLMExport:BadLabel', 'Not a valid variable name: %s (use matlab.lang.makeValidName).', strjoin(bad, ', '));
            end
            [~, first] = unique(labs, 'stable');
            if numel(first) ~= numel(labs)
                error('NeuroGLMExport:DuplicateLabel', 'A label is used twice across Spikes, Events, Values, Intervals and Continuous.');
            end
            for lab = spikeLabels; expt = buildGLM.registerSpikeTrain(expt, char(lab), desc(lab)); end
            for lab = eventLabels; expt = buildGLM.registerTiming(expt, char(lab), desc(lab)); end
            for lab = valueLabels; expt = buildGLM.registerValue(expt, char(lab), desc(lab)); end
            % the periods, as values (neuroGLM has no type for them): finite, each stop after its start
            periods = struct();
            for lab = intervalLabels
                iv = double(opts.Intervals.(lab));
                if isempty(iv); iv = zeros(0, 2); end
                if ~ismatrix(iv) || size(iv, 2) ~= 2
                    error('NeuroGLMExport:BadIntervals', 'Intervals.%s must be [k x 2] [start stop] s.', lab);
                end
                periods.(lab) = iv(all(isfinite(iv), 2) & iv(:, 2) > iv(:, 1), :);
                expt = buildGLM.registerValue(expt, char(lab), desc(lab));
            end

            % continuous signals, resampled to the bin rate once
            fsBin = 1000 / binMs;
            cont = struct();
            for lab = contLabels
                c = opts.Continuous.(lab);
                if ~isstruct(c) || ~isfield(c, 'data') || ~isfield(c, 'fs')
                    error('NeuroGLMExport:BadContinuous', 'Continuous.%s must be a struct with fields data and fs.', lab);
                end
                x = double(c.data);
                if isvector(x); x = x(:); end
                fs = double(c.fs);
                if abs(fs - fsBin) > 1e-9 * fsBin
                    [p, q] = rat(fsBin / fs, 1e-9);
                    x = resample(x, p, q);
                end
                cont.(lab) = x;
                expt = buildGLM.registerContinuous(expt, char(lab), desc(lab), size(x, 2));
            end

            % the trials: with a continuous signal each start is snapped to the bin grid
            % (round(t0 * fsBin) / fsBin) once, here, because the signal's rows are bins on that
            % grid and the spikes and events must be binned from the same edge (otherwise up to
            % half a bin apart); the duration is the span's, in whole bins, wherever the start goes
            t0s = spans(:, 1);
            if ~isempty(contLabels); t0s = round(t0s * fsBin) / fsBin; end
            nBinsAll = floor((spans(:, 2) - spans(:, 1)) * 1000 / binMs + 1e-9);
            tEnds = t0s + nBinsAll * binMs / 1000;            % s, exclusive
            % spike trains and events are sorted once; each trial's rows are found by binary
            % search (discretize), not by testing every time against every trial
            timed = struct();
            for lab = spikeLabels; timed.(lab) = NeuroGLMExport.windowRows(opts.Spikes.(lab), t0s, tEnds); end
            for lab = eventLabels; timed.(lab) = NeuroGLMExport.windowRows(opts.Events.(lab), t0s, tEnds); end
            keep = true(n, 1);
            trials = cell(n, 1);
            for k = 1:n
                t0 = t0s(k); tEnd = tEnds(k);
                nBins = nBinsAll(k);
                if ~(nBins >= 1); keep(k) = false; continue; end
                dur = nBins * binMs;                      % ms
                tr = buildGLM.newTrial(expt, dur);
                tr = rmfield(tr, 'expt');
                tr.span = [t0 tEnd];
                % neuroGLM bins a time by ceil(t / binSize): a time on a bin
                % edge (the trial's own event at -pre, a spike on the sample
                % grid) would fall in either neighbor with floating-point
                % noise, so times are rounded to 1 ns and nudged by 1 ns into
                % the bin that starts there, as binCounts bins them. The rows
                % found are a superset (1 us margin); this keeps [0, dur).
                for lab = [spikeLabels eventLabels]
                    w = timed.(lab);
                    rel = round((w.times(w.first(k):w.last(k)) - t0) * 1e9);   % ns from the start, sorted
                    rel = rel(rel >= 0 & rel < round(dur * 1e6));
                    tr.(lab) = rel / 1e6 + 1e-6;
                end
                for lab = valueLabels
                    v = opts.Values.(lab)(k, :);
                    if iscell(v) && isscalar(v); v = v{1}; end
                    tr.(lab) = v;
                end
                % the periods that reach into the trial, cut at its edges; rounded and nudged as
                % the times above, so a period starts in the bin of its onset event
                for lab = intervalLabels
                    iv = periods.(lab);
                    iv = iv(iv(:, 1) < tEnd & iv(:, 2) > t0, :);
                    rel = min(max(round((iv - t0) * 1e9), 0), round(dur * 1e6));
                    rel = rel(rel(:, 2) > rel(:, 1), :);
                    tr.(lab) = rel / 1e6 + 1e-6;
                end
                for lab = contLabels
                    x = cont.(lab);
                    r0 = round(t0 * fsBin) + 1;
                    rows = r0:(r0 + nBins - 1);
                    if r0 < 1 || rows(end) > size(x, 1)
                        keep(k) = false;
                        break
                    end
                    tr.(lab) = x(rows, :);
                end
                if keep(k); trials{k} = tr; end
            end
            trials = trials(keep);
            if isempty(trials)
                error('NeuroGLMExport:NoTrials', 'No span became a trial (all shorter than one bin, or off the continuous signals).');
            end
            % addTrial's checks, then the struct array in one go (addTrial grows it one by one)
            for k = 1:numel(trials)
                NeuroGLMExport.checkTrial(expt, trials{k}, k);
            end
            expt.trial = [trials{:}].';
        end

        function dspec = designSpec(expt, opts)
            %designSpec  A default neuroGLM design specification for one spike train.
            %   dspec = NeuroGLMExport.designSpec(expt, Response=, Events=, ...)
            %   Options
            %     Response     the spike train to model: its label, or its
            %                  index among the registered spike trains (1)
            %     Events       the timing variables given a kernel (all)
            %     Boxcars      the interval variables (experiment's
            %                  Intervals) given a kernel on their boxcar: 1
            %                  in the bins the period covers, 0 elsewhere,
            %                  convolved with the kernel, as the paper's
            %                  motion stimulus (none). The kernel is the
            %                  change in log rate a bin of the period adds,
            %                  over the time since that bin
            %     KernelMs     a kernel's length after its event, ms (500)
            %     KernelMsOf   struct: the kernels with a length of their
            %                  own, ms, by event or boxcar label, e.g.
            %                  struct('Stim_box', 800, 'Trial_on', 2000);
            %                  the others have KernelMs (the paper's run
            %                  from 0.5 to 4 s by event)
            %     NBases       raised cosines per kernel of KernelMs (8). A
            %                  kernel of another span keeps their width:
            %                  round(NBases * span / KernelMs) of them
            %     Shape        the basis functions: "raised cosine"
            %                  (default) | "boxcar"
            %     Acausal      timing variables whose kernel also precedes
            %                  the event: it spans [-AcausalMs, KernelMs]
            %                  (none); e.g. a response the animal makes
            %     AcausalMs    an acausal kernel's reach before the event, ms
            %                  (KernelMs); its raised cosines keep their width
            %     AcausalMsOf  struct: the events whose kernel reaches its own
            %                  time before them, ms, by label, e.g.
            %                  struct('response_time', 2500); such an event
            %                  is acausal whether or not Acausal names it
            %     GroupBy      a value variable: the events in GroupEvents
            %                  get one kernel per distinct value, included
            %                  only on the trials with that value (""); e.g.
            %                  "group" for the browser's trial groups, as
            %                  the paper's coherence-dependent kernels. A
            %                  value of "" gets no kernel. Several variables
            %                  split different events
            %     GroupEvents  the events split by GroupBy (Events); with
            %                  several GroupBy, a cell of them, one per
            %                  variable. An event takes one split. A name
            %                  of Boxcars splits that boxcar's kernel (the
            %                  paper's coherence-dependent kernels)
            %     History      a spike-history filter on the response (true)
            %     HistoryMs    its reach, ms (200): the filter covers the lags
            %                  from one bin to HistoryMs after a spike, at any
            %                  bin size (the paper's spans 265 ms)
            %     HistoryBases raised cosines, log-stretched (10): neuroGLM's
            %                  makeNonlinearRaisedCos laid out on the bins,
            %                  the first peak one bin after the spike, the
            %                  last one back at zero at HistoryMs. Fewer are
            %                  used, with the warning
            %                  NeuroGLMExport:HistoryBases, when the lags
            %                  (HistoryMs / BinMs) cannot tell that many apart
            %     Coupling     a coupling filter from every other spike train
            %                  (false), with the history basis
            %     Continuous   the continuous variables as instantaneous
            %                  covariates (all registered)
            %   The design is dspec.covar; dspec.response holds the label
            %   fit regresses on, dspec.groupBy the variables and
            %   dspec.groupLevels their values, a cell with one per variable.
            %   Kernels: covariate label = the event or boxcar label; grouped
            %   kernels "<event>__<value>"; history "hist"; coupling
            %   "coupling_<label>".
            %   dspec.covariates is a table with a row per covariate: label,
            %   source (the experiment's variable it is built on), kind
            %   ("event" | "boxcar" | "history" | "coupling" |
            %   "continuous"), by and level (the GroupBy variable and its
            %   value; "" without).
            %   Errors: NeuroGLMExport:NoSpikeTrain, :BadResponse, :BadEvent
            %   (also a name of KernelMsOf or AcausalMsOf that is no
            %   variable of the experiment), :BadBoxcar, :BadKernelMs,
            %   :BadContinuous, :BadGroupBy, :BadGroupEvents, :BadHistory
            %   (HistoryMs shorter than two bins, or fewer than two
            %   HistoryBases), :EmptyDesign.
            arguments
                expt (1,1) struct
                opts.Response = 1
                opts.Events string = string.empty
                opts.Boxcars string = string.empty
                opts.KernelMs (1,1) double {mustBePositive} = 500
                opts.KernelMsOf (1,1) struct = struct()
                opts.NBases (1,1) double {mustBeInteger, mustBePositive} = 8
                opts.Shape (1,1) string {mustBeMember(opts.Shape, ["raised cosine" "boxcar"])} = "raised cosine"
                opts.Acausal string = string.empty
                opts.AcausalMs double = []
                opts.AcausalMsOf (1,1) struct = struct()
                opts.GroupBy string = string.empty
                opts.GroupEvents = string.empty
                opts.History (1,1) logical = true
                opts.HistoryMs (1,1) double {mustBePositive} = 200
                opts.HistoryBases (1,1) double {mustBeInteger, mustBePositive} = 10
                opts.Coupling (1,1) logical = false
                opts.Continuous string = string.empty
            end
            NeuroGLMExport.requireNeuroGLM();
            types = expt.type;
            labels = string(fieldnames(types)).';
            kind = @(t) labels(cellfun(@(l) strcmp(types.(l), t), cellstr(labels)));
            spikeLabels = kind('spike train');
            eventLabels = kind('timing');
            valueLabels = kind('value');
            contLabels  = kind('continuous');
            if isempty(spikeLabels)
                error('NeuroGLMExport:NoSpikeTrain', 'The experiment has no spike train to model.');
            end
            resp = opts.Response;
            if isnumeric(resp)
                if resp < 1 || resp > numel(spikeLabels)
                    error('NeuroGLMExport:BadResponse', 'Response %d: the experiment has %d spike train(s).', resp, numel(spikeLabels));
                end
                resp = spikeLabels(resp);
            end
            resp = string(resp);
            if ~ismember(resp, spikeLabels)
                error('NeuroGLMExport:BadResponse', '"%s" is not a registered spike train (%s).', resp, strjoin(spikeLabels, ', '));
            end
            events = opts.Events;
            if isempty(events); events = eventLabels; end
            groupBy = reshape(opts.GroupBy(opts.GroupBy ~= ""), 1, []);
            groupEvents = opts.GroupEvents;
            if ~iscell(groupEvents); groupEvents = {groupEvents}; end
            groupEvents = cellfun(@(g) reshape(string(g), 1, []), groupEvents, 'UniformOutput', false);
            boxcars = reshape(opts.Boxcars, 1, []);
            missing = setdiff(boxcars, valueLabels);
            if ~isempty(missing)
                error('NeuroGLMExport:BadBoxcar', 'Not a registered interval variable (experiment''s Intervals): %s.', strjoin(missing, ', '));
            end
            for lab = boxcars
                if ~all(arrayfun(@(tr) isnumeric(tr.(lab)) && size(tr.(lab), 2) == 2, expt.trial))
                    error('NeuroGLMExport:BadBoxcar', '%s does not hold [m x 2] periods in every trial (experiment''s Intervals).', lab);
                end
            end
            ownPre = string(fieldnames(opts.AcausalMsOf)).';
            missing = setdiff([events opts.Acausal ownPre], eventLabels);
            if ~isempty(missing)
                error('NeuroGLMExport:BadEvent', 'Not a registered timing variable: %s.', strjoin(missing, ', '));
            end
            missing = setdiff([groupEvents{:}], [eventLabels boxcars]);
            if ~isempty(missing)
                error('NeuroGLMExport:BadEvent', 'Not a registered timing variable, nor one of Boxcars: %s.', strjoin(missing, ', '));
            end
            missing = setdiff(string(fieldnames(opts.KernelMsOf)).', [eventLabels valueLabels]);
            if ~isempty(missing)
                error('NeuroGLMExport:BadEvent', 'KernelMsOf names no variable of the experiment: %s.', strjoin(missing, ', '));
            end
            own = [struct2cell(opts.KernelMsOf); struct2cell(opts.AcausalMsOf)];
            if ~all(cellfun(@(v) isnumeric(v) && isscalar(v) && isfinite(v) && v > 0, own))
                error('NeuroGLMExport:BadKernelMs', 'KernelMsOf and AcausalMsOf hold one length each, ms, above 0.');
            end
            conts = opts.Continuous;
            if isempty(conts); conts = contLabels; end
            missing = setdiff(conts, contLabels);
            if ~isempty(missing)
                error('NeuroGLMExport:BadContinuous', 'Not a registered continuous variable: %s.', strjoin(missing, ', '));
            end
            if numel(groupBy) > 1 && numel(groupEvents) ~= numel(groupBy)
                error('NeuroGLMExport:BadGroupEvents', 'Several GroupBy need GroupEvents as a cell, one element per variable.');
            end
            levels = cell(1, numel(groupBy));
            for i = 1:numel(groupBy)
                by = groupBy(i);
                if ~isfield(types, by) || ~strcmp(types.(by), 'value')
                    error('NeuroGLMExport:BadGroupBy', '"%s" is not a registered value variable.', by);
                end
                if isempty(groupEvents{i}); groupEvents{i} = events; end
                vals = arrayfun(@(tr) tr.(by), expt.trial, 'UniformOutput', false);
                if all(cellfun(@(v) isnumeric(v) || islogical(v), vals))
                    levels{i} = unique(cell2mat(vals(:)));
                else
                    levels{i} = setdiff(unique(string(vals)), "");
                end
            end
            if ~isempty(groupBy)
                split = [groupEvents{1:numel(groupBy)}];
                [u, ~, ic] = unique(split);
                twice = u(accumarray(ic(:), 1) > 1);
                if ~isempty(twice)
                    error('NeuroGLMExport:BadGroupEvents', 'An event takes one split, but %s is in two (GroupBy %s).', ...
                        strjoin(twice, ', '), strjoin(groupBy, ', '));
                end
            end

            dspec = buildGLM.initDesignSpec(expt);
            binfun = expt.binfun;
            preMs = opts.AcausalMs;
            if isempty(preMs); preMs = opts.KernelMs; end
            rows = strings(0, 5);      % dspec.covariates: label, source, kind, by, level
            for lab = [events boxcars]
                % the kernel's span: its own length or KernelMs after the event and, for an acausal
                % event, its own reach or AcausalMs before it; NBases raised cosines per KernelMs
                isBox = ismember(lab, boxcars);
                postMs = NeuroGLMExport.fieldOr(opts.KernelMsOf, lab, opts.KernelMs);
                beforeMs = 0;
                if ~isBox && (ismember(lab, opts.Acausal) || ismember(lab, ownPre))
                    beforeMs = NeuroGLMExport.fieldOr(opts.AcausalMsOf, lab, preMs);
                end
                spanMs = beforeMs + postMs;
                bs = basisFactory.makeSmoothTemporalBasis(char(opts.Shape), spanMs, max(1, round(opts.NBases * spanMs / opts.KernelMs)), binfun);
                offset = 0;
                if beforeMs > 0; offset = -binfun(beforeMs); end
                covKind = "event";
                if isBox; covKind = "boxcar"; end
                iBy = find(cellfun(@(g) ismember(lab, g), groupEvents(1:numel(groupBy))), 1);
                if ~isempty(iBy)
                    by = groupBy(iBy);
                    for L = reshape(levels{iBy}, 1, [])
                        if isnumeric(L) || islogical(L)
                            cond = @(tr) isequal(double(tr.(by)), double(L));
                            tag = regexprep(num2str(L), '[^\w]', '_');
                        else
                            cond = @(tr) string(tr.(by)) == L;
                            tag = matlab.lang.makeValidName(char(L));
                        end
                        covLabel = char(lab + "__" + tag);
                        dspec = NeuroGLMExport.addKernel(dspec, covLabel, lab, ...
                            sprintf('%s (%s = %s)', expt.desc.(lab), by, string(L)), bs, offset, cond, isBox);
                        rows(end + 1, :) = [string(covLabel), lab, covKind, by, string(L)]; %#ok<AGROW>
                    end
                else
                    dspec = NeuroGLMExport.addKernel(dspec, char(lab), lab, expt.desc.(lab), bs, offset, [], isBox);
                    rows(end + 1, :) = [lab, lab, covKind, "", ""]; %#ok<AGROW>
                end
            end
            if opts.History || opts.Coupling
                hb = NeuroGLMExport.historyBasis(opts.HistoryBases, expt.binSize, opts.HistoryMs);
            end
            if opts.History
                dspec = buildGLM.addCovariateSpiketrain(dspec, 'hist', char(resp), 'Spike history', hb);
                rows(end + 1, :) = ["hist", resp, "history", "", ""];
            end
            if opts.Coupling
                for lab = setdiff(spikeLabels, resp, 'stable')
                    dspec = buildGLM.addCovariateSpiketrain(dspec, char("coupling_" + lab), char(lab), ...
                        char("Coupling from " + lab), hb);
                    rows(end + 1, :) = ["coupling_" + lab, lab, "coupling", "", ""]; %#ok<AGROW>
                end
            end
            for lab = conts
                dspec = buildGLM.addCovariateRaw(dspec, char(lab), expt.desc.(lab));
                rows(end + 1, :) = [lab, lab, "continuous", "", ""]; %#ok<AGROW>
            end
            if ~isfield(dspec, 'covar') || isempty(fieldnames(dspec.covar))
                error('NeuroGLMExport:EmptyDesign', 'The design has no covariate: give Events, Boxcars, History, Coupling or Continuous.');
            end
            dspec.response = resp;
            dspec.groupBy = groupBy;
            dspec.groupLevels = levels;
            dspec.covariates = array2table(rows, 'VariableNames', {'label', 'source', 'kind', 'by', 'level'});
            dspec.options = opts;
        end

        function F = fit(dspec, opts)
            %fit  Compile the design matrix and fit the Poisson GLM.
            %   F = NeuroGLMExport.fit(dspec, Trials=, Response=, Method=, Ridge=)
            %   Trials: the elements of expt.trial to fit on (all). Response:
            %   the spike train (dspec.response). Constant columns are removed
            %   first (buildGLM.removeConstantCols); the constant term is
            %   fitted apart from the design matrix.
            %   Method
            %     "glmfit"      maximum likelihood by glmfit (Statistics and
            %                   Machine Learning Toolbox; the default): no
            %                   prior, standard errors from glmfit's stats
            %     "matRegress"  neuroGLM's own route, the paper's: the Poisson
            %                   negative log-likelihood glms.neglog.poisson
            %                   (matRegress, on the path with
            %                   addpath(<neuroGLM>/matRegress)) with its
            %                   gradient and Hessian, minimized by fminunc
            %                   (Optimization Toolbox, trust-region) under a
            %                   ridge prior on every weight but the bias;
            %                   standard errors from the Hessian at the
            %                   optimum (the Laplace approximation)
            %   Ridge (matRegress only): the prior precision lambda, i.e. the
            %   penalty lambda/2 * ||w||^2 added to the negative
            %   log-likelihood (0 = maximum likelihood; 1 by default), or
            %   "evidence": lambda picked on RidgeGrid (logspace(-2, 4, 13))
            %   by the largest Laplace approximation of the log marginal
            %   likelihood, the paper's evidence optimization. F.ridge is the
            %   value used, F.evidence the grid's log evidence (NaN when
            %   the Hessian was not positive definite). A value at either
            %   end of RidgeGrid means the largest evidence may lie
            %   beyond the grid.
            %   F fields
            %     expt, dspec, trials, response, binMs, method, ridge, ridgeGrid, evidence
            %     converged   false when the optimizer stopped short: glmfit
            %                 at its iteration limit (its warning is not
            %                 shown), fminunc with an exit flag of 0 or less
            %     dm, y       the design matrix struct (dm.X sparse, dm.constCols)
            %                 and the binned response (counts per bin, sparse)
            %     bias        the constant term (log spikes per bin at rest)
            %     w, se       the weights on the basis functions and their
            %                 standard errors
            %     kernels     buildGLM.combineWeights: kernels.<covariate>.tr
            %                 (ms from the event) and .data (the log-rate
            %                 change, the gain is exp(data))
            %     kernelSE    the same shape: the standard error of each
            %                 kernel itself, sqrt(diag(B * C * B')) for its
            %                 basis B and its weights' covariance C
            %                 (stats.covb), covariances between the weights
            %                 included; with a ridge prior, the posterior
            %                 standard deviation of the Laplace
            %                 approximation. NaN at the lags of a basis
            %                 function that was left out as a constant
            %                 column (its event never came up), where the
            %                 data say nothing
            %     rate        the fitted rate per bin, spikes per s
            %     deviance    2 (saturated log-likelihood - logLik)
            %     stats       glmfit's stats, or hessian / covb (the
            %                 weights' covariance, bias first) from matRegress
            %     logLik, logLikNull   Poisson log-likelihood of the fit and
            %                 of a constant rate (the mean rate of these
            %                 trials)
            %     bitsPerSpike   (logLik - logLikNull) / nSpikes / log(2),
            %                 the paper's single-trial prediction measure
            %     nSpikes, nBins
            arguments
                dspec (1,1) struct
                opts.Trials double = []
                opts.Response (1,1) string = ""
                opts.Method (1,1) string {mustBeMember(opts.Method, ["glmfit" "matRegress"])} = "glmfit"
                opts.Ridge = 1
                opts.RidgeGrid (1,:) double {mustBePositive} = logspace(-2, 4, 13)
            end
            NeuroGLMExport.requireNeuroGLM();
            expt = dspec.expt;
            trials = opts.Trials;
            if isempty(trials); trials = 1:numel(expt.trial); end
            resp = opts.Response;
            if resp == ""
                if ~isfield(dspec, 'response')
                    error('NeuroGLMExport:NoResponse', 'Give Response= (the design spec has none).');
                end
                resp = dspec.response;
            end
            dm = buildGLM.compileSparseDesignMatrix(dspec, trials);
            y = buildGLM.getBinnedSpikeTrain(expt, char(resp), dm.trialIndices);
            dm = buildGLM.removeConstantCols(dm);
            if ~isfield(dm.dspec.covar, 'basis')       % combineWeights reads covar.basis; a design of raw covariates has none
                [dm.dspec.covar.basis] = deal([]);
            end
            X = full(dm.X);
            yf = full(y);
            F = struct();
            F.expt = expt;
            F.dspec = dspec;
            F.trials = dm.trialIndices;
            F.response = resp;
            F.binMs = expt.binSize;
            F.method = opts.Method;
            F.ridge = 0;
            F.ridgeGrid = [];
            F.evidence = [];
            F.converged = true;
            F.dm = dm;
            F.y = y;
            switch opts.Method
                case "glmfit"
                    ws = warning('off', 'stats:glmfit:IterationLimit');
                    cleanup = onCleanup(@() warning(ws)); %#ok<NASGU>
                    lastwarn('', '');
                    [b, ~, stats] = glmfit(X, yf, 'poisson');
                    [~, lastId] = lastwarn;     % set whether or not the warning is shown
                    clear cleanup
                    F.converged = ~strcmp(lastId, 'stats:glmfit:IterationLimit');
                    F.bias = b(1);
                    F.w = b(2:end);
                    F.se = stats.se(2:end);
                    F.stats = stats;
                case "matRegress"
                    NeuroGLMExport.requireMatRegress();
                    ridge = opts.Ridge;
                    if isstring(ridge) || ischar(ridge)
                        if string(ridge) ~= "evidence"
                            error('NeuroGLMExport:BadRidge', 'Ridge is a number >= 0 or "evidence".');
                        end
                        grid = sort(opts.RidgeGrid);
                    else
                        if ~isscalar(ridge) || ~isnumeric(ridge) || ridge < 0
                            error('NeuroGLMExport:BadRidge', 'Ridge is a number >= 0 or "evidence".');
                        end
                        grid = double(ridge);
                    end
                    [b, se, H, ev, F.converged] = NeuroGLMExport.fitRidge(X, yf, grid);
                    F.bias = b(1);
                    F.w = b(2:end);
                    F.se = se(2:end);
                    [~, best] = max(ev);
                    if isempty(best) || isnan(ev(best)); best = numel(grid); end
                    F.ridge = grid(best);
                    F.ridgeGrid = grid;
                    F.evidence = ev;
                    F.stats = struct('hessian', H, 'covb', inv(H));
            end
            F.kernels = buildGLM.combineWeights(dm, F.w);
            F.kernelSE = NeuroGLMExport.kernelSE(dm, F.kernels, F.stats.covb(2:end, 2:end));
            eta = F.bias + X * F.w;
            lambda = exp(eta);                                    % spikes per bin
            F.rate = lambda * 1000 / F.binMs;
            F.nBins = numel(yf);
            F.nSpikes = sum(yf);
            F.logLik = sum(yf .* eta - lambda - gammaln(yf + 1));   % y*log(lambda) through eta: no 0*(-Inf)
            mu = mean(yf);
            F.logLikNull = sum(yf) * log(max(mu, realmin)) - numel(yf) * mu - sum(gammaln(yf + 1));   % no 0 * log(0) when the fold has no spike
            pos = yf > 0;
            logLikSat = sum(yf(pos) .* log(yf(pos)) - yf(pos) - gammaln(yf(pos) + 1));
            F.deviance = 2 * (logLikSat - F.logLik);
            F.bitsPerSpike = (F.logLik - F.logLikNull) / max(F.nSpikes, 1) / log(2);
        end

        function P = predict(F, trials)
            %predict  The fitted model's rate on trials, one cell per trial.
            %   P = NeuroGLMExport.predict(F, trials) (default F.trials)
            %     P.trials   the trial indices
            %     P.t{k}     bin starts, ms from the trial's start
            %     P.rate{k}  the model's rate, spikes per s, per bin
            %     P.counts{k}   the response's spike counts per bin
            %     P.logLik, P.logLikNull, P.bitsPerSpike   as fit, over these
            %                trials. The constant rate of logLikNull is the
            %                mean rate of these trials themselves, not of
            %                the trials fitted: the constant-rate model is
            %                given the rate of the trials it is tested on,
            %                the GLM is not, so held-out bits per spike lean
            %                low when the rate drifts between the two
            %   Held-out trials (not in F.trials) give the cross-validated
            %   prediction. With a spike-history or coupling filter the rate
            %   of a bin is the model's given the spikes observed before
            %   it (one step ahead), not a simulation from the events alone.
            arguments
                F (1,1) struct
                trials double = []
            end
            if isempty(trials); trials = F.trials; end
            expt = F.expt;
            dm = buildGLM.compileSparseDesignMatrix(F.dspec, trials);
            X = full(dm.X(:, ~F.dm.constCols));
            y = full(buildGLM.getBinnedSpikeTrain(expt, char(F.response), dm.trialIndices));
            eta = F.bias + X * F.w;
            lambda = exp(eta);
            n = arrayfun(@(k) expt.binfun(expt.trial(k).duration), dm.trialIndices);
            edges = [0 cumsum(n)];
            P = struct();
            P.trials = dm.trialIndices;
            P.t = cell(1, numel(n)); P.rate = P.t; P.counts = P.t;
            for k = 1:numel(n)
                idx = edges(k) + 1:edges(k + 1);
                P.t{k} = (0:n(k) - 1) * F.binMs;
                P.rate{k} = lambda(idx).' * 1000 / F.binMs;
                P.counts{k} = y(idx).';
            end
            P.logLik = sum(y .* eta - lambda - gammaln(y + 1));
            mu = mean(y);
            P.logLikNull = sum(y) * log(max(mu, realmin)) - numel(y) * mu - sum(gammaln(y + 1));   % no 0 * log(0) when the fold has no spike
            P.bitsPerSpike = (P.logLik - P.logLikNull) / max(sum(y), 1) / log(2);
        end

        function [train, test] = split(expt, opts)
            %split  The trials to fit and the trials to test on: a block of consecutive trials held out.
            %   [TRAIN, TEST] = NeuroGLMExport.split(expt, TestFraction=0.2)
            %   returns the indices into expt.trial of the trials to fit
            %   and of those to predict (fit's Trials, predict's trials),
            %   by splitTrials on the trials' spans: the held-out trials
            %   are the last block of the session holding about TestFraction
            %   of them, not trials picked from all over it, because trials
            %   next to each other share drift and spike history, and
            %   trials whose spans overlap are never split between the
            %   two (Blocked=false picks groups at random instead, with Seed).
            %   TestFraction 0 holds nothing out: TEST is TRAIN. So it is
            %   for a single trial, or trials that all overlap, with the
            %   warning NeuroGLMExport:NoHoldOut.
            arguments
                expt (1,1) struct
                opts.TestFraction (1,1) double {mustBeNonnegative, mustBeLessThan(opts.TestFraction, 1)} = 0.2
                opts.Blocked (1,1) logical = true
                opts.Seed (1,1) double = 0
            end
            n = numel(expt.trial);
            train = 1:n;
            test = train;
            if opts.TestFraction == 0; return; end
            try
                S = splitTrials(reshape([expt.trial.span], 2, []).', TestFraction=opts.TestFraction, ...
                    Blocked=opts.Blocked, Seed=opts.Seed);
            catch ME
                if ~strcmp(ME.identifier, 'splitTrials:OneGroup'); rethrow(ME); end
                warning('NeuroGLMExport:NoHoldOut', 'Nothing to hold out (%s): the model is tested on the trials it was fitted on.', ...
                    strtrim(ME.message));
                return
            end
            train = reshape(find(S.fold == 1), 1, []);
            test = reshape(find(S.fold == 2), 1, []);
        end

        function T = lockedEvents(expt, opts)
            %lockedEvents  The pairs of events a fixed time apart, whose kernels cannot be told apart where they overlap.
            %   T = NeuroGLMExport.lockedEvents(expt, Events=, Trials=, WithinMs=, ToleranceMs=, MinFraction=)
            %   The model tells two kernels apart only through trials on
            %   which the time between their events differs (the paper:
            %   "if the interval between the onset of the choice targets and
            %   the saccade were constant, we could not differentiate spikes
            %   time-locked to the targets from those time-locked to the
            %   saccade"; neuroGLM's documentation: of two perfectly
            %   correlated timings, include one). A line's onset and offset
            %   are such a pair when its pulse has one length. Where the
            %   kernels of a locked pair overlap, only their sum is
            %   determined: the prediction is unharmed, the split between
            %   the two is the prior's.
            %   Each event is paired with the nearest event of the other
            %   variable in its trial. A pair is locked when at least
            %   MinFraction of the events of each variable have their
            %   partner at the pair's median lag, give or take ToleranceMs,
            %   and that lag is shorter than WithinMs.
            %   Options
            %     Events       the timing variables compared (all)
            %     Trials       the trials looked at (all); the trials fitted
            %     WithinMs     the longest lag reported, ms (1000): the reach
            %                  of the kernels, beyond which they do not overlap
            %     ToleranceMs  how far from the median lag still counts (one bin)
            %     MinFraction  of each variable's events (0.95)
            %   T is a table with a row per locked pair: first, second (the
            %   variables, second following first), lagMs (the median),
            %   fractionFirst, fractionSecond (of each one's events with its
            %   partner at that lag), nFirst, nSecond (their events).
            arguments
                expt (1,1) struct
                opts.Events string = string.empty
                opts.Trials double = []
                opts.WithinMs (1,1) double {mustBePositive} = 1000
                opts.ToleranceMs double = []
                opts.MinFraction (1,1) double {mustBePositive, mustBeLessThanOrEqual(opts.MinFraction, 1)} = 0.95
            end
            labels = string(fieldnames(expt.type)).';
            timing = labels(cellfun(@(l) strcmp(expt.type.(l), 'timing'), cellstr(labels)));
            events = reshape(opts.Events, 1, []);
            if isempty(events); events = timing; end
            missing = setdiff(events, timing);
            if ~isempty(missing)
                error('NeuroGLMExport:BadEvent', 'Not a registered timing variable: %s.', strjoin(missing, ', '));
            end
            trials = reshape(opts.Trials, 1, []);
            if isempty(trials); trials = 1:numel(expt.trial); end
            tol = opts.ToleranceMs;
            if isempty(tol); tol = expt.binSize; end
            first = strings(0, 1); second = strings(0, 1);
            lagMs = zeros(0, 1); fractionFirst = zeros(0, 1); fractionSecond = zeros(0, 1);
            nFirst = zeros(0, 1); nSecond = zeros(0, 1);
            for i = 1:numel(events) - 1
                for j = i + 1:numel(events)
                    % lags second - first, once from each side: every event with the nearest one of the other variable
                    fromA = cell(numel(trials), 1); fromB = fromA;
                    nA = 0; nB = 0;
                    for k = 1:numel(trials)
                        tr = expt.trial(trials(k));
                        ta = reshape(tr.(events(i)), [], 1);
                        tb = reshape(tr.(events(j)), [], 1);
                        nA = nA + numel(ta); nB = nB + numel(tb);
                        if isempty(ta) || isempty(tb); continue; end
                        D = tb.' - ta;                               % [nA x nB]: row a, column b
                        [~, ib] = min(abs(D), [], 2);                % each a's nearest b
                        fromA{k} = reshape(D(sub2ind(size(D), (1:numel(ta)).', ib)), [], 1);
                        [~, ia] = min(abs(D), [], 1);                % each b's nearest a
                        fromB{k} = reshape(D(sub2ind(size(D), ia(:), (1:numel(tb)).')), [], 1);
                    end
                    fromA = vertcat(fromA{:}); fromB = vertcat(fromB{:});
                    if isempty(fromA); continue; end
                    lag = median([fromA; fromB]);
                    fA = nnz(abs(fromA - lag) <= tol) / nA;
                    fB = nnz(abs(fromB - lag) <= tol) / nB;
                    if fA < opts.MinFraction || fB < opts.MinFraction || abs(lag) >= opts.WithinMs; continue; end
                    if lag >= 0
                        first(end + 1, 1) = events(i); second(end + 1, 1) = events(j); %#ok<AGROW>
                        fractionFirst(end + 1, 1) = fA; fractionSecond(end + 1, 1) = fB; %#ok<AGROW>
                        nFirst(end + 1, 1) = nA; nSecond(end + 1, 1) = nB; %#ok<AGROW>
                    else
                        first(end + 1, 1) = events(j); second(end + 1, 1) = events(i); %#ok<AGROW>
                        fractionFirst(end + 1, 1) = fB; fractionSecond(end + 1, 1) = fA; %#ok<AGROW>
                        nFirst(end + 1, 1) = nB; nSecond(end + 1, 1) = nA; %#ok<AGROW>
                    end
                    lagMs(end + 1, 1) = abs(lag); %#ok<AGROW>
                end
            end
            T = table(first, second, lagMs, fractionFirst, fractionSecond, nFirst, nSecond);
        end

        function fits = fitUnits(expt, units, opts)
            %fitUnits  Fit and test one design per unit, on process workers or here; progress and cancel on the way.
            %   fits = NeuroGLMExport.fitUnits(expt, units, Design=, Trials=, Test=, Method=, Ridge=, Workers=, ...)
            %   units: a table with a row per unit to fit, its spike train's
            %   label in the column variable (sessionDataNeuroGLM's
            %   info.units). fits has one element per row, in that order:
            %   unit (the row), dspec, F (fit), P (predict on Test).
            %   Options
            %     Design       designSpec's options, a name-value cell ({})
            %     Trials       the trials fitted (all)
            %     Test         the trials predicted (Trials)
            %     Method, Ridge   as fit
            %     Workers      process workers fitting at once, as fitWorkers
            %                  allows (0: one unit after the other, here)
            %     ProgressFcn  ProgressFcn(fraction, message) at the start
            %                  and after each unit ([] = none)
            %     LogFcn       LogFcn(message), a unit's line as it finishes
            %                  ([] = none)
            %     CheckFcn     called between units and, with workers, four
            %                  times a second; its error stops the workers
            %                  and is raised here ([] = none)
            arguments
                expt (1,1) struct
                units table
                opts.Design cell = {}
                opts.Trials double = []
                opts.Test double = []
                opts.Method (1,1) string = "glmfit"
                opts.Ridge = 1
                opts.Workers (1,1) double {mustBeInteger, mustBeNonnegative} = 0
                opts.ProgressFcn = []
                opts.LogFcn = []
                opts.CheckFcn = []
            end
            trials = opts.Trials;
            if isempty(trials); trials = 1:numel(expt.trial); end
            nU = height(units);
            parts = cell(1, nU);
            nWorkers = 0;
            if nU > 1
                nWorkers = NeuroGLMExport.fitWorkers(NeuroGLMExport.designSpec(expt, 'Response', units.variable(1), opts.Design{:}), ...
                    trials, min(opts.Workers, nU));
            end
            NeuroGLMExport.reportFit(opts, 0, nU, []);
            if nWorkers == 0
                for i = 1:nU
                    if ~isempty(opts.CheckFcn); opts.CheckFcn(); end
                    parts{i} = NeuroGLMExport.fitOne(expt, units(i, :), opts.Design, trials, opts.Test, opts.Method, opts.Ridge);
                    NeuroGLMExport.reportFit(opts, i, nU, parts{i});
                end
            else
                constant = parallel.pool.Constant(expt);   % one copy per worker, not one per unit
                pool = gcp('nocreate');
                F = parallel.FevalFuture.empty(1, 0);      % the units running
                of = zeros(1, 0);
                next = 1;
                nDone = 0;
                try
                    while nDone < nU
                        while next <= nU && numel(F) < nWorkers
                            F(end + 1) = parfeval(pool, @NeuroGLMExport.fitOne, 1, constant, units(next, :), ...
                                opts.Design, trials, opts.Test, opts.Method, opts.Ridge); %#ok<AGROW>
                            of(end + 1) = next; %#ok<AGROW>
                            next = next + 1;
                        end
                        if ~isempty(opts.CheckFcn); opts.CheckFcn(); end
                        [k, part] = fetchNext(F, 0.25);
                        if isempty(k); continue; end
                        parts{of(k)} = part;
                        F(k) = [];
                        of(k) = [];
                        nDone = nDone + 1;
                        NeuroGLMExport.reportFit(opts, nDone, nU, part);
                    end
                catch ME
                    if ~isempty(F); cancel(F); end
                    rethrow(ME);
                end
            end
            fits = struct('unit', {}, 'dspec', {}, 'F', {}, 'P', {});
            fits = [fits, parts{:}];
            for j = 1:numel(fits)      % shared again, as a fit here holds it
                fits(j).dspec.expt = expt;
                fits(j).F.expt = expt;
                fits(j).F.dspec.expt = expt;
                fits(j).F.dm.dspec.expt = expt;
            end
        end

        function n = fitWorkers(dspec, trials, maxWorkers)
            %fitWorkers  How many process workers can fit a design at once (0 = fit here), with the pool open.
            %   n = NeuroGLMExport.fitWorkers(dspec, trials, maxWorkers) for
            %   fitUnits, each worker fitting dspec on trials.
            %   The open process pool is used, else one is started. A worker
            %   holds about 4 full design matrices (bins x columns doubles)
            %   and the experiment, and 10% of the available memory or 2 GB
            %   stays free: n = min(what fits, maxWorkers, the pool's size,
            %   which is at most the Processes profile's NumWorkers).
            %   n is 0 for maxWorkers < 2 and, with the warning
            %   NeuroGLMExport:SerialFit, when fewer than two workers can be
            %   had (memory, no Parallel Computing Toolbox, no process pool).
            arguments
                dspec (1,1) struct
                trials double
                maxWorkers (1,1) double {mustBeInteger, mustBeNonnegative}
            end
            n = 0;
            if maxWorkers < 2; return; end
            expt = dspec.expt;
            nBins = sum(arrayfun(@(k) expt.binfun(expt.trial(k).duration), trials));
            sz = whos('expt');
            perWorker = 4 * 8 * nBins * sum([dspec.covar.edim]) + sz.bytes;
            avail = 8e9;
            if ispc
                m = memory;
                avail = double(m.MemAvailableAllArrays);
            end
            cap = min(maxWorkers, floor((avail - max(2e9, 0.1 * avail)) / perWorker));
            why = "";
            if cap < 2
                why = sprintf("%.1f GB per worker, %.1f GB available", perWorker / 1e9, avail / 1e9);
            elseif isempty(ver('parallel')) || ~license('test', 'Distrib_Computing_Toolbox')
                why = "the Parallel Computing Toolbox is not available";
            else
                try
                    pool = gcp('nocreate');
                    if isempty(pool)
                        cluster = parcluster("Processes");
                        pool = parpool(cluster, max(1, min(cap, cluster.NumWorkers)));
                    end
                    if ~isa(pool, 'parallel.ProcessPool')
                        why = "the open pool is a " + class(pool) + ", not a process pool";
                    elseif pool.NumWorkers < 2
                        why = "the pool has one worker";
                    else
                        n = min(cap, pool.NumWorkers);
                    end
                catch ME
                    why = "no process pool could be started (" + ME.message + ")";
                end
            end
            if why ~= ""
                warning('NeuroGLMExport:SerialFit', 'Fitting one unit after the other: %s.', why);
            end
        end

        function tf = hasMatRegress()
            %hasMatRegress  True when neuroGLM's matRegress (glms, nlfuns packages) is on the path.
            tf = ~isempty(which('glms.neglog.poisson')) && ~isempty(which('nlfuns.exp'));
        end

        function requireMatRegress()
            %requireMatRegress  Error with a hint when matRegress or fminunc is missing.
            if ~NeuroGLMExport.hasMatRegress()
                error('NeuroGLMExport:NoMatRegress', ...
                    ['neuroGLM''s matRegress is not on the MATLAB path: addpath(fullfile(<neuroGLM>, ''matRegress'')). ' ...
                     'Or fit with Method="glmfit".']);
            end
            if exist('fminunc', 'file') ~= 2
                error('NeuroGLMExport:NoOptimizationToolbox', ...
                    'Method "matRegress" needs fminunc (Optimization Toolbox); fit with Method="glmfit" instead.');
            end
        end

        function tf = hasNeuroGLM()
            %hasNeuroGLM  True when neuroGLM's buildGLM and basisFactory packages are on the path.
            tf = ~isempty(which('buildGLM.initExperiment')) && ~isempty(which('basisFactory.makeSmoothTemporalBasis'));
        end

        function requireNeuroGLM()
            %requireNeuroGLM  Error with an install hint when neuroGLM is missing.
            if ~NeuroGLMExport.hasNeuroGLM()
                error('NeuroGLMExport:NoNeuroGLM', ...
                    ['neuroGLM is not on the MATLAB path. Clone github.com/pillowlab/neuroGLM and ' ...
                     'addpath its folder (the one holding +buildGLM and +basisFactory).']);
            end
        end
    end

    methods (Static, Hidden)
        function part = fitOne(expt, unit, design, trials, test, method, ridge)
            %fitOne  One unit of fitUnits, on a worker or here: the experiment (or its Constant) comes off the result, fitUnits puts it back.
            if isa(expt, 'parallel.pool.Constant'); expt = expt.Value; end
            dspec = NeuroGLMExport.designSpec(expt, 'Response', unit.variable, design{:});
            F = NeuroGLMExport.fit(dspec, Trials=trials, Method=method, Ridge=ridge);
            P = NeuroGLMExport.predict(F, test);
            dspec.expt = [];
            F.expt = [];
            F.dspec.expt = [];
            F.dm.dspec.expt = [];
            part = struct('unit', unit, 'dspec', dspec, 'F', F, 'P', P);
        end

        function stim = boxcarStim(periods, binMs, durMs)
            %boxcarStim  A trial's boxcar: 1 in the bins its periods cover, 0 in the others (designSpec's Boxcars).
            %   stim = NeuroGLMExport.boxcarStim(periods, binMs, durMs):
            %   periods is [m x 2] [start stop] ms from the trial's start,
            %   as experiment's Intervals makes them (cut at the trial's
            %   edges, each time nudged past the bin edge it sits on); stim
            %   is [durMs / binMs x 1]. A period covers the bin its start
            %   falls in and every bin up to the one its stop falls in,
            %   that one left out: the bins from its onset event's to the
            %   one before its offset event's, (stop - start) / binMs of
            %   them when both are on bin edges, and no fewer than one.
            nT = round(durMs / binMs);
            stim = zeros(nT, 1);
            for k = 1:size(periods, 1)
                first = max(ceil(periods(k, 1) / binMs), 1);
                last = min(max(first, ceil(periods(k, 2) / binMs) - 1), nT);
                stim(first:last) = 1;
            end
        end
    end

    methods (Static, Access = private)
        function dspec = addKernel(dspec, covLabel, source, desc, bs, offset, cond, isBox)
            %addKernel  One kernel of designSpec: on the impulses of a timing variable, or on the boxcar of an interval variable.
            %   COND ([] = every trial) keeps the covariate to the trials it
            %   is true for. The boxcar's handle holds the bin size and the
            %   label only, not the experiment.
            if isBox
                binMs = dspec.expt.binSize;
                src = char(source);
                stim = @(trial, ~) NeuroGLMExport.boxcarStim(trial.(src), binMs, trial.duration);
                dspec = buildGLM.addCovariate(dspec, covLabel, desc, stim, bs, offset, cond);
            else
                dspec = buildGLM.addCovariateTiming(dspec, covLabel, char(source), desc, bs, offset, cond);
            end
        end

        function v = fieldOr(S, name, default)
            %fieldOr  S.(name) as a double, or DEFAULT when S has no such field.
            if isfield(S, name); v = double(S.(name)); else; v = default; end
        end

        function hb = historyBasis(nBases, binMs, reachMs)
            %historyBasis  neuroGLM's log-stretched raised cosines for a spike-history or coupling filter that ends reachMs after a spike.
            %   hb = historyBasis(nBases, binMs, reachMs) is
            %   basisFactory.makeNonlinearRaisedCos' basis with a row per lag
            %   of 1 .. round(reachMs / binMs) bins (addCovariateSpiketrain
            %   shifts it by its nlOffset, one bin, so a spike never acts
            %   on its own bin): the first cosine peaks one bin after the
            %   spike, the last one is back at zero at reachMs.
            %   makeNonlinearRaisedCos lays its lattice out in bins but
            %   reads its end points and offset as if a bin were 1 ms, so it
            %   is called here with a bin of 1 and the end points in bins;
            %   handed the bin size and ms it stretches the cosines binMs
            %   times too far and cuts the last ones short. The last peak
            %   that ends the lattice at n lags is (n + 0.5)^((nBases - 1) /
            %   (nBases + 1)) - 1 bins (two peak spacings before the end, on
            %   the log axis).
            %   Close to the spike the cosines are narrower than a bin, so
            %   too few lags cannot tell nBases of them apart: the most that
            %   are independent are used, with the warning
            %   NeuroGLMExport:HistoryBases.
            nLags = round(reachMs / binMs);
            if nLags < 2 || nBases < 2
                error('NeuroGLMExport:BadHistory', ...
                    'The history filter needs a reach of two bins or more and two or more bases (HistoryMs %g at %g ms bins is %d bin(s), HistoryBases %d).', ...
                    reachMs, binMs, nLags, nBases);
            end
            n = min(nBases, nLags);
            while true
                lastPeak = (nLags + 0.5) ^ ((n - 1) / (n + 1)) - 1;
                hb = basisFactory.makeNonlinearRaisedCos(n, 1, [0 lastPeak], 1);
                if n == 2 || rank(hb.B) == n; break; end
                n = n - 1;
            end
            if n < nBases
                warning('NeuroGLMExport:HistoryBases', ...
                    'The history filter has %d raised cosines, not %d: its %d lags (%g ms at %g ms bins) cannot tell more apart.', ...
                    n, nBases, nLags, reachMs, binMs);
            end
        end

        function S = kernelSE(dm, kernels, C)
            %kernelSE  The standard error of each kernel, from the covariance C of the weights (the columns of dm.X, no bias).
            %   A kernel is B * w, its basis times its weights, so its
            %   variance at each lag is diag(B * C * B'), the covariances
            %   between the weights included (neuroGLM's tutorial combines
            %   the variances alone, as it combines the weights). S has
            %   kernels' fields: S.<covariate>.tr and .data, data NaN at the
            %   lags of a basis function whose column was removed as
            %   constant (removeConstantCols), where the data say nothing,
            %   and at every lag of a kernel with no column left (the
            %   raised cosines are all 0 at the last lag, which no removed
            %   column reaches).
            dspec = dm.dspec;
            kept = full(~dm.constCols(:)).';
            Cfull = zeros(dspec.edim);
            Cfull(kept, kept) = C;
            cols = buildGLM.getGroupIndicesFromDesignSpec(dspec);
            S = kernels;
            for k = 1:numel(dspec.covar)
                covar = dspec.covar(k);
                idx = cols{k};
                if isempty(covar.basis)
                    v = diag(Cfull(idx, idx));
                    v(~kept(idx)) = NaN;
                else
                    B = covar.basis.B;
                    m = covar.basis.edim;
                    v = zeros(size(B, 1), covar.edim / m);
                    for s = 1:size(v, 2)
                        ii = idx((1:m) + m * (s - 1));
                        v(:, s) = sum((B * Cfull(ii, ii)) .* B, 2);
                        v(any(B(:, ~kept(ii)) ~= 0, 2) | ~any(kept(ii)), s) = NaN;
                    end
                end
                S.(covar.label).data = sqrt(max(v, 0, 'includenan'));    % an unknown SE stays NaN, not 0
            end
        end

        function w = windowRows(times, t0, tEnd)
            %windowRows  A time vector sorted, and for each window [t0, tEnd) the rows that hold it.
            %   W = NeuroGLMExport.windowRows(TIMES, T0, TEND): W.times the
            %   finite TIMES in order, W.first(k):W.last(k) the rows of
            %   window k with 1 us to spare either side (exclusive tests
            %   on the rounded times follow); found with discretize on the
            %   distinct times, whatever the number of windows.
            s = sort(double(times(:)));
            s = s(isfinite(s));
            [u, last] = unique(s, 'last');
            count = [0; last(:)];                       % count(j): rows at or before the (j-1)th distinct time
            edges = [-Inf; u(:); Inf];
            m = 1e-6;
            w = struct('times', s, 'first', ones(size(t0)), 'last', zeros(size(t0)));
            ok = isfinite(t0) & isfinite(tEnd);
            w.first(ok) = count(discretize(t0(ok) - m, edges)) + 1;
            w.last(ok) = count(discretize(tEnd(ok) + m, edges));
        end

        function reportFit(opts, nDone, nU, part)
            %reportFit  fitUnits' ProgressFcn and, with a finished unit PART, LogFcn.
            if ~isempty(part) && ~isempty(opts.LogFcn)
                note = "";
                if ~part.F.converged; note = note + "; the fit did not converge"; end
                if numel(part.F.ridgeGrid) > 1 && any(part.F.ridge == part.F.ridgeGrid([1 end]))
                    note = note + "; the ridge is at an end of its grid";
                end
                opts.LogFcn(sprintf('unit %s: %d trials fitted (%s, ridge %g), %d held out; %.3f bits/spike (fit), %.3f (held out)%s', ...
                    part.unit.label, numel(part.F.trials), part.F.method, part.F.ridge, numel(part.P.trials), part.F.bitsPerSpike, part.P.bitsPerSpike, note));
            end
            if ~isempty(opts.ProgressFcn)
                opts.ProgressFcn(nDone / max(nU, 1), sprintf('%d/%d units', nDone, nU));
            end
        end

        function [b, se, H, ev, converged] = fitRidge(X, y, grid)
            %fitRidge  Poisson GLM with a ridge prior by fminunc, over a grid of precisions.
            %   [b, se, H, ev, converged] = fitRidge(X, y, grid): b = [bias; w]
            %   at the grid value with the largest Laplace log evidence ev
            %   (one per grid value, ascending; NaN when the Hessian is not
            %   positive definite), se its standard errors
            %   sqrt(diag(inv(H))), converged whether fminunc's exit flag
            %   there was positive. The bias carries no prior. Fits along the
            %   grid start from the previous optimum. The objective and its
            %   Hessian are evaluated once more at each optimum, so the
            %   evidence and the standard errors are those of the weights
            %   returned.
            Xb = [ones(size(X, 1), 1), X];
            p = size(Xb, 2);
            pen = [0; ones(p - 1, 1)];
            w0 = [log(max(mean(y), 1e-6)); zeros(p - 1, 1)];
            fopts = optimoptions(@fminunc, 'Algorithm', 'trust-region', 'SpecifyObjectiveGradient', true, ...
                'HessianFcn', 'objective', 'Display', 'off', 'MaxIterations', 500, ...
                'OptimalityTolerance', 1e-8, 'FunctionTolerance', 1e-10, 'StepTolerance', 1e-10);
            n = numel(grid);
            ev = NaN(1, n);
            W = zeros(p, n);
            Hs = cell(1, n);
            flag = zeros(1, n);
            for i = 1:n
                lam = grid(i);
                obj = @(w) NeuroGLMExport.ridgeObjective(w, Xb, y, lam, pen);
                [wi, ~, flag(i)] = fminunc(obj, w0, fopts);
                [Li, ~, Hi] = obj(wi);
                W(:, i) = wi;
                Hs{i} = Hi;
                [R, notPD] = chol(Hi);
                if notPD == 0
                    logdet = 2 * sum(log(diag(R)));
                    if lam > 0
                        ev(i) = -Li + 0.5 * (p - 1) * log(lam) - 0.5 * logdet;   % + constants
                    else
                        ev(i) = -Li - 0.5 * logdet;                              % no prior: not comparable across lambdas
                    end
                end
                w0 = wi;
            end
            [~, best] = max(ev);
            if isempty(best) || isnan(ev(best)); best = n; end
            b = W(:, best);
            H = Hs{best};
            converged = flag(best) > 0;
            [R, notPD] = chol(H);
            if notPD == 0
                Rinv = R \ eye(p);
                se = sqrt(sum(Rinv .^ 2, 2));
            else
                se = sqrt(abs(diag(pinv(H))));
            end
        end

        function [L, dL, H] = ridgeObjective(w, Xb, y, lam, pen)
            %ridgeObjective  Negative log posterior: glms.neglog.poisson + lam/2 ||w||^2 (no prior on the bias).
            switch nargout
                case 1
                    L = glms.neglog.poisson(w, Xb, y, @nlfuns.exp);
                case 2
                    [L, dL] = glms.neglog.poisson(w, Xb, y, @nlfuns.exp);
                    dL = dL + lam * (pen .* w);
                otherwise
                    [L, dL, H] = glms.neglog.poisson(w, Xb, y, @nlfuns.exp);
                    dL = dL + lam * (pen .* w);
                    H = H + lam * diag(pen);
            end
            L = L + 0.5 * lam * sum(pen .* w .^ 2);
        end

        function d = describe(D, lab)
            if isfield(D, lab); d = char(string(D.(lab))); else; d = char(lab); end
        end

        function checkTrial(expt, tr, k)
            %checkTrial  buildGLM.addTrial's checks, without growing the struct array.
            for v = string(fieldnames(expt.type)).'
                if ~isfield(tr, v)
                    error('NeuroGLMExport:MissingVariable', 'Trial %d lacks the variable %s.', k, v);
                end
                x = tr.(v);
                switch expt.type.(v)
                    case 'continuous'
                        if size(x, 1) ~= expt.binfun(tr.duration)
                            error('NeuroGLMExport:BadTrial', 'Trial %d: %s has %d rows for %d bins.', k, v, size(x, 1), expt.binfun(tr.duration));
                        end
                    case {'timing', 'spike train'}
                        if ~isempty(x) && (min(x) < 0 || max(x) > tr.duration)
                            error('NeuroGLMExport:BadTrial', 'Trial %d: %s has times outside [0 %g] ms.', k, v, tr.duration);
                        end
                end
            end
        end
    end
end
