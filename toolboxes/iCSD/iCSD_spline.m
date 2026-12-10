function [CSD_cs, zs, Fcs] = iCSD_spline(y, el_pos, opts)
%iCSD_spline  iCSD via cubic splines with optional Gaussian smoothing.
%   [CSD_CS, ZS, FCS] = iCSD_spline(Y, EL_POS, Name,Value,...) computes the
%   inverse current source density (iCSD) from linear-probe LFP using cubic
%   splines, optionally followed by Gaussian smoothing.
%
%   Required Inputs
%   ----------------
%   Y        N×T double   Potential [V]. Rows correspond to EL_POS.
%   EL_POS   N×1 double   Electrode contact positions [mm] below the surface:
%                          positive and distinct; strictly increasing.
%                          If not, inputs are internally sorted. (Converted to [m] internally.)
%
%   Name-Value Options (numeric; SI units unless noted)
%   ---------------------------------------
%   gauss_sigma   scalar double   Gaussian std for smoothing [m]. Default = 0.1e-3.
%   cond          scalar double   Extracellular conductivity [S/m]. Default = 0.3.
%   cond_top      scalar double   Top-layer conductivity [S/m]. Default = cond.
%   diam          scalar double   Cylinder diameter [m]. Default = 0.5e-3.
%   filter_range  scalar double   Finite support for Gaussian [m]. Default = 5*gauss_sigma.
%                                 Ignored if gauss_sigma == 0.
%   num_out_zs    scalar integer  Number of spline grid points. Default = 50.
%
%   Outputs
%   ---------------------------------------
%   CSD_CS   M×T double   iCSD estimate on ZS [A/m^3].
%   ZS       1×M double   Spline grid positions [mm]: M = num_out_zs points
%                         from the surface (0, the spline's top node) to one
%                         mean spacing below the last contact.
%   FCS      (N+2)×(N+2) double   The F matrix of F_cubic_spline.
%
%   Example
%   ---------------------------------------
%   [CSD,zs] = iCSD_spline(Y, EL_POS, cond=0.35, gauss_sigma=0.2e-3);
%
%   Notes
%   ---------------------------------------
%   This function assumes EL_POS is provided in millimeters and converts to meters
%   internally to match SI units expected by the forward/inverse model routines.
%
%   adapted from CSDplotter toolbox
%
%   Changed 12/10/2026:
%   - cond_top defaults to cond (one medium), as in the other methods and
%     CSDplotter; before it defaulted to 0.3, so a call with another cond
%     and no cond_top modeled two media.
%   - EL_POS must be positive and distinct: a contact at the surface (0)
%     or two at one position used to give a zero-length spline segment,
%     whose 1/0 compute_Ematrixes replaced by 1; it is now an error.
%   - This help: the function's name, num_out_zs's default (50), ZS a row
%     and its extent, FCS a matrix.

arguments
    y double {mustBeReal, mustBeFinite, mustBeNonempty}
    el_pos (1,:) double {mustBeReal, mustBeFinite, mustBeNonempty}
    opts.gauss_sigma (1,1) double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0.1e-3
    opts.cond (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = 0.3
    opts.cond_top double {mustBeScalarOrEmpty, mustBeReal, mustBeFinite, mustBePositive} = [] % [] = cond (12/10/2026; was 0.3)
    opts.diam (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = 0.5e-3
    opts.filter_range (1,1) double {mustBeReal, mustBeFinite, mustBeNonnegative}
    opts.num_out_zs (1,1) double {mustBeReal, mustBeFinite, mustBePositive, mustBeInteger} = 50
end

if ~isfield(opts,'filter_range') || isempty(opts.filter_range)
    opts.filter_range = 5 * opts.gauss_sigma;
end
if isempty(opts.cond_top)
    opts.cond_top = opts.cond;
end

N = size(y,1);
if numel(el_pos) ~= N
    error('icsd:dimensionMismatch', 'Rows in Y (%d) must equal numel(EL_POS) (%d).', N, numel(el_pos));
end

% Convert electrode positions from mm to m
el_pos = el_pos * 1e-3;

% Ensure strictly increasing positions; if not, sort (and permute POT rows accordingly)
[el_pos, idx] = sort(el_pos(:), 'ascend');
y = y(idx, :);
el_pos = el_pos(:)';
if el_pos(1) <= 0 || any(diff(el_pos) <= 0) % (12/10/2026)
    error('icsd:elPosPositive', ...
        ['EL_POS must be positive and distinct: the spline''s top node is the surface at 0, so a contact at 0 ' ...
         'leaves a segment of zero length. Give the contacts'' depths below the surface (for example the ' ...
         'depths from the top contact plus one spacing).']);
end

% Core iCSD (cubic-spline) and optional Gaussian filtering
Fcs = F_cubic_spline(el_pos, opts.diam, opts.cond, opts.cond_top);
[zs, CSD_cs] = make_cubic_splines(el_pos, y, Fcs, num_out_zs=opts.num_out_zs);

if opts.gauss_sigma > 0
    [zs, CSD_cs] = gaussian_filtering(zs, CSD_cs, opts.gauss_sigma, opts.filter_range);
end

% Convert back to mm for output (positions only)
zs = zs * 1e3;
