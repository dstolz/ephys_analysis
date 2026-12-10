% ephys_analysis: changed from the iCSD fork (https://github.com/dstolz/iCSD,
% commit 4be96da). The matrixes are kept in the folder ephys_analysis_iCSD of
% MATLAB's tempdir instead of methods/saved beside this file, so computing a
% CSD never writes into the repository (which may be read-only). Only the
% folder changed: the lines marked "ephys_analysis" below.
function out = matrix_folder()
%Creates the string (path) of the matrix folder which is used to store the
%inversion matrixes for the iCSD methods: tempdir/ephys_analysis_iCSD
%(ephys_analysis; was this_folder/methods/saved).
%Creates this folder if it does not exist.

%Copyright 2005 Klas H. Pettersen under the General Public License,
%
%This program is free software; you can redistribute it and/or
%modify it under the terms of the GNU General Public License
%as published by the Free Software Foundation; either version 2
%of the License, or any later version.
%
%See: http://www.gnu.org/copyleft/gpl.html

out = fullfile(tempdir, 'ephys_analysis_iCSD'); % ephys_analysis: was [pathstr filesep 'saved'], pathstr this file's folder
if exist(out,'dir')==0; mkdir(out); end; %create folder if it does not exist
