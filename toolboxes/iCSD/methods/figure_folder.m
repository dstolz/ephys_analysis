function out = figure_folder()
%Creates the figure folder string: this_folder/figs. Creates the folder if
%it does not exist.
%
%Changed 12/10/2026: fileparts is asked for three outputs; it has no fourth
%(versn) since MATLAB R2011b, so this stopped with "Too many output
%arguments".

%Copyright 2005 Klas H. Pettersen under the General Public License,
%
%This program is free software; you can redistribute it and/or
%modify it under the terms of the GNU General Public License
%as published by the Free Software Foundation; either version 2
%of the License, or any later version.
%
%See: http://www.gnu.org/copyleft/gpl.html
[pathstr, name, ext] = fileparts(mfilename('fullpath')); %(12/10/2026; was [pathstr, name, ext, versn])
out = [pathstr filesep 'figs']; %folder in which figures are saved
if exist(out,'dir')==0; mkdir(out); end; %create folder if it doesn't exist