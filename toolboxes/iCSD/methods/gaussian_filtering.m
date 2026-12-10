function [new_positions,gfiltered_CSD] = gaussian_filtering(positions,unfiltered_CSD,gauss_sigma,filter_range)
%function [new_positions, gfiltered_CSD]= ...
%gaussian_filtering(positions,unfiltered_CSD,gauss_sigma,filter_range)
%
%This function filters the CSD using a gaussian filter.
%
%positions:     The CSD positions
%unfiltered_CSD: The unfiltered CSD matrix
%gauss_sigma:   standard deviation of the gaussian
%filter_range:  the filter width, default: 5*gauss_sigma
%
%Changed 12/10/2026: the filter is sampled symmetrically about its center
%(0, +-step, +-2*step, ... within +-filter_range/2) and each output value is
%read where the filter is centered on it, half_length samples after the
%input. Before, the output was read at round(1.5*filter_length), up to one
%sample too late, so the filtered CSD moved by up to one position step
%toward the first position (the surface); and when filter_range/2 was not a
%whole number of steps, -filter_range/2:step:filter_range/2 missed 0 and the
%filter was lopsided. The filter's width (gauss_sigma, filter_range) and its
%normalization (sum 1) are unchanged.

%Copyright 2005 Klas H. Pettersen under the General Public License,
%
%This program is free software; you can redistribute it and/or
%modify it under the terms of the GNU General Public License
%as published by the Free Software Foundation; either version 2
%of the License, or any later version.
%
%See: http://www.gnu.org/copyleft/gpl.html

if nargin<4; filter_range = 5*gauss_sigma; end;

step = positions(2)-positions(1);
half_length = floor(filter_range/2/step + 1e-6); % samples on each side of the center (12/10/2026)
filter_positions = (-half_length:half_length)*step; % symmetric about 0 (12/10/2026; was -filter_range/2:step:filter_range/2)
gaussian_filter = 1/(gauss_sigma*sqrt(2*pi))*exp(-filter_positions.^2/(2*gauss_sigma^2));
filter_length = length(gaussian_filter);
[m,n]=size(unfiltered_CSD);
temp_CSD=zeros(m+2*filter_length,n);
temp_CSD(filter_length+1:filter_length+m,:)=unfiltered_CSD(:,:); % one filter length of zeros on each side
scaling_factor = sum(gaussian_filter);
temp_CSD = filter(gaussian_filter/scaling_factor,1,temp_CSD); % filter works such that the first filter_length positions are crap
gfiltered_CSD=temp_CSD(filter_length+half_length+1:filter_length+half_length+m,:); % first filter_length is the zeros added, the next half_length is the filter's delay (12/10/2026; was round(1.5*filter_length)+1:round(1.5*filter_length)+m)
new_positions = positions;