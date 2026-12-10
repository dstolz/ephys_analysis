function [out_zs,my_CSD] = make_cubic_splines(contact_positions,pot,Fcs,opts)
%MAKE_CUBIC_SPLINES  Construct iCSD on a spline grid from potentials.
%   [OUT_ZS, MY_CSD] = MAKE_CUBIC_SPLINES(CONTACT_POSITIONS, POT, FCS, Name,Value,...) 
%   builds cubic-spline polynomials segment-wise using the recursive-rule
%   matrices and evaluates them on a uniform grid.
%
%   Required Inputs
%   ----------------
%   CONTACT_POSITIONS   1×N double   Electrode contact positions [m], increasing.
%   POT                 N×T double    Measured potentials [V].
%   FCS                 (N+2)×(N+2)   Cubic-spline transform matrix.
%
%   Name-Value Options
%   -------------------
%   my_E0,my_E1,my_E2,my_E3  double   Recursive-rule matrices. If any is
%                                    omitted or empty, all are computed by
%                                    compute_Ematrixes(CONTACT_POSITIONS).
%   num_out_zs               integer  Number of output grid points. [200]
%
%   Outputs
%   -------
%   OUT_ZS   1×M double   Spline grid positions [m].
%   MY_CSD   M×T double   iCSD evaluated on OUT_ZS [A/m^3].

arguments
    contact_positions (1,:) double {mustBeReal, mustBeFinite, mustBeNonempty}
    pot double {mustBeReal, mustBeFinite, mustBeNonempty}
    Fcs double {mustBeReal, mustBeFinite}
    opts.my_E0 double = []
    opts.my_E1 double = []
    opts.my_E2 double = []
    opts.my_E3 double = []
    opts.num_out_zs (1,1) double {mustBeReal, mustBeFinite, mustBePositive, mustBeInteger} = 200
end

% Compute E matrices if any is missing
if isempty(opts.my_E0) || isempty(opts.my_E1) || isempty(opts.my_E2) || isempty(opts.my_E3)
    [E0,E1,E2,E3] = compute_Ematrixes(contact_positions);
else
    E0 = opts.my_E0; E1 = opts.my_E1; E2 = opts.my_E2; E3 = opts.my_E3;
end

% Cubic spline method
[N,num_of_timesteps] = size(pot);
cs_pot = zeros(N+2,num_of_timesteps);
cs_pot(2:N+1,:) = pot;                 % Phi_1 = Phi_{N+2} = 0

% Solve for coefficients (prefer \ to inv for stability)
CSD_coeff = Fcs \ cs_pot;

% Polynomial coefficients
A0 = E0*CSD_coeff;
A1 = E1*CSD_coeff;
A2 = E2*CSD_coeff;
A3 = E3*CSD_coeff;

h = mean(diff(contact_positions));
el_pos_with_ends = zeros(1,length(contact_positions)+2);
el_pos_with_ends(1) = 0;
el_pos_with_ends(2:N+1) = contact_positions(1:N);
el_pos_with_ends(N+2) = contact_positions(N)+h;

out_zs = linspace(el_pos_with_ends(1), el_pos_with_ends(N+2), opts.num_out_zs);

% Evaluate piecewise polynomials
my_CSD = zeros(opts.num_out_zs, num_of_timesteps);
i = 1;
for j = 1:numel(out_zs)
    while out_zs(j) > el_pos_with_ends(i+1) && i < N+1
        i = i + 1;
    end
    dz = out_zs(j) - el_pos_with_ends(i);
    my_CSD(j,:) = A0(i,:) + A1(i,:).*dz + A2(i,:).*dz.^2 + A3(i,:).*dz.^3;
end