function o = csdOptions(o)
%csdOptions  The current source density estimator's options, the defaults filled in and every value checked.
%   O = csdOptions(O) returns the options O with every missing field set to
%   its default and every value checked (an error csdOptions:<Field> names
%   the first bad one). O = csdOptions() returns the defaults. The fields
%   are the Signals section's CSD_ settings without the prefix, and their
%   defaults are those of EphysPipelineConfig.defaults("Signals"):
%
%     Method      "spline" (default) | "delta" | "step" | "standard": a
%                 method of the iCSD toolbox (toolboxes/iCSD, icsdEstimate)
%                 | "kcsd": kernel CSD with kCSD-python (kcsdEstimate)
%     Layout      "1d" (default): a depth profile along each column
%                 | "2d": each shank's (x, depth) layout (Method "kcsd")
%     Columns     "auto" (default) | "separate" | "merged": how a shank
%                 with several x positions makes 1-D columns
%                 (laminarColumns)
%     Grid        "sites" (default): the CSD at the electrodes | "step":
%                 every StepUm along each column
%     StepUm      um (20): the step of Grid "step"; at least 5, and a step
%                 larger than a column's channel spacing is that spacing
%     Cond        S/m (0.3): the tissue's conductivity (iCSD and kCSD)
%     CondTop     S/m (NaN = Cond): the medium above the surface (iCSD);
%                 the step iCSD takes one medium only (CondTop = Cond)
%     DiamMm      mm (0.5): the active column's diameter (iCSD delta, step,
%                 spline)
%     SmoothMm    mm (0.1): the sigma of the Gaussian smoothing of iCSD
%                 spline and step; 0 = none
%     ThreePoint  true: the 3-point Hamming smoothing (0.23, 0.54, 0.23) of
%                 iCSD delta and standard
%     Vaknin      true: iCSD standard duplicates the end channels (Vaknin),
%                 so it has a value at every channel; false: the inner
%                 channels only
%     SurfaceMm   mm (NaN = one channel spacing): the top channel's depth
%                 below the surface (iCSD); > 0
%     KSelect     how kCSD's basis width R and ridge lambda are chosen, on
%                 a sample of the potentials: "cv" (default; kCSD's
%                 leave-one-electrode-out cross-validation) | "lcurve"
%                 (kCSD's L-curve) | "fixed" (KR, KLambda)
%     KR          mm (0.23): R for "fixed"
%     KLambda     (0): lambda for "fixed"
%     KRs         mm ([] = 1, 2, 3, 4 and 6 times each column's channel
%                 spacing): the Rs "cv" / "lcurve" try
%     KLambdas    ([] = kCSD's own: 1e-2 .. 1e-25 and 0 for "cv"; for
%                 "lcurve" 20 lambdas log-spaced from the smallest singular
%                 value of kCSD's kernel to the standard deviation of its
%                 diagonal, at the first R tried): the lambdas they try
%     KSampleN    (2000): samples of the session R and lambda are chosen on
%     KH          mm (1): the thickness the sources fill (kCSD's h)
%     KNSources   (1000): basis sources requested (kCSD's n_src_init)
%     KSrcType    "gauss" (default) | "step" | "gauss_lim": kCSD's basis
%     KExtMm      mm (0): Grid "step" with kCSD: how far the estimate (and
%                 the basis sources) extend past the end channels
%
%   KRs and KLambdas are numeric row vectors; list text ("0.05, 0.1") is
%   read too. Text options take strings or chars, any case. The settings of
%   the potentials' derivation (Fs, HighpassOn, HighpassHz, LowpassOn,
%   LowpassHz, NotchOn, NotchHz, NotchBW, Overwrite, Reference, ICA) are
%   not estimator options: they are dropped. Any other unknown field is an
%   error (csdOptions:Field).
%
%   Errors: csdOptions:Input (not a scalar struct), csdOptions:Field,
%   csdOptions:<Name> for a bad value of option <Name> (csdOptions:Method,
%   csdOptions:StepUm, ...), csdOptions:Layout (Layout "2d" with an iCSD
%   method), csdOptions:CondTop (also: Method "step" with a CondTop other
%   than Cond).
%
%   See also csdEstimator, csdApply, EphysPipelineConfig.defaults.

arguments
    o = struct()
end
if isempty(o) && ~isstruct(o)
    o = struct();
end
if ~isstruct(o) || ~isscalar(o)
    error('csdOptions:Input', 'The CSD options must be a scalar struct.');
end

d = defaultOptions();
derivation = ["Fs" "HighpassOn" "HighpassHz" "LowpassOn" "LowpassHz" "NotchOn" "NotchHz" "NotchBW" ...
    "Overwrite" "Reference" "ICA"];
for f = string(fieldnames(o)).'
    if ismember(f, derivation)
        continue
    end
    if ~isfield(d, f)
        error('csdOptions:Field', ...
            '"%s" is not a CSD estimator option (the options: %s).', f, strjoin(string(fieldnames(d)), ", "));
    end
    d.(f) = o.(f);
end
o = d;

o.Method = choice(o.Method, "Method", ["spline" "delta" "step" "standard" "kcsd"]);
o.Layout = choice(o.Layout, "Layout", ["1d" "2d"]);
o.Columns = choice(o.Columns, "Columns", ["auto" "separate" "merged"]);
o.Grid = choice(o.Grid, "Grid", ["sites" "step"]);
o.StepUm = number(o.StepUm, "StepUm", @(v) v >= 5, "at least 5 um");
o.Cond = number(o.Cond, "Cond", @(v) v > 0, "positive (S/m)");
o.CondTop = number(o.CondTop, "CondTop", @(v) v > 0, "positive (S/m), or NaN for Cond", true);
o.DiamMm = number(o.DiamMm, "DiamMm", @(v) v > 0, "positive (mm)");
o.SmoothMm = number(o.SmoothMm, "SmoothMm", @(v) v >= 0, "0 or positive (mm)");
o.ThreePoint = flag(o.ThreePoint, "ThreePoint");
o.Vaknin = flag(o.Vaknin, "Vaknin");
o.SurfaceMm = number(o.SurfaceMm, "SurfaceMm", @(v) v > 0, "positive (mm), or NaN for one channel spacing", true);
o.KSelect = choice(o.KSelect, "KSelect", ["cv" "lcurve" "fixed"]);
o.KR = number(o.KR, "KR", @(v) v > 0, "positive (mm)");
o.KLambda = number(o.KLambda, "KLambda", @(v) v >= 0, "0 or positive");
o.KRs = list(o.KRs, "KRs", @(v) v > 0, "positive widths in mm");
o.KLambdas = list(o.KLambdas, "KLambdas", @(v) v >= 0, "lambdas of 0 or more");
o.KSampleN = number(o.KSampleN, "KSampleN", @(v) v >= 1 && v == round(v), "a whole number of samples, at least 1");
o.KH = number(o.KH, "KH", @(v) v > 0, "positive (mm)");
o.KNSources = number(o.KNSources, "KNSources", @(v) v >= 1 && v == round(v), "a whole number, at least 1");
o.KSrcType = choice(o.KSrcType, "KSrcType", ["gauss" "step" "gauss_lim"]);
o.KExtMm = number(o.KExtMm, "KExtMm", @(v) v >= 0, "0 or positive (mm)");

if o.Layout == "2d" && o.Method ~= "kcsd"
    error('csdOptions:Layout', ...
        'Layout "2d" estimates over each shank''s (x, depth) layout with kCSD: set Method "kcsd", or Layout "1d" for the "%s" iCSD.', ...
        o.Method);
end
if o.Method == "step" && isfinite(o.CondTop) && o.CondTop ~= o.Cond
    error('csdOptions:CondTop', ...
        'The step iCSD models one medium: CondTop (%g S/m) must be NaN or equal Cond (%g S/m). The spline and delta methods take two.', ...
        o.CondTop, o.Cond);
end
end


function d = defaultOptions()
%defaultOptions  The estimator's CSD_ settings of the Signals section's defaults, without the prefix.
names = ["Method" "Layout" "Columns" "Grid" "StepUm" "Cond" "CondTop" "DiamMm" "SmoothMm" "ThreePoint" ...
    "Vaknin" "SurfaceMm" "KSelect" "KR" "KLambda" "KRs" "KLambdas" "KSampleN" "KH" "KNSources" "KSrcType" "KExtMm"];
s = EphysPipelineConfig.defaults("Signals");
d = struct();
for n = names
    d.(n) = s.("CSD_" + n);
end
end


function v = choice(v, name, allowed)
%choice  V as a lower-case string scalar, one of ALLOWED.
if (ischar(v) && (isrow(v) || isempty(v))) || (isstring(v) && isscalar(v)) || (iscellstr(v) && isscalar(v))
    v = lower(strtrim(string(v)));
    if ismember(v, allowed); return; end
else
    v = "(not text)";
end
error(sprintf('csdOptions:%s', name), '%s must be one of "%s", not "%s".', name, strjoin(allowed, '", "'), v);
end


function v = number(v, name, ok, what, nanAllowed)
%number  V as a finite double scalar that passes OK (or NaN when NANALLOWED).
if nargin < 5; nanAllowed = false; end
if (isnumeric(v) || islogical(v)) && isscalar(v) && isreal(v)
    v = double(v);
    if (nanAllowed && isnan(v)) || (isfinite(v) && ok(v)); return; end
end
error(sprintf('csdOptions:%s', name), '%s must be %s.', name, what);
end


function v = flag(v, name)
%flag  V as a logical scalar (true / false, or 1 / 0).
if (islogical(v) || isnumeric(v)) && isscalar(v) && (v == 0 || v == 1)
    v = logical(v);
    return
end
error(sprintf('csdOptions:%s', name), '%s must be true or false.', name);
end


function v = list(v, name, ok, what)
%list  V as a numeric row vector ([] = the default set), from numbers or list text ("0.05, 0.1").
if (isstring(v) && isscalar(v)) || ischar(v)
    t = strtrim(char(v));
    if isempty(t)
        v = double.empty(1, 0);
        return
    end
    toks = regexp(t, '[,;\s]+', 'split');
    toks = toks(~cellfun(@isempty, toks));
    v = str2double(toks);
elseif ~isnumeric(v)
    error(sprintf('csdOptions:%s', name), '%s must be numbers (%s) or list text.', name, what);
end
v = reshape(double(v), 1, []);
if any(~isfinite(v)) || ~all(arrayfun(ok, v))
    error(sprintf('csdOptions:%s', name), '%s must be %s ("%s" given).', name, what, strjoin(compose("%g", v), ", "));
end
end
