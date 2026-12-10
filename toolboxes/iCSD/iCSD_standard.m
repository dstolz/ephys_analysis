function [CSD,el_pos] = iCSD_standard(y,el_pos,b0,b1,cond,options)
%iCSD_standard  1-D current source density (CSD) from linear-probe LFP.
%   CSD = iCSD_standard(Y, EL_POS) computes a standard CSD estimate
%   by taking the discrete second spatial derivative of the potential
%   along a linear array and scaling by extracellular conductivity.
%
%   CSD = iCSD_standard(Y, EL_POS, B0, B1, COND) additionally allows
%   iCSD-style 3-point spatial smoothing with center/neighbor weights B0 and
%   B1. Set B1 = 0 to disable smoothing.
%
%
%   Inputs
%   ------
%   Y        N×T double
%       Potential (Volts). Rows = N electrode contacts; columns = time/trials.
%
%   EL_POS   N×1 double
%       Electrode depths/positions in mm. 
%
%   B0       scalar double  (default 0.54)
%       Center weight of the 3-point smoothing kernel.
%
%   B1       scalar double  (default 0.23; set to 0 to disable)
%       Neighbor weight of the smoothing kernel. Constraint: B0 + 2*B1 ~= 0
%       unless B1 == 0.
%
%   COND     scalar double  (default 0.3 S/m)
%       Extracellular conductivity; must be > 0.
%
%   Optional input
%   -------
%   applyVaknin  logical (default true)
%       If true, applies "Vaknin" boundary handling by duplicating the first
%       and last rows of Y before computing the derivative. Output CSD size
%       remains N×T (N = size(Y,1)); if false, it is (N-2)×T: the inner
%       contacts EL_POS(2:N-1).
%
%   Output
%   -------
%   CSD      N×T double ((N-2)×T when applyVaknin is false)
%       Current source density estimate in A/m^3. Multiply by 1e-3 for
%       uA/mm^3
%
%   EL_POS   N×1 double
%       The positions as given (all N, also when applyVaknin is false).
%
%   Method
%   ------
%   CSD = -COND * D1(N',H) * Ypad, where H = mean(diff(EL_POS)) in m. If
%   options.applyVaknin is true, Ypad is formed by duplicating the first and
%   last rows of Y and N' = N+2; otherwise Ypad == Y and N' = N. If B1 ~= 0,
%   the result is smoothed by S_general with weights [B1 B0 B1] without
%   changing the output size.
%
%   Requirements
%   ------------
%   - Helper functions D1 and S_general (from CSDplotter) must be on the path.
%   - size(Y,1) must equal numel(EL_POS). EL_POS should be approximately uniform.
%
%   Example
%   -------
%   % LFP is channels×time, depths z in mm:
%   CSD = iCSD_standard(LFP, z, 0.54, 0.23, 0.3);
%   % Disable smoothing:
%   CSD = iCSD_standard(LFP, z, 0.54, 0, 0.3);
%   imagesc(t, z, CSD); set(gca,'YDir','reverse'); xlabel('Time (s)'); ylabel('Depth (mm)'); colorbar
%
% modified from CSDplotter
%
% Changed 12/10/2026: H, the spacing of EL_POS (mm), is converted to m.
% Before, the spacing in mm went into the second difference unconverted,
% so the CSD came out 1e6 times too small for the A/m^3 stated above.
% This help: the CSD's size with applyVaknin false, the output EL_POS.

arguments
    y (:,:)  % channels x samples
    el_pos (:,1) double % electrode positions (mm)
    b0 (1,1) double {mustBePositive,mustBeFinite,mustBeNonempty} = 0.54 
    b1 (1,1) double {mustBeFinite,mustBeNonempty} = 0.23
    cond (1,1) double {mustBePositive,mustBeFinite,mustBeNonempty} = 0.3 % S/m
    options.applyVaknin (1,1) logical = true
end


if b0+2*b1 == 0 && b1~=0
    error('Singularity: b0+2*b1 cannot equal zero.');
end

% size, potential (m1 has to equal number of electrode contacts)
[nChs,~] = size(y);

% electrode 
N = length(el_pos);
h = mean(diff(el_pos))*1e-3; % mm -> m (12/10/2026; was mean(diff(el_pos)))

if nChs~=N
    error('Number of electrode contacts has to equal number of rows in potential matrix. Currently there are %d electrodes contacts, while the potential matrix has %d rows.', ...
        N,nChs)
end

% compute standard CSD with Vaknin el.
if options.applyVaknin
  y_(1,:) = y(1,:);
  y_(2:nChs+1,:)=y;
  y_(nChs+2,:)=y(nChs,:);
  y = y_; clear y_
end

CSD = -cond*D1(size(y,1),h)*y;

if b1~=0 %filter iCSD (does not change size of CSD matrix)
  [n1,n2]=size(CSD);            
  CSD_(1,:) = zeros(1,n2);   %add top and buttom row with zeros
  CSD_(n1+2,:)=zeros(1,n2);
  CSD_(2:n1+1,:)=CSD;        %CSD_ has n1+2 rows
  CSD = S_general(n1+2,b0,b1)*CSD_; % CSD has n1 rows
end

