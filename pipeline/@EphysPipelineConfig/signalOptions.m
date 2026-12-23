function s = signalOptions(cfg, opts)
%signalOptions  Signals section -> EphysDataset.deriveSignals / toMat options.
%   S = EphysPipelineConfig.signalOptions(cfg.Signals) returns the struct
%   passed to toMat as SignalOptions. Only the options relevant to the ticked
%   signals are set; everything else stays at deriveSignals' defaults.
%
%   dataTypeOut holds the ticked signals in the order of the step's files
%   (EphysPipelineConfig.signalTypes: LFP, MUA, SPIKE, AUX, CSD).
%
%   referenceSignals is always set: the ticked signals among LFP / MUA /
%   SPIKE / CSD whose <TYPE>_Reference is on (the reference of the Reference
%   section, which the datasets' ArtifactConfig carries: CAR or CMR).
%
%   icaSignals is always set too: the ticked signals among LFP / MUA /
%   SPIKE / CSD whose <TYPE>_ICA is on, the ones that take the ICA projection of
%   the ICA section (when it is on and components are chosen for the
%   dataset; deriveSignals' icaSignals option).
%
%   With CSD ticked: CSD_Fs, CSD_bpLoHi, CSD_NotchHz and CSD_NotchBW from
%   the CSD_* rate and filter settings, as the LFP's from its own, and csd,
%   the estimator's options: every CSD_<Name> the estimator takes
%   (csdOptions' fields, without the prefix), CSD_KRs and CSD_KLambdas
%   read from their list text ("" = []), checked by csdOptions (its errors
%   come as EphysPipelineConfig:SignalsCSD_<Id>, so validate names the
%   field). Nothing of the CSD is set while it is off.
%
%   The line noise is not set here: it is the LineNoise section, which the
%   datasets' ArtifactConfig carries (EphysPipelineConfig.artifactConfig)
%   and deriveSignals takes from there, as every read does. A Signals
%   struct that still has LineNoise (a standalone script written before
%   the section existed) sets deriveSignals' lineNoise option from it, as
%   it did then, while its Enabled is on.
%
%   KeepChannels, BadList and the manifest exclusions are recording channels
%   (1-based, in header order); ChannelRemap indexes the kept channels, those
%   left once the bad or excluded ones are dropped, and an index past them is
%   an error (without a keep list or a dropped channel, deriveSignals checks it).
%   deriveSignals takes bad channels as columns of the kept data, so the bad
%   list and the "interpolate" exclusions are mapped to the column(s) holding
%   each channel; a channel that is not kept has no column and is left out.
%
%   Options
%     ExcludeChannels  the dataset's manifest exclusions (1-based), applied
%                      per Signals.ExcludeHandling:
%                        "none"        ignored (default)
%                        "drop"        removed from the kept channels
%                        "interpolate" added to the bad channels
%     BadChannels      the dataset's bad channels in force (1-based,
%                      EphysDataset.excludedChannels): always removed from
%                      the kept channels, whatever ExcludeHandling says, so
%                      no signal or export holds them
%     NumChannels      the recording's channel count (needed by "drop" and
%                      BadChannels when no explicit keep list is given)
%
%   Error identifiers (EphysPipelineConfig:Signals*): NoSignals, BadMode, BadList,
%   AutoBadNeedsLFP, BadThreshold, LFPNyquist, LFPNotch, CSDNyquist,
%   CSDNotch, CSD_KRs, CSD_KLambdas, CSD_<csdOptions' id>, Band, IndexList,
%   FreqList, BadSuffix, ExcludeHandling, ChannelRemap.
%
%   See also EphysDataset.deriveSignals, EphysDataset.toMat.

arguments
    cfg (1,1) struct
    opts.ExcludeChannels (1,:) double = []
    opts.BadChannels (1,:) double = []
    opts.NumChannels (1,1) double = NaN
end

oldLine = [];   % a script's Signals.LineNoise, from before the LineNoise section (normalizeSection drops it)
if isfield(cfg, 'LineNoise') && isstruct(cfg.LineNoise) && isscalar(cfg.LineNoise)
    oldLine = EphysDataset.normalizeLineNoise(cfg.LineNoise);
end
cfg = EphysPipelineConfig.normalizeSection("Signals", cfg);
s = struct();
s.dataTypeOut = EphysPipelineConfig.signalTypes(cfg);
if isempty(s.dataTypeOut)
    error('EphysPipelineConfig:SignalsNoSignals', ...
        'Tick at least one signal to compute (LFP, MUA, SPIKE, AUX or CSD).');
end
EphysPipelineConfig.validateSuffix(cfg.Suffix);

% The reference (Reference.Mode) goes to the ticked signals only; so does
% the ICA projection. AUX takes neither.
amp = s.dataTypeOut(s.dataTypeOut ~= "AUX");
s.referenceSignals = amp(arrayfun(@(t) cfg.(t + "_Reference"), amp));
s.icaSignals = amp(arrayfun(@(t) cfg.(t + "_ICA"), amp));
s.labelField  = string(cfg.LabelField);
if ~isempty(cfg.LineNames)
    s.lineNames = cfg.LineNames;
end
if ~isempty(cfg.InvertedLines)
    s.invertedLines = cfg.InvertedLines;
end
if ~isempty(oldLine) && isequal(oldLine.Enabled, true)
    s.lineNoise = oldLine;   % deriveSignals' lineNoise option, field for field (removeLineNoise), as such a script set it
end

keep = EphysPipelineConfig.parseOrderedList(cfg.KeepChannels, "Keep amp channels");
excl = opts.ExcludeChannels(:).';
switch cfg.ExcludeHandling
    case "none"
    case "drop"
        if ~isempty(excl)
            if isempty(keep)
                if isnan(opts.NumChannels)
                    error('EphysPipelineConfig:SignalsExcludeHandling', ...
                        'ExcludeHandling="drop" needs the channel count (NumChannels) when no keep list is given.');
                end
                keep = 1:opts.NumChannels;
            end
            keep = keep(~ismember(keep, excl));
            if isempty(keep)
                error('EphysPipelineConfig:SignalsExcludeHandling', ...
                    'Dropping the excluded channels leaves no channel to convert.');
            end
        end
    case "interpolate"
        % handled below with the bad-channel list
    otherwise
        error('EphysPipelineConfig:SignalsExcludeHandling', ...
            'Unknown ExcludeHandling "%s".', cfg.ExcludeHandling);
end
if ~isempty(opts.BadChannels)
    if isempty(keep)
        if isnan(opts.NumChannels)
            error('EphysPipelineConfig:SignalsExcludeHandling', ...
                'Dropping the bad channels needs the channel count (NumChannels) when no keep list is given.');
        end
        keep = 1:opts.NumChannels;
    end
    keep = keep(~ismember(keep, opts.BadChannels));
    excl = excl(~ismember(excl, opts.BadChannels));   % not interpolated either: they are gone
    if isempty(keep)
        error('EphysPipelineConfig:SignalsExcludeHandling', ...
            'Dropping the bad channels leaves no channel to convert.');
    end
end
if ~isempty(keep)
    s.keepAmpChannels = keep;
end

switch string(cfg.BadMode)
    case "none"
    case "manual"
        bad = EphysPipelineConfig.parseOrderedList(cfg.BadList, "Bad channel list");
        if isempty(bad)
            error('EphysPipelineConfig:SignalsBadList', ...
                'Bad channels is set to "Manual list" but the list is empty.');
        end
        s.badChannels = keptColumns(bad, keep);
    case "auto"
        if ~cfg.LFP
            error('EphysPipelineConfig:SignalsAutoBadNeedsLFP', ...
                'Automatic bad-channel detection is computed from the LFP; tick LFP.');
        end
        if ~(cfg.BadThreshold > 0)
            error('EphysPipelineConfig:SignalsBadThreshold', ...
                'The |z(RMS)| threshold must be greater than 0.');
        end
        s.badChannels = -abs(cfg.BadThreshold);   % negative = auto
    otherwise
        error('EphysPipelineConfig:SignalsBadMode', ...
            'Unknown BadMode "%s": use "none", "manual" or "auto".', cfg.BadMode);
end
if cfg.ExcludeHandling == "interpolate" && ~isempty(excl)
    if isfield(s, 'badChannels') && all(s.badChannels > 0)
        s.badChannels = union(s.badChannels, keptColumns(excl, keep));
    elseif ~isfield(s, 'badChannels')
        s.badChannels = keptColumns(excl, keep);
    else
        error('EphysPipelineConfig:SignalsExcludeHandling', ...
            'ExcludeHandling="interpolate" cannot be combined with automatic bad-channel detection.');
    end
end
if isfield(s, 'badChannels') && isempty(s.badChannels)
    s = rmfield(s, 'badChannels');   % none of the bad channels is kept
end

remap = EphysPipelineConfig.parseOrderedList(cfg.ChannelRemap, "Channel remap");
if ~isempty(remap)
    if ~isempty(keep) && max(remap) > numel(keep)
        gone = opts.BadChannels(:).';
        if cfg.ExcludeHandling == "drop"; gone = [gone, opts.ExcludeChannels(:).']; end
        kept = numel(keep) + " channel(s) are kept";
        if ~isempty(gone)
            kept = kept + " after dropping this dataset's bad or excluded channels " + EphysDataset.formatChannelList(unique(gone));
        end
        error('EphysPipelineConfig:SignalsChannelRemap', ...
            ['Channel remap lists %d but only %s. Channel remap indexes ' ...
             'the kept channels (1 to %d), not the recording channels.'], ...
            max(remap), kept, numel(keep));
    end
    s.channelRemap = remap;
end

if cfg.LFP
    s = bandOptions(s, cfg, "LFP");
end
if cfg.MUA
    checkBand(cfg.MUA_bpLoHi, "MUA bandpass");
    if cfg.MUA_IntegrationHz > cfg.MUA_Fs/2
        error('EphysPipelineConfig:SignalsMUAIntegration', ...
            'MUA integration (%g Hz) must be at most MUA_Fs / 2 (%g Hz).', ...
            cfg.MUA_IntegrationHz, cfg.MUA_Fs/2);
    end
    s.MUA_Fs            = cfg.MUA_Fs;
    s.MUA_IntegrationHz = cfg.MUA_IntegrationHz;
    s.MUA_bpLoHi        = cfg.MUA_bpLoHi;
end
if cfg.SPIKE
    checkBand(cfg.SPIKE_bpLoHi, "SPIKE bandpass");
    if cfg.SPIKE_KeepOriginal
        s.SPIKE_Fs = Inf;
    else
        s.SPIKE_Fs = cfg.SPIKE_Fs;
    end
    s.SPIKE_bpLoHi = cfg.SPIKE_bpLoHi;
end
if cfg.CSD
    s = bandOptions(s, cfg, "CSD");   % its potentials, as the LFP
    s.csd = csdEstimatorOptions(cfg);
end
end


function s = bandOptions(s, cfg, p)
%bandOptions  <P>_Fs and, when ticked, <P>_bpLoHi / <P>_NotchHz / <P>_NotchBW
%   from the section's <P>_Fs, <P>_HighpassOn/Hz, <P>_LowpassOn/Hz and
%   <P>_NotchOn/Hz/BW: P "LFP", or "CSD" (its potentials, derived alike).
s.(p + "_Fs") = cfg.(p + "_Fs");
nyq = cfg.(p + "_Fs") / 2;
lohi = [0 Inf];
if cfg.(p + "_HighpassOn"); lohi(1) = cfg.(p + "_HighpassHz"); end
if cfg.(p + "_LowpassOn");  lohi(2) = cfg.(p + "_LowpassHz");  end
if cfg.(p + "_HighpassOn") || cfg.(p + "_LowpassOn")
    checkBand(lohi, p + " high-pass / low-pass");
    if lohi(1) >= nyq || (isfinite(lohi(2)) && lohi(2) >= nyq)
        error(char("EphysPipelineConfig:Signals" + p + "Nyquist"), ...
            '%s filter cut-offs must be below %s_Fs / 2 (%g Hz).', p, p, nyq);
    end
    s.(p + "_bpLoHi") = lohi;
end
if cfg.(p + "_NotchOn")
    f0 = EphysPipelineConfig.parseFreqList(cfg.(p + "_NotchHz"), p + " notch");
    if isempty(f0)
        error(char("EphysPipelineConfig:Signals" + p + "Notch"), ...
            '%s notch is ticked but no frequency is given.', p);
    end
    bw = cfg.(p + "_NotchBW");
    bad = f0(f0 - bw/2 <= 0 | f0 + bw/2 >= nyq);
    if ~isempty(bad)
        error(char("EphysPipelineConfig:Signals" + p + "Notch"), ...
            ['%s notch %s Hz with width %g Hz does not fit inside ' ...
             '(0, %s_Fs / 2 = %g Hz).'], p, mat2str(bad), bw, p, nyq);
    end
    s.(p + "_NotchHz") = f0;
    s.(p + "_NotchBW") = bw;
end
end


function o = csdEstimatorOptions(cfg)
%csdEstimatorOptions  deriveSignals' csd option: the estimator's options
%   (csdOptions' fields) from the section's CSD_<Name>, the list texts
%   CSD_KRs and CSD_KLambdas as numbers, checked by csdOptions. Its errors
%   (csdOptions:<Id>) come as EphysPipelineConfig:SignalsCSD_<Id>, with the
%   message as it was. kCSD-python's folder and Python are machine settings
%   (kcsdEstimate), never here.
o = struct();
for f = string(fieldnames(csdOptions())).'
    if isfield(cfg, "CSD_" + f)
        o.(f) = cfg.("CSD_" + f);
    end
end
o.KRs = numberList(cfg.CSD_KRs, "CSD_KRs", "kCSD's R values (mm)", false);
o.KLambdas = numberList(cfg.CSD_KLambdas, "CSD_KLambdas", "kCSD's lambda values", true);
try
    o = csdOptions(o);
catch ME
    id = "CSD";
    if contains(ME.identifier, ":")
        tail = extractAfter(string(ME.identifier), ":");
        id = "CSD_" + strrep(tail, ":", "_");
    end
    error(char("EphysPipelineConfig:Signals" + id), '%s', ME.message);
end
end


function v = numberList(txt, field, what, allowZero)
%numberList  "0.1, 0.2 0.3" -> [0.1 0.2 0.3]: finite numbers above 0 (or
%   at 0 when ALLOWZERO); "" -> []. Anything else is an error,
%   EphysPipelineConfig:Signals<FIELD>.
v = zeros(1, 0);
if isnumeric(txt)
    v = reshape(double(txt), 1, []);
    toks = compose("%g", v);
else
    t = strtrim(char(strjoin(string(txt), " ")));
    if isempty(t); return; end
    toks = string(regexp(t, '[,;\s]+', 'split'));
    toks = toks(toks ~= "");
    v = str2double(toks);
end
ok = isfinite(v) & (v > 0 | (allowZero & v == 0));
if ~all(ok)
    error(char("EphysPipelineConfig:Signals" + field), ...
        '%s: cannot use "%s". Give a list of %s numbers, e.g. 0.1, 0.2, 0.4.', ...
        what, strjoin(toks(~ok), '", "'), ternary(allowZero, "non-negative", "positive"));
end
end


function out = ternary(cond, a, b)
if cond; out = a; else; out = b; end
end


function checkBand(lohi, what)
if numel(lohi) ~= 2
    error('EphysPipelineConfig:SignalsBand', ...
        '%s: give two numbers, the low and the high edge in Hz, e.g. [300 5000].', what);
end
if ~(lohi(1) < lohi(2))
    error('EphysPipelineConfig:SignalsBand', ...
        '%s: low edge (%g Hz) must be below the high edge (%g Hz).', what, lohi(1), lohi(2));
end
end


function cols = keptColumns(ch, keep)
%keptColumns  Columns of the kept data holding recording channels CH.
%   Without a keep list column c is channel c; otherwise every column whose
%   kept channel is in CH (a channel kept twice has two), ascending.
if isempty(keep)
    cols = unique(ch(:).');
else
    cols = find(ismember(keep, ch));
end
end
