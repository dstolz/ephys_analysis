function ok = useBank(obj, folder)
%useBank  Use the hardware bank in FOLDER (no dialogs).
%   OK is false, and the bank in use stays, when FOLDER holds no hardware
%   entry; the status line says so.
b = HardwareBank(folder);
ok = any(ismember(strsOf(b.Entries, 'Kind'), HardwareBank.Kinds));
if ~ok
    obj.setStatus("No hardware files in " + folder + "; the bank in use has not changed.", true);
    return
end
obj.Bank = b;
obj.refreshBank();
obj.onChainChanged("package");
end
