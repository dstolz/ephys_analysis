function file = saveBankEntry(obj, raw, overwrite)
%saveBankEntry  Save the editor's entry (editorEntry) to the bank (no dialogs).
%   A headstage that replaces one with other pins is taken out of the
%   verifiedHeadstages of the packages that list it: they were checked with
%   the pins it had. Errors as HardwareBank.saveEntry.
id = HardwareBank.entryId(raw.kind, HardwareBank.safeName(lower(string(raw.manufacturer))), HardwareBank.safeName(raw.name));
was = [];
if string(raw.kind) == "headstage" && obj.Bank.has(id)
    was = obj.Bank.get(id).Faces;
end
file = obj.Bank.saveEntry(raw, Overwrite=overwrite);
if isempty(was)
    return
end
now = obj.Bank.get(id).Faces;
if isequal([was.Id], [now.Id]) && isequal({was.Cells}, {now.Cells})
    return
end
for p = obj.Bank.list("package")'
    listed = p.VerifiedHeadstages == id;
    if any(listed)
        p.VerifiedHeadstages(listed) = [];
        try
            obj.Bank.saveEntry(p, Overwrite=true);
        catch ME
            warning('ChannelMapperApp:StillVerified', ...
                'The package %s still lists %s as verified, though its pins changed: %s', p.Id, id, ME.message);
        end
    end
end
end
