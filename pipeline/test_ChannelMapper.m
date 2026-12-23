function test_ChannelMapper()
%test_ChannelMapper  Verification suite for the channel mapper.
%   Covers ChannelMap (parsing vendor rows, mating connector faces,
%   resolving a probe -> package -> headstage -> recording-row chain, text
%   and Kilosort4 export), HardwareBank (the shipped pipeline/hardware
%   bank, saving entries, saved mappings) and ChannelMapperApp, headless,
%   and the name and notes ProbeDesignerApp gives a second probe.
%   The golden checks: NeuroNexus H32 + Intan RHD2132 reproduces
%   probeinterface's H32>RHD2132 pathway (G1), H64LP + RHD2164 reproduces
%   H64LP_4x16lin_probemap.json (G2), and H16 + the 16-channel RHD2132
%   gives the rule-derived map (G3). No Python is needed.
%   The reference files are the suite's own copies in
%   pipeline/testdata/channelmapper (the H32_A1x32_RHD2132 example mapping
%   and the H64LP probe map as the mapper writes them, kcoords = shanks), so
%   editing the lab's files in pipeline/hardware and pipeline/probes, as the
%   app saves there, does not change what the suite checks against.
%
%   Usage:  test_ChannelMapper

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('ChannelMapper_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
mkdir(root);
g = 'ChannelMapperApp';
restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU> preferences in a temporary file, never the user's
cleanup = onCleanup(@() removeRoot(root));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end

hwFolder = HardwareBank.defaultFolder();
bank = HardwareBank(hwFolder);
G1 = [16 17 18 20 21 22 31 30 29 27 26 25 24 28 23 19 12 8 3 7 6 5 4 2 1 0 9 10 11 13 14 15];
G3 = [16 18 19 23 20 21 22 17 14 9 10 11 8 12 13 15];
refDir = fullfile(here, 'testdata', 'channelmapper');
ref64 = readJsonFile(fullfile(refDir, 'H64LP_4x16lin_probemap.json'));

%% ---- 1. parseRow / faceFromRows ------------------------------------------------
fprintf('\n== 1. parseRow ==\n');
t = ChannelMap.parseRow("GUIDE REF1 18 27 28 29 17 30 31 32 1 2 3 16 4 5 6 15 GND GUIDE", 20);
check(numel(t) == 20 && t(1) == "GUIDE" && t(2) == "REF1" && t(3) == "18" && t(19) == "GND", ...
    "an H32 row parses to 20 canonical cells");
t = ChannelMap.parseRow("G R x in12 09 o R2 - NC", 9);
check(isequal(t, ["GND" "REF" "NC" "12" "9" "GUIDE" "REF2" "NC" "NC"]), ...
    "aliases: G, R, x, in12, 09, o, R2, -, NC");
check(errId(@() ChannelMap.parseRow("1 2 3", 4)) == "ChannelMap:BadRow", "a wrong cell count is ChannelMap:BadRow");
check(errId(@() ChannelMap.parseRow("1 Q7 3")) == "ChannelMap:BadRow", "an unknown token is ChannelMap:BadRow");
full = ChannelMap.faceFromRows(["REF1 18 27 28 29 17 30 31 32 1 2 3 16 4 5 6 15 GND"; ...
    "GND 20 21 22 23 19 24 25 26 7 8 9 14 10 11 12 13 REF2"], Id="main", Gender="male", ...
    Connector="omnetics-nano-36", Size=[2 20], Guides=[1 1; 1 20; 2 1; 2 20]);
check(isequal(full.Cells, bank.get("neuronexus/H32").Faces(1).Cells), ...
    "rows that leave out the guide posts get them back from the connector");

%% ---- 2. the shipped bank ---------------------------------------------------------
fprintf('\n== 2. HardwareBank ==\n');
E = bank.Entries;
bad = E(arrayfun(@(e) ~isempty(e.Problems), E));
check(isempty(bad), sprintf("every shipped entry is clean (%d entries)%s", numel(E), ...
    strjoin(arrayfun(@(e) newline + "      " + e.Id + ": " + strjoin(e.Problems, "; "), bad, 'UniformOutput', false), "")));
check(numel(unique([E.Id])) == numel(E), "ids are unique");
check(all(ismember(["connector" "headstage" "package" "probe" "mapping"], [E.Kind])), ...
    "the bank has connectors, headstages, packages, probes and a mapping");
conn = bank.list("connector");
okFaces = true; okHs = true; okPkg = true;
for e = [bank.list("headstage"); bank.list("package")]'
    for f = e.Faces'
        c = conn([conn.Name] == f.Connector);
        okFaces = okFaces && isscalar(c) && isequal(size(f.Cells), [c.Rows c.Cols]);
    end
    v = arrayfun(@(f) str2double(f.Cells(:)), e.Faces, 'UniformOutput', false);
    v = vertcat(v{:});
    v = v(isfinite(v));
    if e.Kind == "headstage"
        okHs = okHs && numel(unique(v)) == numel(v) && numel(v) == e.Channels;
    else
        okPkg = okPkg && isequal(sort(v)', 1:e.Channels);
    end
end
check(okFaces, "every face has its connector's rows x columns");
check(okHs, "headstage channels are distinct and number channels");
check(okPkg, "package cells are exactly sites 1..channels");
P = bank.list("probe");
check(all(arrayfun(@(p) numel(p.Sites) == p.Channels && numel(p.X) == p.Channels && ...
    numel(p.Y) == p.Channels && numel(p.Shank) == p.Channels, P)), "probe sites / x / y / shank all have channels entries");
M = bank.list("mapping");
okMap = true;
for e = M'
    try
        bank.chainFromMapping(e);
    catch
        okMap = false;
    end
end
check(okMap, "every shipped mapping's devices are in the bank");
check(isequal(bank.channelCounts("headstage", "intan"), [16 32 64]) && ...
    any(bank.manufacturers("probe") == "generic"), "channelCounts / manufacturers");
check(errId(@() bank.get("nobody/nothing")) == "HardwareBank:NotFound", "get of an unknown id is HardwareBank:NotFound");

% saveEntry round trip in a scratch bank: one face of one row, one-site probe
sb = fullfile(root, 'bank');
mkdir(fullfile(sb, 'connectors'));
tb = HardwareBank(sb);
tb.saveEntry(struct('schema', 'ephys-hardware/1', 'kind', 'connector', 'manufacturer', 'acme', ...
    'name', 'tiny-3', 'channels', 3, 'family', 'tiny-3', 'rows', 1, 'cols', 3, 'guides', [], ...
    'oneWay', true, 'pitchMm', 1, 'notes', '', 'source', ''));
hsRaw = struct('schema', 'ephys-hardware/1', 'kind', 'headstage', 'manufacturer', 'Acme', 'name', 'One', ...
    'channels', 3, 'channelLabel', 'ch%d', 'hardwareChannels', [0 2], 'view', 'face on', ...
    'faces', {{struct('id', 'main', 'connector', 'tiny-3', 'gender', 'female', 'rows', {{'0 1 2'}})}}, ...
    'notes', '', 'source', '');
file = tb.saveEntry(hsRaw);
txt = fileread(file);
e1 = tb.get("acme/One");
check(~isempty(regexp(txt, '"faces":\s*\[', 'once')) && ~isempty(regexp(txt, '"rows":\s*\[', 'once')) && ...
    ~isempty(regexp(txt, '"hardwareChannels":\s*\[', 'once')), "a one-face, one-row entry is written with lists");
check(isscalar(e1.Faces) && isequal(e1.Faces.Cells, ["0" "1" "2"]) && isempty(e1.Problems) && ...
    endsWith(file, fullfile("headstages", "acme", "One.json")), ...
    "it reloads as one face of one row, under headstages/acme/");
check(errId(@() tb.saveEntry(hsRaw)) == "HardwareBank:Exists", "saveEntry refuses to replace a file (Overwrite=false)");
tb.saveEntry(hsRaw, Overwrite=true);
check(tb.has("acme/One"), "Overwrite=true replaces it");
prRaw = struct('schema', 'ephys-hardware/1', 'kind', 'probe', 'manufacturer', 'acme', 'name', 'dot', ...
    'channels', 1, 'shanks', 1, 'sites', 1, 'x', 0, 'y', 0, 'shank', 1, 'notes', '', 'source', '');
file = tb.saveEntry(prRaw);
check(~isempty(regexp(fileread(file), '"sites":\s*\[', 'once')) && tb.get("acme/dot").Sites == 1, ...
    "a one-site probe keeps its lists");
badPkg = struct('schema', 'ephys-hardware/1', 'kind', 'package', 'manufacturer', 'acme', 'name', 'Holes', ...
    'channels', 3, 'faces', {{struct('id', 'main', 'connector', 'tiny-3', 'gender', 'male', 'rows', {{'1 2 NC'}})}});
check(errId(@() tb.saveEntry(badPkg)) == "HardwareBank:Invalid", "an entry with problems is refused (HardwareBank:Invalid)");

%% ---- 3. mating ------------------------------------------------------------------
fprintf('\n== 3. mate ==\n');
h32 = bank.get("neuronexus/H32").Faces(1);
r32 = bank.get("intan/RHD2132-32ch").Faces(1);
h64 = bank.get("neuronexus/H64LP").Faces;
r64 = bank.get("intan/RHD2164-64ch").Faces;
h16 = bank.get("neuronexus/H16").Faces(1);
r16 = bank.get("intan/RHD2132-16ch").Faces(1);
pairsOk = true; safeOk = true; invOk = true;
for o = ChannelMap.Orientations
    for pr = {{h32, r32}, {h64(1), r64(1)}, {h64(2), r64(2)}, {h64(1), r64(2)}}
        a = pr{1}{1}; b = pr{1}{2};
        M = ChannelMap.mate(a, b, o);
        pairsOk = pairsOk && height(unique(M(:, {'DownRow', 'DownCol'}))) == numel(a.Cells);
        gnd = M.UpValue == "GND" | M.DownValue == "GND";
        ref = startsWith(M.UpValue, "REF") | startsWith(M.DownValue, "REF");
        safeOk = safeOk && all(M.UpValue(gnd) == M.DownValue(gnd)) && ...
            all(startsWith(M.UpValue(ref), "REF") & startsWith(M.DownValue(ref), "REF"));
        M2 = ChannelMap.mate(b, a, o);
        for k = 1:height(M)
            j = find(M2.UpRow == M.DownRow(k) & M2.UpCol == M.DownCol(k));
            invOk = invOk && isscalar(j) && M2.DownRow(j) == M.UpRow(k) && M2.DownCol(j) == M.UpCol(k);
        end
    end
end
check(pairsOk, "reference and rotated are bijections");
check(safeOk, "36-pin faces keep GND on GND and REF on REF in both orientations");
check(invOk, "mating back returns every cell to where it started");
p0 = ChannelMap.mateProblems(ChannelMap.mate(h32, r32, "reference"));
p1 = ChannelMap.mateProblems(ChannelMap.mate(h32, r32, "rotated"), Orientation="rotated");
p2 = ChannelMap.mateProblems(ChannelMap.mate(h16, r16, "rotated"), Orientation="rotated", OneWay=r16.OneWay);
check(isempty(p0) && isempty(p1), "H32 / RHD2132 has no problems either way");
check(r16.OneWay && ~isempty(p2) && any(contains(p2, "one way")) && any(contains(p2, "GUIDE")), ...
    "H16 / RHD2132-16ch rotated is reported (one way only, a guide post meets a pin)");
check(isequal(ChannelMap.defaultMates(h64, r64, "reference"), [1 1; 2 2]) && ...
    isequal(ChannelMap.defaultMates(h64, r64, "rotated"), [1 2; 2 1]), ...
    "defaultMates pairs top-top in reference and top-bottom rotated");
check(isequal(ChannelMap.defaultMates(h64, [r32; r32], "rotated", [1 2]), [1 1; 2 2]), ...
    "rotated keeps separate headstages in order");
check(errId(@() ChannelMap.mate(h32, r16)) == "ChannelMap:FamilyMismatch" && ...
    errId(@() ChannelMap.mate(h32, h32)) == "ChannelMap:GenderMismatch", "family and gender mismatches are errors");

%% ---- 4. G1: H32 -> RHD2132 ----------------------------------------------------------
fprintf('\n== 4. G1 ==\n');
R1 = ChannelMap.resolve(makeChain(bank, "generic/linear32", "neuronexus/H32", "intan/RHD2132-32ch"));
check(isequal(R1.Table.HardwareChannel', G1), "H32 + RHD2132 (reference) = probeinterface's H32>RHD2132");
check(isequal(R1.Table.RecordingRow0', G1) && isempty(R1.Problems) && R1.Trust == "verified", ...
    "in-order rows equal the hardware channels, no problems, trust verified");
R1n = ChannelMap.resolve(makeChain(bank, "", "neuronexus/H32", "intan/RHD2132-32ch"));
check(isequal(R1n.Table.HardwareChannel', G1) && all(isnan(R1n.Table.X)), "the same without a probe design (no geometry)");
mapFile = fullfile(refDir, 'H32_A1x32_RHD2132.json');
Rm = ChannelMap.resolve(bank.chainFromMapping(HardwareBank.normalize(readJsonFile(mapFile), mapFile)));
check(isequal(Rm.Table.HardwareChannel', G1), "the example mapping H32_A1x32_RHD2132 gives G1");
check(contains(ChannelMap.pathText(R1, 18), "in8") && contains(ChannelMap.pathText(R1, 18), "row 9 (1-based) / 8 (0-based)") && ...
    contains(ChannelMap.pathText(R1, 18), "top:2") && contains(ChannelMap.pathText(R1, 18), "top:17"), ...
    "pathText: site 18 -> H32 top:2 -> RHD2132 top:17 -> in8 -> row 9 / 8");

%% ---- 5. G2: H64LP -> RHD2164, exported ------------------------------------------------
fprintf('\n== 5. G2 ==\n');
c2 = makeChain(bank, "neuronexus/A4x16-Poly2-5mm-20s-lin-160", "neuronexus/H64LP", "intan/RHD2164-64ch");
R2 = ChannelMap.resolve(c2);
f2 = fullfile(root, 'H64LP_export.json');
[pf, sc] = ChannelMap.exportKS4(R2, f2);
w = readJsonFile(pf);
check(isequal(w.chanMap(:), ref64.chanMap(:)), "H64LP + RHD2164 chanMap = the reference H64LP_4x16lin_probemap.json, site by site");
check(isequal(w.xc(:), ref64.xc(:)) && isequal(w.yc(:), ref64.yc(:)) && isequal(w.kcoords(:), ref64.kcoords(:)) && w.n_chan == 64, ...
    "xc / yc / kcoords / n_chan equal the reference file");
check(R2.Trust == "verified" && isempty(R2.Problems), "trust verified, no problems");
c2r = makeChain(bank, "neuronexus/A4x16-Poly2-5mm-20s-lin-160", "neuronexus/H64LP", "intan/RHD2164-64ch", Orientation="rotated");
R2r = ChannelMap.resolve(c2r);
check(~isequal(R2r.Table.RecordingRow0, R2.Table.RecordingRow0) && isequal(sort(R2r.Table.RecordingRow0), (0:63)') && ...
    isempty(R2r.Problems) && R2r.Trust == "unverified", "rotated: other rows, the same set, no problems, unverified");
check(isequal([c2r.mates.To], ["headstage[1]:bottom" "headstage[1]:top"]), "rotated pairs top with bottom");

%% ---- 6. G3: H16 -> RHD2132 16-channel ---------------------------------------------
fprintf('\n== 6. G3 ==\n');
c3 = makeChain(bank, "generic/linear16", "neuronexus/H16", "intan/RHD2132-16ch");
R3 = ChannelMap.resolve(c3);
check(isequal(R3.Table.HardwareChannel', G3) && isequal(R3.Table.RecordingRow0', G3 - 8) && R3.Trust == "rule-derived", ...
    "H16 + RHD2132-16ch: channels 8..23, rows 0..15 in order, rule-derived");
c3.channelNumbers = 8:23;
check(isequal(ChannelMap.resolve(c3).Table.RecordingRow0', G3 - 8), "a dataset recording 8..23 gives the same rows");
c3.channelNumbers = setdiff(8:23, 10);
T3 = ChannelMap.resolve(c3).Table;
s10 = find(G3 == 10);
want = G3 - 8 - (G3 > 10);
want(s10) = NaN;
check(isnan(T3.RecordingRow0(s10)) && T3.Flag(s10) == "not recorded" && isequaln(T3.RecordingRow0', want), ...
    "channel 10 missing: its site is not recorded, later rows shift by one");

%% ---- 7. two headstages ----------------------------------------------------------------
fprintf('\n== 7. Two headstages ==\n');
c7 = makeChain(bank, "neuronexus/A4x16-Poly2-5mm-20s-lin-160", "neuronexus/H64LP", ["intan/RHD2132-32ch" "intan/RHD2132-32ch"], Offsets=[0 32]);
R7 = ChannelMap.resolve(c7);
check(isequal([c7.mates.To], ["headstage[1]:main" "headstage[2]:main"]), "H64LP top and bottom go to the two headstages");
check(isequal(sort(R7.Table.RecordingRow0), (0:63)') && isempty(R7.Problems) && R7.Trust == "rule-derived" && R7.NChan == 64, ...
    "offsets 0 and 32: 64 distinct rows 0..63, no problems, rule-derived");
c7.headstages(2).ChannelOffset = 0;
R7b = ChannelMap.resolve(c7);
check(any(contains(R7b.Problems, "share hardware channels")) && any(contains(R7b.Problems, "all land on")), ...
    "without an offset the shared channels are reported");

% recorded channels no headstage has
c8 = makeChain(bank, "generic/linear32", "neuronexus/H32", "intan/RHD2132-32ch");
c8.channelNumbers = 1:32;
p8 = ChannelMap.resolve(c8).Problems;
check(isscalar(p8) && contains(p8, "no headstage here has (32)") && contains(p8, "some they have (0)"), ...
    "a list numbered from 1 is a problem: it has channel 32 and lacks channel 0");
c8.channelNumbers = 1:31;
p8 = ChannelMap.resolve(c8).Problems;
c8.channelNumbers = 0:63;
check(isempty(p8) && isempty(ChannelMap.resolve(c8).Problems), ...
    "a channel switched off, or a second probe's channels in the recording, are not");

% two ports with a channel switched off (A-010): the reader numbers by position, 0..62
fullA = compose("A-%03d", 0:31);
fullB = compose("B-%03d", 0:31);
portGap = [fullA([1:10 12:32]), fullB];
[nums, why] = ChannelMap.portNumbers(0:62, portGap, 0:31, [0 32]);
c7.headstages(2).ChannelOffset = 32;
c7.channelNumbers = nums;
Rp = ChannelMap.resolve(c7);
check(why == "" && isequal(nums, [0:9 11:63]) && isempty(Rp.Problems) && ...
    Rp.Table.RecordingRow0(Rp.Table.HardwareChannel == 11) == 10 && ...
    Rp.Table.RecordingRow0(Rp.Table.HardwareChannel == 63) == 62 && ...
    isnan(Rp.Table.RecordingRow0(Rp.Table.HardwareChannel == 10)), ...
    "portNumbers: two ports, A-010 off: hardware 11 is row 10 and 10 is not recorded");
c7.channelNumbers = [];
check(isequal(ChannelMap.portNumbers(0:62, [fullA, fullB([1:10 12:32])], 0:31, 0), [0:41 43:63]), ...
    "with one headstage chosen, a port after a whole one counts on from it");
[nums, why] = ChannelMap.portNumbers(0:62, portGap, 0:31, 0);
check(isempty(nums) && contains(why, "How many to 2"), "but not after a port with a channel off: refused, with the reason");
check(isequal(ChannelMap.portNumbers(0:63, [fullA, fullB], 0:31, [0 32]), 0:63) && ...
    isequal(ChannelMap.portNumbers(0:63, [fullA, fullB], 0:31, 0), 0:63) && ...
    isequal(ChannelMap.portNumbers([0:9 11:31], fullA([1:10 12:32]), 0:31, 0), [0:9 11:31]) && ...
    isequal(ChannelMap.portNumbers(100:162, portGap, 0:31, [0 32]), 100:162), ...
    "whole ports, one port and numbers the recording gives itself stay as they are");

%% ---- 8. export ---------------------------------------------------------------------
fprintf('\n== 8. exportKS4 ==\n');
check(isempty(probeMapProblems(pf)), "the exported probe passes probeMapProblems");
s = readJsonFile(sc);
check(isfile(sc) && endsWith(sc, "H64LP_export.chanmap.json") && s.schema == "ephys-channel-map/1" && ...
    DatasetTracker.classifyJson(s) ~= "probe" && ~isfield(s, 'chanMap'), "the sidecar is written and is not taken for a probe");
check(contains(w.notes, "neuronexus/H64LP") && contains(w.notes, "verified"), "notes carry the chain and its trust");
one = makeChain(bank, "generic/linear32", "neuronexus/H32", "intan/RHD2132-32ch");
one.probe.Sites = 18; one.probe.X = 0; one.probe.Y = 0; one.probe.Shank = 1;
pf1 = ChannelMap.exportKS4(ChannelMap.resolve(one), fullfile(root, 'one.json'), Sidecar=false);
check(~isempty(regexp(fileread(pf1), '"chanMap":\s*\[', 'once')) && ~isfile(ChannelMap.sidecarFile(pf1)), ...
    "a one-site chain writes chanMap as a list (and no sidecar when asked)");
cg = makeChain(bank, "generic/linear32", "neuronexus/H32", "intan/RHD2132-32ch");
cg.package.Faces(1) = ChannelMap.faceFromRows(["GUIDE REF1 GND 27 28 29 17 30 31 32 1 2 3 16 4 5 6 15 18 GUIDE"; ...
    "GUIDE GND 20 21 22 23 19 24 25 26 7 8 9 14 10 11 12 13 REF2 GUIDE"], Id="main", Gender="male", Connector="omnetics-nano-36");
Rg = ChannelMap.resolve(cg);
check(Rg.Table.Flag(18) == "GND" && isnan(Rg.Table.RecordingRow0(18)) && any(contains(Rg.Problems, "Site 18 lands on GND")), ...
    "a site wired to GND is flagged and reported");
check(errId(@() ChannelMap.exportKS4(Rg, fullfile(root, 'gnd.json'), DropUnmapped=false)) == "ChannelMap:Unmapped", ...
    "DropUnmapped=false refuses it (ChannelMap:Unmapped)");
pfg = ChannelMap.exportKS4(Rg, fullfile(root, 'gnd.json'));
wg = readJsonFile(pfg);
check(numel(wg.chanMap) == 31 && contains(wg.notes, "left out: sites 18 (GND)"), "DropUnmapped leaves it out and says so");
check(errId(@() ChannelMap.exportKS4(R1n, fullfile(root, 'nogeo.json'))) == "ChannelMap:NoGeometry", ...
    "exporting without a probe design is ChannelMap:NoGeometry");

%% ---- 8b. kcoords -----------------------------------------------------------------------
fprintf('\n== 8b. kcoords ==\n');
check(isequal(R2.Table.KCoord, R2.Table.Shank) && ~R2.KCoordsEdited && all(isnan(R1n.Table.KCoord)), ...
    "kcoords are the shanks by default (NaN without a probe design)");
kGroups = 1 + (R2.Table.Shank > 2);
ck = c2;
ck.kcoords = kGroups;
Rk = ChannelMap.resolve(ck);
check(isequal(Rk.Table.KCoord, kGroups) && Rk.KCoordsEdited && isempty(Rk.Problems) && ...
    isequal(Rk.Table.RecordingRow0, R2.Table.RecordingRow0), "chain.kcoords sets each site's group; the rows stay");
pk = ChannelMap.exportKS4(Rk, fullfile(root, 'kc.json'));
wk = readJsonFile(pk);
check(isequal(wk.kcoords(:), kGroups) && isequal(wk.chanMap(:), w.chanMap(:)) && contains(wk.notes, "kcoords set by hand") && ...
    isempty(probeMapProblems(pk)), "the export writes them and says so in the notes");
ck.kcoords = [1; 2];
Rbad = ChannelMap.resolve(ck);
check(isequal(Rbad.Table.KCoord, R2.Table.Shank) && ~Rbad.KCoordsEdited && any(contains(Rbad.Problems, "2 values for 64 sites")), ...
    "a list of the wrong length is not used, and is reported");
ck.kcoords = repmat(1.5, 64, 1);
check(any(contains(ChannelMap.resolve(ck).Problems, "whole numbers")), "nor is one that is not whole numbers");

%% ---- 9. toText -------------------------------------------------------------------------
fprintf('\n== 9. toText ==\n');
tsv = ChannelMap.toText(Rg.Table);
L = splitlines(strip(tsv, 'right', newline));
check(numel(L) == height(Rg.Table) + 1 && startsWith(L(1), "Site" + char(9)), "TSV: a header and one line per site");
f18 = split(L(19), char(9));
check(f18(1) == "18" && f18(Rg.Table.Properties.VariableNames == "RecordingRow0") == "", "NaN is written as an empty cell");
check(numel(splitlines(strip(ChannelMap.toText(Rg.Table, Format="markdown"), 'right', newline))) == height(Rg.Table) + 2 && ...
    numel(splitlines(strip(ChannelMap.toText(Rg.Table, Format="csv"), 'right', newline))) == height(Rg.Table) + 1, ...
    "Markdown and CSV line counts");
Lc = splitlines(ChannelMap.toText(R1.Table, SortBy="channel"));
check(startsWith(Lc(2), "26" + char(9)), "SortBy channel starts with the site on row 0 (site 26)");
chanMap = []; site = []; kcoords = []; %#ok<NASGU>
eval(ChannelMap.toText(Rg.Table, Format="matlab"));
check(isequaln(chanMap, Rg.Table.RecordingRow0') && isequal(site, 1:32) && isequal(kcoords, Rg.Table.KCoord'), ...
    "the MATLAB text evaluates to the 0-based chanMap and the kcoords");

%% ---- 10. saved mappings ---------------------------------------------------------------
fprintf('\n== 10. Saved mappings ==\n');
mb = fullfile(root, 'bank2');
copyfile(hwFolder, mb);
bank2 = HardwareBank(mb);
c10 = c7;
c10.headstages(2).ChannelOffset = 32;
c10.channelNumbers = 0:63;
c10.rowsMode = "custom";
R10 = ChannelMap.resolve(c10);
bank2.saveEntry(ChannelMap.mappingStruct(R10, Name="two heads", Notes="round trip"));
e10 = bank2.get("two_heads");
R10b = ChannelMap.resolve(bank2.chainFromMapping(e10));
check(isequaln(R10b.Table, R10.Table) && R10b.Summary == R10.Summary, "a saved mapping reloads to the same result");
check(isequal(e10.Mapping.Result.RecordingRow0, R10.Table.RecordingRow0) && e10.Mapping.RowsMode == "custom" && ...
    isequal(e10.Mapping.ChannelNumbers', 0:63) && e10.Notes == "round trip", "its result, rows mode, channel list and notes are kept");
check(errId(@() bank2.saveEntry(ChannelMap.mappingStruct(R10, Name="two heads"))) == "HardwareBank:Exists", ...
    "saving it again needs Overwrite");
bank2.saveEntry(ChannelMap.mappingStruct(Rk, Name="kc map"));
ek = bank2.get("kc_map");
Rkb = ChannelMap.resolve(bank2.chainFromMapping(ek));
check(isequal(ek.Mapping.KCoords, kGroups) && isequal(Rkb.Table.KCoord, kGroups) && Rkb.KCoordsEdited && ...
    isempty(e10.Mapping.KCoords) && ~R10b.KCoordsEdited, "a saved mapping keeps kcoords set by hand, and none when they are the shanks");

%% ---- 11. ChannelMapperApp, headless -------------------------------------------------
fprintf('\n== 11. ChannelMapperApp ==\n');
gb = fullfile(root, 'bank3');
copyfile(hwFolder, gb);
m = ChannelMapperApp(BankFolder=gb);
check(isvalid(m.Fig) && m.MappingName == "H32_A1x32_RHD2132" && isempty(m.App), ...
    "standalone, with no remembered chain it opens the bank's first mapping");
check(m.Fig.Visible == "on" && ~m.Splash.isActive() && m.Splash.Window == "" ...
    && isequal(m.Splash.History.Step.', ["bank" "window" "chain" "show"]), ...
    "built hidden and shown at the end; under -batch without the splash window");
m.selectProbe("generic/linear32");
m.selectPackage("neuronexus/H32");
m.selectHeadstage("intan/RHD2132-32ch");
check(isequal(m.Result.Table.HardwareChannel', G1) && m.HeadstageCount == 1, "selectProbe / selectPackage / selectHeadstage give G1");
m.onFaceClick("package:main", struct('IntersectionPoint', [3 1 0]));
s1 = selState(m);
check(m.Selection.site == 18 && isequal(m.ResultTable.Selection, find(m.ResultOrder == find(m.Result.Table.Site == 18))) && ...
    contains(string(m.PathLabel.Text), "in8") && isequal(amberCount(m), [1 1]), ...
    "clicking H32 pin top:2 selects site 18: table row, amber pins on both faces, the path through in8");
check(isequal([m.SelMarker.XData m.SelMarker.YData], [m.Result.Table.X(18) m.Result.Table.Y(18)]), "the ring sits on site 18");
m.select("none");
row = find(m.ResultOrder == find(m.Result.Table.Site == 18));
m.onResultRowSelected(struct('Indices', [row 1; row 2; row 3]));
check(isequal(selState(m), s1), "selecting its table row gives the same selection");
m.select("none");
m.onProbeClick(struct('IntersectionPoint', [m.Result.Table.X(18) + 3, m.Result.Table.Y(18) - 4, 0]));
check(isequal(selState(m), s1), "clicking next to it on the probe gives the same selection");
m.select("none");
m.onFaceClick("headstage[1]:main", struct('IntersectionPoint', [3, 2 + 1.7 + 1, 0]));
check(isequal(selState(m), s1), "clicking in8 on the (mirrored) headstage face selects site 18 too");
m.onFaceClick("package:main", struct('IntersectionPoint', [19 1 0]));
check(isnan(m.Selection.site) && contains(string(m.PathLabel.Text), "GND") && contains(string(m.PathLabel.Text), "meets") && ...
    isequal(amberCount(m), [1 1]) && isempty(m.ResultTable.Selection), "a GND pin selects the pin and the pin it meets, no site");
m.setOrientation(1, "rotated");
check(~isequal(m.Result.Table.RecordingRow0', G1) && contains(string(m.ProblemsLabel.Text), "No problems") && ...
    isequal(m.ProblemsLabel.FontColor, [0 0.5 0]) && m.Result.Trust == "unverified", ...
    "rotated: other rows, still no problems (green), unverified");
m.setOrientation(1, "reference");
L = splitlines(strip(m.copyText("tsv"), 'right', newline));
check(numel(L) == 33 && contains(m.copyText("matlab"), "chanMap = ["), "copyText: TSV of 32 sites, MATLAB vectors");
m.selectProbe("neuronexus/A1x32-6mm-50-177");
pfG = fullfile(root, 'gui_probe.json');
[pfG, scG] = m.exportKS4(pfG);
check(isfile(pfG) && isfile(scG) && isempty(probeMapProblems(pfG)) && isequal(readJsonFile(pfG).chanMap', G1), ...
    "exportKS4 writes the probe and its sidecar without dialogs");
check(m.SaveToProbeFolderButton.Text == "Save to probe folder" && m.probeFolder() == string(fullfile(here, 'probes')), ...
    "standalone, with no pipeline app preference, Save to probe folder writes to pipeline/probes");
pfFolder = fullfile(root, 'pipeline_probes');
mkdir(pfFolder);
AppPrefs.setpref(EphysPipelineApp.PrefGroup, 'ProbeFolder', char(pfFolder));
check(m.probeFolder() == string(pfFolder), "standalone, it writes to the probe folder the pipeline app last used");
pfS = m.saveToProbeFolder("saved probe");
check(pfS == string(fullfile(pfFolder, 'saved_probe.json')) && isfile(ChannelMap.sidecarFile(pfS)) && ...
    isempty(probeMapProblems(pfS)) && isequal(readJsonFile(pfS).chanMap', G1), ...
    "saveToProbeFolder writes the probe and its sidecar there, under a file-safe name");
check(errId(@() m.saveToProbeFolder("saved probe")) == "ChannelMapperApp:Exists" && ...
    errId(@() m.saveToProbeFolder("x.chanmap")) == "ChannelMapperApp:BadName" && ...
    errId(@() m.saveToProbeFolder("x.ks4.json")) == "ChannelMapperApp:BadName", ...
    "it replaces a probe only when told to, and refuses a sidecar's name");
check(m.saveToProbeFolder("saved_probe.json", Overwrite=true) == pfS, "Overwrite=true replaces it (.json is dropped from the name)");
pfD = m.saveToProbeFolder(Folder=fullfile(root, 'new_probes'));
check(pfD == string(fullfile(root, 'new_probes', 'A1x32-6mm-50-177_H32_RHD2132-32ch.json')) && isfile(pfD), ...
    "with no name it takes the export's (design_package_headstage), and makes a missing folder");
AppPrefs.rmpref(EphysPipelineApp.PrefGroup, 'ProbeFolder');
fileM = m.saveMapping("gui test");
check(isfile(fileM) && m.MappingName == "gui_test" && m.Bank.has("gui_test"), "saveMapping writes mappings/gui_test.json");
m.selectPackage("neuronexus/H16");
check(m.HeadstageId == "intan/RHD2132-16ch" && isequal(m.Result.Table.HardwareChannel', G3), ...
    "choosing H16 brings the 16-channel RHD2132 (G3)");
check(m.MappingName == "" && contains(string(m.Fig.Name), "(unsaved)"), ...
    "another package is an unsaved mapping: Save mapping asks for a name and leaves gui_test alone");
m.loadMapping("gui_test");
check(m.PackageId == "neuronexus/H32" && m.ProbeId == "neuronexus/A1x32-6mm-50-177" && ...
    isequal(m.Result.Table.HardwareChannel', G1), "loadMapping brings the chain back");
m.loadMapping(scG);
check(m.PackageId == "neuronexus/H32" && isequal(m.Result.Table.RecordingRow0', G1), "loadMapping reads an export's sidecar");

% kcoords
T = m.Result.Table;
check(isequal(T.KCoord, T.Shank) && ~m.Result.KCoordsEdited && m.KCoordButtons(1).Enable == "on", ...
    "kcoords start as the shanks, and can be edited with a probe design");
m.setKCoords(17:32, 2);
T = m.Result.Table;
check(all(T.KCoord(T.Site <= 16) == 1) && all(T.KCoord(T.Site > 16) == 2) && m.Result.KCoordsEdited && ...
    contains(string(m.InfoLabel.Text), "kcoords set by hand"), "setKCoords puts sites 17-32 in group 2");
kc = find(string(m.ResultTable.Data.Properties.VariableNames) == "kcoords");
r5 = find(m.ResultOrder == find(T.Site == 5));
check(isequal(m.ResultTable.ColumnEditable, (1:width(m.ResultTable.Data)) == kc), "only the table's kcoords column is editable");
m.onResultEdited(struct('Indices', [r5 kc], 'NewData', 3, 'PreviousData', 1));
check(m.Result.Table.KCoord(T.Site == 5) == 3 && m.ResultTable.Data.kcoords(r5) == 3, "editing a kcoords cell sets that site's group");
m.onResultEdited(struct('Indices', [r5 kc], 'NewData', -1, 'PreviousData', 3));
check(m.Result.Table.KCoord(T.Site == 5) == 3 && contains(string(m.StatusLabel.Text), "whole numbers"), ...
    "a negative group is refused");
m.KCoordSitesField.Value = '5';
m.KCoordGroupField.Value = 1;
m.onSetKCoords("set");
check(m.Result.Table.KCoord(T.Site == 5) == 1, "Set puts the listed sites in the group");
check(errId(@() m.setKCoords(99, 1)) == "ChannelMapperApp:BadSite", "a site the design does not have is refused");
pfK = m.exportKS4(fullfile(root, 'gui_kc.json'));
wK = readJsonFile(pfK);
check(isequal(wK.kcoords(:), m.Result.Table.KCoord) && isempty(probeMapProblems(pfK)), "the export writes the edited kcoords");
m.saveMapping("gui kc");
m.onSetKCoords("shanks");
check(~m.Result.KCoordsEdited && isempty(m.KCoords), "By shank goes back to the shanks");
m.loadMapping("gui_kc");
check(m.Result.KCoordsEdited && isequal(m.Result.Table.KCoord, wK.kcoords(:)), "a saved mapping brings its kcoords back");
m.resetKCoords();
m.loadMapping(ChannelMap.sidecarFile(pfK));
check(isequal(m.Result.Table.KCoord, wK.kcoords(:)), "so does the export's sidecar");
m.KCoordGroupField.Value = 0;
m.onSetKCoords("one");
check(all(m.Result.Table.KCoord == 0), "All one group");
m.setKCoords("all", 1);
check(isempty(m.KCoords) && ~m.Result.KCoordsEdited, "groups equal to the shanks are the default again");
m.loadMapping("gui_kc");
m.selectProbe("generic/linear32");
check(~m.Result.KCoordsEdited && isempty(m.KCoords), "another probe design drops them");
m.selectProbe("");
check(m.KCoordButtons(1).Enable == "off" && ~any(m.ResultTable.ColumnEditable), "without a design they cannot be edited");
check(errId(@() m.saveToProbeFolder("nodesign", Folder=root)) == "ChannelMapperApp:NoProbe" && ~isfile(fullfile(root, 'nodesign.json')), ...
    "without a design Save to probe folder writes nothing");
m.loadMapping("gui_test");
m.setRows("custom", [0:15 17:31 16]);
check(m.Result.Table.RecordingRow0(m.Result.Table.HardwareChannel == 16) == 31 && ...
    m.Result.Table.RecordingRow0(m.Result.Table.HardwareChannel == 17) == 16, "setRows custom: rows follow the list");
m.setRows("in-order");
check(isequal(ChannelMapperApp.parseChannelList("0-3, 7 9:10"), [0 1 2 3 7 9 10]) && ...
    errId(@() ChannelMapperApp.parseChannelList("1-")) == "ChannelMapperApp:BadList", "parseChannelList");
m.selectPackage("neuronexus/H64LP");
m.selectHeadstage("intan/RHD2132-32ch", 2);
check(isequal(m.Offsets, [0 32]) && isequal(sort(m.Result.Table.RecordingRow0), (0:63)') && isempty(m.Result.Problems), ...
    "two RHD2132 on H64LP: offsets 0 and 32, rows 0..63");
m.onMateEdited(struct('Indices', [2 5], 'NewData', 0, 'PreviousData', 32));
check(any(contains(m.Result.Problems, "share hardware channels")), "editing the second offset to 0 is reported");
m.onMateEdited(struct('Indices', [2 5], 'NewData', 32, 'PreviousData', 0));
check(isempty(m.Result.Problems), "and setting it back clears it");

% the entry editor, through its public save path
ed = m.onNewEntry("headstage");
ed.Name.Value = 'HS-test';
ed.Manufacturer.Value = 'acme';
ed.Channels.Value = 16;
ed.Connector.Value = 'omnetics-nano-18';
ed.HardwareRange.Value = '8-23';
ed.RowsArea.Value = {'19 18 17 16 15 14 13 12'; 'REF 20 21 22 23 8 9 10 11 GND'};
m.editorRefresh();
check(contains(string(m.Editor.Check.Text), "Ready") && isequal(size(m.Editor.Faces(1).Cells), [2 10]), ...
    "the headstage editor parses pasted rows (guide posts put back) and is ready");
fileE = m.onEditorSave();
e = m.Bank.get("acme/HS-test");
check(isfile(fileE) && isequal(e.Faces(1).Cells, m.Bank.get("intan/RHD2132-16ch").Faces(1).Cells) && ...
    isequal(e.HardwareChannels', [8 23]) && m.HeadstageId == "acme/HS-test" && isempty(m.Editor), ...
    "Save to bank writes it, round trips, closes the editor and selects it");
ed = m.onNewEntry("probe");
ed.Name.Value = 'dot4';
ed.Manufacturer.Value = 'acme';
ed.GenDrop.Value = 'Linear';
ed.GenN.Value = 4;
ed.GenPitch.Value = 25;
m.editorGenerate();
check(height(m.Editor.Sites.Data) == 4 && m.Editor.Channels.Value == 4, "the probe editor generates sites");
m.editorImport("ks4", fullfile(refDir, 'H64LP_4x16lin_probemap.json'));
check(height(m.Editor.Sites.Data) == 64 && isequal(unique(m.Editor.Sites.Data.Shank)', 1:4) && ...
    contains(string(m.Editor.Notes.Value), "order"), "it imports a Kilosort4 probe (sites by order, shanks 1..4)");
m.editorGenerate();
m.onEditorSave();
check(m.Bank.has("acme/dot4") && m.ProbeId == "acme/dot4", "a generated probe design saves and is selected");
m.loadMapping("gui_kc");
m.setRows("custom", [0:9 11:31]);
close(m.Fig);
check(~isvalid(m) && AppPrefs.ispref(g, 'LastChain') && AppPrefs.ispref(g, 'BankFolder'), "closing the window deletes it and saves the preferences");
m2 = ChannelMapperApp();
check(m2.Bank.Folder == string(gb) && m2.PackageId == "neuronexus/H32" && m2.ProbeId == "neuronexus/A1x32-6mm-50-177" && ...
    isequal(m2.Result.Table.KCoord, wK.kcoords(:)), "reopened, it comes back on the same bank and chain, kcoords too");
check(m2.RowsMode == "custom" && isequal(m2.ChannelNumbers, [0:9 11:31]) && m2.MappingName == "gui_kc" && ...
    m2.Result.Table.RecordingRow0(m2.Result.Table.HardwareChannel == 11) == 10, "and with its recording rows");
delete(m2);
last = AppPrefs.getpref(g, 'LastChain');
AppPrefs.setpref(g, 'LastChain', rmfield(last, {'rowsMode', 'channelNumbers', 'dataset'}));
m3 = ChannelMapperApp();
check(m3.PackageId == "neuronexus/H32" && m3.RowsMode == "in-order" && m3.MappingName == "", ...
    "a chain remembered without its rows comes back as an unsaved mapping, rows in order");
delete(m3);

%% ---- 12. ChannelMapperApp: datasets, notes, banks, verified pins ----------------------
fprintf('\n== 12. Datasets, notes, banks, verified pins ==\n');
gb4 = fullfile(root, 'bank4');
copyfile(hwFolder, gb4);
m = ChannelMapperApp(BankFolder=gb4);
m.selectProbe("neuronexus/A1x32-6mm-50-177");
m.setRows("in-order");
m.saveMapping("noted", Notes="left cortex");
m.setRows("custom", [0:9 11:31]);
m.saveMapping("noted", Overwrite=true);
e = m.Bank.get("noted");
check(m.MappingName == "noted" && e.Notes == "left cortex" && isequal(e.Mapping.ChannelNumbers', [0:9 11:31]), ...
    "saving an opened mapping again keeps its notes");
m.saveMapping("noted", Overwrite=true, Notes="");
check(m.Bank.get("noted").Notes == "", "Notes="""" clears them");

m.selectPackage("neuronexus/H64LP");
m.selectHeadstage("intan/RHD2132-32ch", 2);
dPorts = struct('Name', "two ports", 'ChannelNumbers', 0:62, 'NativeNames', portGap);
ok = m.useDataset(dPorts);
T = m.Result.Table;
check(ok && m.RowsMode == "dataset" && m.DatasetName == "two ports" && T.RecordingRow0(T.HardwareChannel == 11) == 10 && ...
    T.Flag(T.HardwareChannel == 10) == "not recorded", "a two-port dataset with a channel off gives the right rows");
m.selectHeadstage("intan/RHD2164-64ch", 1);
m.setRows("in-order");
ok = m.useDataset(dPorts);
check(~ok && m.RowsMode == "in-order" && contains(string(m.StatusLabel.Text), "How many"), ...
    "with one headstage it is refused, the rows stay and the status says why");

notBank = fullfile(root, 'notbank');
mkdir(fullfile(notBank, 'probes'));
copyfile(fullfile(refDir, 'H64LP_4x16lin_probemap.json'), fullfile(notBank, 'probes'));
ok = m.useBank(notBank);
check(~ok && m.Bank.Folder == string(gb4) && contains(string(m.StatusLabel.Text), "No hardware files"), ...
    "a folder without hardware files is refused, the bank stays");
check(m.useBank(mb) && m.Bank.Folder == string(mb) && ~isempty(m.Result), "another bank is taken");
m.useBank(gb4);

m.selectProbe("neuronexus/A1x32-6mm-50-177");
check(m.PackageId == "neuronexus/H32" && m.Result.Trust == "verified", "H32 on RHD2132 is verified");
m.onEditEntry("package");
raw = m.editorEntry();
check(isequal(raw.verifiedHeadstages, {'intan/RHD2132-32ch'}), "the editor keeps verifiedHeadstages while the pins are unchanged");
ed = m.Editor;
ed.RowsArea.Value = strrep(ed.RowsArea.Value, 'REF1 18 27', 'REF1 27 18');
m.editorRefresh();
raw = m.editorEntry();
check(m.Editor.Faces(1).Cells(1, 3) == "27" && isempty(raw.verifiedHeadstages), "two pins swapped: it is no longer verified");
m.saveBankEntry(raw, true);
m.selectPackage("neuronexus/H32");
check(m.Result.Trust == "rule-derived", "nor is the chain once it is saved");
m.selectPackage("neuronexus/H64LP");
check(m.HeadstageId == "intan/RHD2164-64ch" && m.Result.Trust == "verified", "H64LP on RHD2164 is verified");
m.onEditEntry("headstage");
m.saveBankEntry(m.editorEntry(), true);
kept = isequal(m.Bank.get("neuronexus/H64LP").VerifiedHeadstages, "intan/RHD2164-64ch");
ed = m.Editor;
ed.RowsArea.Value = strrep(ed.RowsArea.Value, 'GND 46 44', 'GND 44 46');
m.editorRefresh();
m.saveBankEntry(m.editorEntry(), true);
m.selectHeadstage("intan/RHD2164-64ch", 1);
check(kept && isempty(m.Bank.get("neuronexus/H64LP").VerifiedHeadstages) && m.Result.Trust == "rule-derived", ...
    "a headstage saved with other pins is taken out of the packages it was verified with");
delete(m);

%% ---- 13. ProbeDesignerApp: a second probe's name and notes ----------------------------
fprintf('\n== 13. ProbeDesignerApp ==\n');
stub = struct('runProbeTool', @fakeProbeTool, 'ProbeFolderField', struct('Value', root), ...
    'defaultProbeFolder', @() root, 'refreshProbeList', @() []);
pd = ProbeDesignerApp(stub, 4);
press = @(b) b.ButtonPushedFcn(b, []);
pd.ManufacturerDrop.Items = {'neuronexus'};
pd.ProbeDrop.Items = {'A4x8', 'Poly3', 'broken'};
pd.ProbeDrop.Value = 'A4x8';
press(pd.FetchButton);
check(string(pd.NameField.Value) == "A4x8" && string(pd.NotesField.Value) == "neuronexus A4x8" && pd.SaveButton.Enable == "on", ...
    "Fetch fills the name and the notes");
pd.ProbeDrop.Value = 'Poly3';
press(pd.FetchButton);
check(isequal(pd.Built.xc, [0 50 100 50]) && string(pd.NameField.Value) == "Poly3" && ...
    string(pd.NotesField.Value) == "neuronexus Poly3", "a second Fetch replaces both with the new probe's");
press(pd.BuildButton);
check(string(pd.NameField.Value) == "linear16" && string(pd.NotesField.Value) == "", "so does a Build");
pd.NameField.Value = 'mine';
pd.ProbeDrop.Value = 'A4x8';
press(pd.FetchButton);
check(string(pd.NameField.Value) == "mine" && string(pd.NotesField.Value) == "neuronexus A4x8", "a name typed by hand stays");
pd.ProbeDrop.Value = 'broken';
press(pd.FetchButton);
check(pd.SaveButton.Enable == "off" && contains(string(pd.StatusLabel.Text), "no such probe"), ...
    "a failed Fetch turns Save off: the probe shown is not the one asked for");
pd.ProbeDrop.Value = 'A4x8';
press(pd.FetchButton);
check(pd.SaveButton.Enable == "on", "the next one that works turns it on");
delete(pd.Fig);

%% ---- geometry templates --------------------------------------------------------------
fprintf('\n== Templates ==\n');
S = ChannelMap.sitesFromTemplate("A4x8-5mm-50-200-177");
check(isequal(S{[1 8 2 9], {'X', 'Y'}}, [0 0; 0 50; 0 100; 200 0]) && isequal(S.Shank', repelem(1:4, 8)), ...
    "A4x8-5mm-50-200-177 matches probeinterface (1, 8, 2 up the shank; 200 um shanks)");
S = ChannelMap.sitesFromTemplate("A1x32-Poly3-10mm-50-177");
check(isequal(S{[17 2 31 11 10 23], {'X', 'Y'}}, [50 550; 0 500; 100 500; 50 0; 0 50; 100 50]), ...
    "A1x32-Poly3-10mm-50-177 matches probeinterface");
p = ChannelMap.parseDesignName("A2x16-10mm-100-500-177");
check(p.Template == "A2x16" && p.Pitch == 100 && p.ShankSpacing == 500 && ...
    ChannelMap.parseDesignName("A4x16-Poly2-5mm-20s-lin-160").Template == "", ...
    "design names: pitch and shank spacing; no template for a Poly2 variant");
S = ChannelMap.sitesFromTemplate("linear", N=4, Pitch=20, Shanks=2);
check(isequal(S.Site', 1:8) && isequal(S.Y', [0 20 40 60 0 20 40 60]) && isequal(S.X', [0 0 0 0 200 200 200 200]), ...
    "the linear generator");

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_ChannelMapper:Failed', '%d checks failed.', nFail);
end
end


function chain = makeChain(bank, probeId, packageId, headstageIds, opts)
%makeChain  A chain of bank entries with default mates.
arguments
    bank
    probeId (1,1) string
    packageId (1,1) string
    headstageIds (1,:) string
    opts.Orientation (1,1) string = "reference"
    opts.Offsets double = zeros(1, numel(headstageIds))
end
chain = struct();
chain.probe = [];
if probeId ~= ""
    chain.probe = bank.get(probeId);
end
chain.package = bank.get(packageId);
chain.adaptors = {};
hs = struct('Entry', {}, 'ChannelOffset', {});
down = ChannelMap.emptyFaces();
dev = [];
names = strings(0, 1);
for i = 1:numel(headstageIds)
    e = bank.get(headstageIds(i));
    hs(i) = struct('Entry', e, 'ChannelOffset', opts.Offsets(i));
    down = [down; e.Faces(:)]; %#ok<AGROW>
    dev = [dev, i + zeros(1, numel(e.Faces))]; %#ok<AGROW>
    names = [names; "headstage[" + i + "]:" + [e.Faces.Id]']; %#ok<AGROW>
end
chain.headstages = hs;
pairs = ChannelMap.defaultMates(chain.package.Faces, down, opts.Orientation, dev);
mates = struct('From', {}, 'To', {}, 'Orientation', {});
for k = 1:size(pairs, 1)
    mates(k) = struct('From', "package:" + chain.package.Faces(pairs(k, 1)).Id, ...
        'To', names(pairs(k, 2)), 'Orientation', opts.Orientation);
end
chain.mates = mates;
chain.channelNumbers = [];
chain.rowsMode = "in-order";
chain.dataset = "";
end


function s = selState(m)
%selState  What a selection shows: the site, the table row, the path, the ring.
s = {m.Selection.site, m.ResultTable.Selection, string(m.PathLabel.Text), [m.SelMarker.XData m.SelMarker.YData]};
end


function n = amberCount(m)
%amberCount  Amber cells on each drawn face that has any.
amber = ChannelMapperApp.Colors.selected;
n = zeros(1, 0);
for k = 1:numel(m.FaceDraw)
    c = nnz(all(abs(m.FaceDraw(k).Patch.FaceVertexCData - amber) < 1e-9, 2));
    if c > 0
        n(end + 1) = c; %#ok<AGROW>
    end
end
end


function out = fakeProbeTool(varargin)
%fakeProbeTool  Stands in for EphysPipelineApp.runProbeTool: writes a four-site probe, no Python.
xc = zeros(1, 4);
if varargin{1} == "get-library"
    name = varargin{3};
    if name == "broken"
        error('fakeProbeTool:NotFound', 'no such probe');
    end
    if name == "Poly3"
        xc = [0 50 100 50];
    end
    notes = char("neuronexus " + name);
    file = varargin{4};
else
    notes = char(readJsonFile(varargin{2}).notes);   % as probe_tool.py: the notes it is given
    file = varargin{3};
end
writeJsonFile(file, struct('notes', notes, 'chanMap', 0:3, 'xc', xc, 'yc', 0:50:150, 'kcoords', zeros(1, 4), 'n_chan', 4));
out = [];
end


function id = errId(fn)
%errId  The identifier of the error FN raises ("" when it does not).
id = "";
try
    fn();
catch ME
    id = string(ME.identifier);
end
end


function removeRoot(root)
try
    if isfolder(root)
        rmdir(root, 's');
    end
catch
end
end
