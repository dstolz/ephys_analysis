function save_cached_matrix(full_filename, S)
%function save_cached_matrix(full_filename, S)
%
%Saves the fields of the struct S as the variables of the MAT-file
%full_filename (an inversion matrix of matrix_folder), safely when other
%MATLABs read or write the same file at the same time: the file is written
%under a temporary name in the same folder and then renamed, so a reader
%sees either no file or a whole one. The cache is optional: when the folder
%cannot be written, a folder has the file's name, or the rename fails,
%nothing is cached and nothing is raised. The callers (F_const,
%F_cubic_spline, F_delta) treat a file they cannot read, or whose matrix has
%the wrong size, as absent.
%
%Added 12/10/2026: the callers used to save straight to full_filename, so
%two MATLABs computing the same matrix could leave a half-written file, or
%stop with an error when the file was in use or the folder read-only.

[folder, name] = fileparts(full_filename);
[~, token] = fileparts(tempname);
tmp_filename = fullfile(folder, ['tmp_' token '_' name '.mat']);
try
  if exist(full_filename, 'dir'); error('icsd:cacheIsFolder', 'A folder has the name of the matrix file.'); end
  save(tmp_filename, '-struct', 'S');
  movefile(tmp_filename, full_filename, 'f');
catch
  try
    if exist(tmp_filename, 'file'); delete(tmp_filename); end
  catch
  end
end
