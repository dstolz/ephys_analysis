function [CSD_cont, zs, CSD] = iCSD_step(pot, el_pos, opts)
%iCSD_step  Step iCSD (inverse CSD) with optional Gaussian smoothing.
%   [CSD_CONT, ZS, CSD] = iCSD_step(POT, EL_POS) computes the step iCSD
%   estimate CSD (A/m^3) from potentials POT (Volts) measured at positions
%   EL_POS (mm) along a linear probe. ZS and CSD_CONT provide the
%   piecewise-constant CSD sampled on a refined depth grid suitable for
%   plotting: the CSD of contact i is constant over [z_i - h/2, z_i + h/2]
%   (h the spacing), sampled at the centers of ceil(cont_points/N) equal
%   parts of that interval. With an odd number of parts, the contacts
%   themselves are grid points. There is no source above the surface (0):
%   a sample above it is 0.
%
%   [...] = iCSD_step(..., Name=Value) customizes behavior via name-value
%   options (use arguments syntax):
%       cond          - extracellular conductivity, S/m (default 0.3, >0)
%       cond_top      - top medium conductivity, S/m (default = cond).
%                       NOTE: this standalone implementation supports a
%                       homogeneous medium only (cond_top must equal cond).
%       diam          - column diameter, meters (default 0.5e-3, >0)
%       gauss_sigma   - Gaussian std for smoothing, meters (default  0.1e-3)
%       filter_range  - the smoothing kernel's full width, meters: it spans
%                       +-filter_range/2 (default = 5*gauss_sigma)
%       cont_points   - target number of points in refined depth grid used
%                       to render the step CSD (200 by default; the grid has
%                       N*ceil(cont_points/N) points)
%
%   Inputs
%   ------
%   POT     N×T double  (rows = contacts, cols = time or trials)
%   EL_POS  N×1 double  (mm; increasing, equally spaced within 1e-6 of the
%                       spacing)
%
%   Outputs
%   -------
%   CSD        N×T double      Step iCSD at contact centers (A/m^3)
%   ZS         1×M double      Refined depth grid (mm)
%   CSD_CONT   M×T double      Piecewise-constant (optionally smoothed) CSD
%                              on ZS (A/m^3)
%
%   Example
%   -------
%   [CSDc,zs,CSD] = iCSD_step(lfp, z, cond=0.3, diam=0.5e-3);
%
%   Notes
%   -----
%   - This implementation follows the step iCSD (Pettersen & Einevoll) for a
%     homogeneous medium. Two-layer media (cond_top ~= cond) are not handled.
%
%   Changed 12/10/2026:
%   - The refined grid samples each contact's interval at the centers of
%     its parts (z_i - h/2 + (k-1/2)*h/m). Before, it sampled from the top
%     edge (z_i - h/2 + (k-1)*h/m), so the sampled steps, and the smoothed
%     CSD, sat half a grid step above the contacts.
%   - A sample above the surface (ZS < 0, when the top contact is less than
%     h/2 deep) is 0, as F_const integrates the top step from 0.
%   - cond_top defaults to cond, as stated above. Before it defaulted to 0.3,
%     so a call with another cond and no cond_top stopped with the
%     two-layer error.
%   - This help: the function's name, EL_POS and ZS in mm, ZS a row,
%     filter_range the full width.

arguments
    pot double {mustBeReal, mustBeNonempty}
    el_pos double {mustBeReal, mustBeVector, mustBeNonempty}
    opts.cond (1,1) double {mustBePositive} = 0.3
    opts.cond_top double {mustBeScalarOrEmpty, mustBeNonnegative} = [] % [] = cond (12/10/2026; was 0.3)
    opts.diam (1,1) double {mustBePositive} = 0.5e-3
    opts.gauss_sigma (1,1) double {mustBeNonnegative} = 0.1e-3
    opts.filter_range (1,1) double {mustBeNonnegative} = 0
    opts.cont_points (1,1) double {mustBeInteger, mustBePositive} = 200
end
if isempty(opts.cond_top)
    opts.cond_top = opts.cond;
end

N = numel(el_pos);
[m1, ~] = size(pot);
if m1 ~= N
    error("Number of electrode contacts (%d) must equal rows in POT (%d).", N, m1)
end

% Monotonic increasing and (approximately) equally spaced check
if any(diff(el_pos) <= 0)
    error("EL_POS must be strictly increasing.")
end
h = mean(diff(el_pos));
if max(abs(diff(diff(el_pos)))) > 1e-6*abs(h)
    error("EL_POS must be (approximately) equally spaced.")
end

el_pos = el_pos * 1e-3; % mm -> m


if opts.cond_top ~= opts.cond
    % Original toolbox requires positive EL_POS when cond_top ~= cond.
    % This standalone solver currently supports only homogeneous media.
    error("Two-layer media not supported: require cond_top == cond for this function.")
end

% Gaussian filter setup
sigma = opts.gauss_sigma;                 % meters
filter_range = opts.filter_range;
if filter_range == 0
    filter_range = 5*sigma;
end

% compute step iCSD:
CSD = F_const(el_pos,opts.diam,opts.cond,opts.cond_top)^-1*pot;

% Make CSD continuous on a refined grid (cont_points)
le = length(el_pos);
h = el_pos(2)-el_pos(1);
mfactor = ceil(opts.cont_points/le);
minizs = ((1:mfactor)-0.5)*h/mfactor - h/2; % centers of the mfactor parts of [-h/2, h/2] (12/10/2026; was 0:h/mfactor:(mfactor-1)*h/mfactor from z1-h/2)
for i=1:size(CSD,1) % all rows
    zs((1:mfactor)+mfactor*(i-1)) = el_pos(1)+(i-1)*h+minizs;
    CSD_cont((1:mfactor)+mfactor*(i-1),:) = repmat(CSD(i,:),mfactor,1);
end
CSD_cont(zs < 0,:) = 0; % no source above the surface: F_const starts the top step at 0 (12/10/2026)

% Optional Gaussian smoothing along depth
if sigma > 0
  [zs,CSD_cont]=gaussian_filtering(zs,CSD_cont,opts.gauss_sigma,filter_range);
end
zs = zs * 1e3; % m -> mm
