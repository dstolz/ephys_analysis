function [CSD, zs] = iCSD_delta(pot, el_pos, cond, cond_top, diam, b0, b1)
%ICSD_DELTA  iCSD via delta method with optional smoothing.
%   [CSD, zs] = ICSD_DELTA(POT, EL_POS, COND, COND_TOP, DIAM, B0, B1)
%   computes the inverse current source density using the delta method.
%   Optional smoothing is applied when B1 ~= 0 using S_general.
%
%   Inputs (numeric; SI units, but EL_POS in mm)
%   ---------------------------------------
%   POT       N×T double    Potential [V]. Rows correspond to EL_POS.
%   EL_POS    N×1 double    Electrode positions [mm], increasing and
%                           equally spaced (every step within 1% of the
%                           median step);
%                           positive when COND_TOP ~= COND.
%   COND      scalar double Extracellular conductivity [S/m] (>0). Default = 0.3.
%   COND_TOP  scalar double Top-layer conductivity [S/m] (>0). Default = COND.
%   DIAM      scalar double Cylinder diameter [m] (>0). Default = 0.5e-3.
%   B0        scalar double Filter coefficient. Default = 0.54.
%   B1        scalar double Filter coefficient. Default = 0.23 (B1 = 0: no filtering).
%
%   Outputs
%   ---------------------------------------
%   CSD       N×T double    iCSD estimate [A/m^3].
%   zs        N×1 double    Its positions, EL_POS [mm].
%
%   Requirements: F_delta, S_general (CSDplotter toolbox).
%
%   Changed 12/10/2026: EL_POS must be equally spaced (F_delta places the
%   sheets at EL_POS(1) + (j-1)*(EL_POS(2)-EL_POS(1)), so uneven positions
%   were silently replaced); this help: EL_POS in mm, the defaults of COND,
%   B0 and B1, the output zs.

arguments
    pot double {mustBeReal, mustBeFinite, mustBeNonempty}
    el_pos (:,1) double {mustBeReal, mustBeFinite, mustBeNonempty, mustBeNonnegative}
    cond (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = 0.3
    cond_top (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = cond
    diam (1,1) double {mustBeReal, mustBeFinite, mustBePositive} = 0.5e-3
    b0 (1,1) double {mustBeReal, mustBeFinite} = 0.54
    b1 (1,1) double {mustBeReal, mustBeFinite} = 0.23
end

nCh = size(pot,1);
if nCh ~= numel(el_pos)
    error('icsd:dimensionMismatch', 'Rows in y (%d) must equal numel(EL_POS) (%d).', nCh, numel(el_pos));
end

if b1 ~= 0 && (b0 + 2*b1) == 0
    error('icsd:singularity', 'Singularity: b0 + 2*b1 cannot equal zero when b1 ~= 0.');
end

if cond_top ~= cond && any(el_pos <= 0)
    error('icsd:elPosPositive', 'Electrode positions must be positive when COND_TOP ~= COND.');
end

steps = diff(el_pos); % (12/10/2026)
if any(steps <= 0) || any(abs(steps - median(steps)) > 0.01*median(steps))
    error('icsd:notEquallySpaced', 'EL_POS must increase in equal steps (within 1%%): the delta method places its sheets at EL_POS(1) + (j-1)*(EL_POS(2)-EL_POS(1)).');
end

el_pos = el_pos * 1e-3; % mm -> m

% compute delta iCSD:
CSD = F_delta(el_pos,diam,cond,cond_top)^-1*pot;

if b1~=0 %filter iCSD
  [n1,n2]=size(CSD);
  CSD_add(1,:) = zeros(1,n2);   %add top and buttom row with zeros
  CSD_add(n1+2,:)=zeros(1,n2);
  CSD_add(2:n1+1,:)=CSD;        %CSD_add has n1+2 rows
  CSD = S_general(n1+2,b0,b1)*CSD_add; % CSD has n1 rows
end

zs = el_pos * 1e3; % m -> mm
