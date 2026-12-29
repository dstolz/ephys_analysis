function onCopyTableEdited(obj, evt)
%onCopyTableEdited  A Copy tick changed in the source sessions table.
%   Any row can be ticked, whatever its status.
row = evt.Indices(1);
if evt.Indices(2) ~= 1 || row > height(obj.CopySessions); return; end
obj.CopyTicked(row) = logical(evt.NewData);
obj.refreshCopyTable();
end
