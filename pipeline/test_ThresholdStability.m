classdef test_ThresholdStability < matlab.unittest.TestCase
    %test_ThresholdStability  How steady the detection threshold was (thresholdStability, plotThresholdStability).
    %   On a chunkThreshold struct with round numbers: the median, smallest,
    %   largest and relative range per channel, the flag and its limit, the
    %   degenerate chunks left out and counted, one threshold for the whole
    %   recording (range 0, said so), the channel numbers and names, what is
    %   refused. On a recording whose first channel gets four times as noisy
    %   halfway: the spikes file and detectSpikes' INFO give what INFO holds.
    %   The figure, never shown: three plots with their units, the steps
    %   drawn to the end of the last chunk, flagged channels thick, a short
    %   legend for many channels, one chunk, no usable channel, no noise.
    %
    %   Usage:  runtests("test_ThresholdStability")

    methods (Test)
        function statisticsPerChannel(tc)
            T = thresholdStability(chunks());
            tc.verifyEqual(T.Channel, (1:4).');
            tc.verifyEqual(T.Name, ["ch1"; "ch2"; "ch3"; "ch4"]);
            tc.verifyEqual([T.ThresholdMedian T.ThresholdMin T.ThresholdMax], ...
                [20 20 20; 30 20 40; 22 20 24; NaN NaN NaN], "channel 3 without its degenerate chunk, channel 4 has none left");
            tc.verifyEqual(T.ThresholdRelRange, [0; 2/3; 4/22; NaN], 'AbsTol', 1e-12);
            tc.verifyEqual([T.NoiseMedian T.NoiseMin T.NoiseMax], [5 5 5; 7.5 5 10; 5.5 5 6; NaN NaN NaN]);
            tc.verifyEqual(T.NoiseRelRange, [0; 2/3; 1/5.5; NaN], 'AbsTol', 1e-12);
            tc.verifyEqual([T.RateMedian T.RateMin T.RateMax], [1.5 1 3; 0 0 4; 2 1 3; NaN NaN NaN], ...
                "the degenerate chunk's rate of 0 is no rate");
            tc.verifyEqual(T.NumChunks, [4; 4; 4; 4]);
            tc.verifyEqual(T.NumDegenerate, [0; 0; 1; 4]);
            tc.verifyEqual(T.Flagged, [false; true; false; false]);
            tc.verifyEqual(string(T.Properties.VariableUnits([3 7 11])), ["uV" "uV" "Hz"]);
        end

        function theLimitIsAnOption(tc)
            T = thresholdStability(chunks(), MaxRelativeRange=0.1);
            tc.verifyEqual(T.Flagged, [false; true; true; false]);
            T = thresholdStability(chunks(), MaxRelativeRange=0.7);
            tc.verifyFalse(any(T.Flagged));
        end

        function summarySaysWhatWasFound(tc)
            [~, meta] = thresholdStability(chunks());
            tc.verifyEqual(meta.summary(1), "4 channels, 4 chunks of 5 to 10 s.");
            tc.verifyTrue(startsWith(meta.summary(2), "1 of 4 channels flagged") && contains(meta.summary(2), "50%"), meta.summary(2));
            tc.verifyTrue(contains(meta.summary(3), "1 channel in every chunk, 1 channel in some"), meta.summary(3));
        end

        function oneThresholdForTheRecording(tc)
            c = chunks([1 1 1]);
            info = struct('chunkThreshold', c, 'thresholdScope', "recording", 'thresholdMethod', "mad", ...
                'channelNames', ["A-003" "A-001" "A-007"], 'options', struct('ChannelOrder', [4 2 8]));
            [T, meta] = thresholdStability(info);
            tc.verifyEqual(T.ThresholdRelRange, [0; 0; 0]);
            tc.verifyFalse(any(T.Flagged));
            tc.verifyEqual([T.RateMin T.RateMax], [1 3; 1 3; 1 3], "the rates still count");
            tc.verifyTrue(contains(meta.summary(2), "0 by construction"), meta.summary(2));
            tc.verifyEqual(T.Channel, [4; 2; 8]);
            tc.verifyEqual(T.Name, ["A-003"; "A-001"; "A-007"]);
            T = thresholdStability(info, Channels=[1 2 3], ChannelNames=["a" "" "c"]);
            tc.verifyEqual(T.Channel, [1; 2; 3]);
            tc.verifyEqual(T.Name, ["a"; "ch2"; "c"], "a blank name is the channel number");
        end

        function whatItRefuses(tc)
            tc.verifyError(@() thresholdStability(struct('threshold', 1)), 'thresholdStability:NoChunkThreshold');
            tc.verifyError(@() thresholdStability(5), 'thresholdStability:Source');
            tc.verifyError(@() thresholdStability("no_such_spikes.mat"), 'thresholdStability:NoFile');
            tc.verifyError(@() thresholdStability(chunks(), Channels=[1 2]), 'thresholdStability:Channels');
            dir0 = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            other = fullfile(dir0, "other.mat");
            x = 1;
            save(other, 'x');
            tc.verifyError(@() thresholdStability(other), 'thresholdStability:NotSpikes');
            old = fullfile(dir0, "old_spikes.mat");
            detected = struct('info', struct('fs', 30000), 'channels', 1);
            save(old, 'detected');
            tc.verifyError(@() thresholdStability(old), 'thresholdStability:NoChunkThreshold');
        end

        function fromARecording(tc)
            [ds, dir0] = noisyRecording(tc);
            file = fullfile(dir0, "R1_spikes.mat");
            ds.spikesToMat(File=file, Channels=[2 1], ArtifactMode="none", ...
                DetectOptions=struct('Filter', false, 'MaxChunkSamples', 7000));
            [~, ~, info] = ds.detectSpikes(Filter=false, MaxChunkSamples=7000, ChannelOrder=[2 1]);
            c = info.chunkThreshold;
            for source = {file, info}
                T = thresholdStability(source{1});
                tc.verifyEqual(T.Channel, [2; 1], "the recording's channel numbers");
                tc.verifyEqual(T.ThresholdMedian, median(c.threshold, 1).');
                tc.verifyEqual(T.ThresholdMax, max(c.threshold, [], 1).');
                tc.verifyEqual(T.NoiseMin, min(c.noise, [], 1).');
                tc.verifyEqual(T.RateMax, max(c.rate, [], 1).');
                tc.verifyEqual(T.NumChunks, repmat(numel(info.chunks), 2, 1));
                tc.verifyEqual(T.Flagged, [false; true], "the channel whose noise stepped up");
            end
            fig = plotThresholdStability(file, Visible="off");
            tc.addTeardown(@() delete(fig));
            tc.verifyTrue(contains(string(fig.Name), "R1_spikes"), "titled by the file");
        end

        function figureOfAFewChannels(tc)
            [fig, T] = plotThresholdStability(chunks(), Visible="off", Title="my recording");
            tc.addTeardown(@() delete(fig));
            tc.verifyEqual(string(fig.Name), "my recording");
            tc.verifyEqual(height(T), 4);
            ax = findall(fig, 'Type', 'axes');
            tc.verifyEqual(sort(arrayfun(@(a) string(a.YLabel.String), ax)), ...
                sort(["Threshold (µV)"; "Noise (µV)"; "Event rate (Hz)"]));
            a = panel(fig, "Threshold (µV)");
            tc.verifyEqual(a.XLim, [0 35], "to the end of the last chunk");
            tc.verifyEqual(a.YLim(1), 0);
            h = findobj(a, 'Tag', 'channel', 'DisplayName', 'ch2 (flagged)');
            tc.assertNumElements(h, 1);
            tc.verifyEqual(h.XData, [0 10 20 30 35]);
            tc.verifyEqual(h.YData, [20 20 40 40 40]);
            tc.verifyEqual(h.LineWidth, 2);
            h = findobj(a, 'Tag', 'channel', 'DisplayName', 'ch3');
            tc.verifyEqual(h.YData, [20 NaN 22 24 24], "the line breaks at the degenerate chunk");
            tc.verifyEqual(h.LineWidth, 1);
        end

        function manyChannelsKeepAShortLegend(tc)
            c = chunks(ones(1, 100));
            c.threshold(3:4, [10 20]) = 60;     % two channels step up: median 40, range 40/40
            fig = plotThresholdStability(c, Visible="off");
            tc.addTeardown(@() delete(fig));
            lg = findall(fig, 'Type', 'legend');
            tc.assertNumElements(lg, 1);
            tc.verifyEqual(sort(string(lg.String(:))), sort(["ch10 (flagged)"; "ch20 (flagged)"; "other channels"]));
            tc.verifyNumElements(findobj(panel(fig, "Threshold (µV)"), 'Tag', 'other'), 98);

            c.threshold(3:4, 1:12) = 60;
            fig2 = plotThresholdStability(c, Visible="off");
            tc.addTeardown(@() delete(fig2));
            lg = findall(fig2, 'Type', 'legend');
            tc.verifyNumElements(lg.String, 9, "7 flagged channels by name, the other flagged ones, the rest");

            fig3 = plotThresholdStability(chunks(ones(1, 100)), Visible="off");
            tc.addTeardown(@() delete(fig3));
            tc.verifyEmpty(findall(fig3, 'Type', 'legend'), "nothing to name");
        end

        function oneChunkNoNoiseAndNoUsableChannel(tc)
            c = struct('startSec', 5, 'durationSec', 8, 'threshold', 100, 'noise', NaN, ...
                'degenerate', false, 'count', 16, 'rate', 2);
            info = struct('chunkThreshold', c, 'thresholdScope', "chunk", 'thresholdMethod', "absolute");
            [fig, T] = plotThresholdStability(info, Visible="off");
            tc.addTeardown(@() delete(fig));
            tc.verifyEqual([T.ThresholdRelRange T.RateMedian T.NumChunks], [0 2 1]);
            tc.verifyTrue(isnan(T.NoiseMedian) && ~T.Flagged);
            tc.verifyTrue(contains(string(T.Properties.Description), "nothing to compare"));
            a = panel(fig, "Event rate (Hz)");
            tc.verifyEqual(a.XLim, [5 13], "on the recording's clock");
            note = findall(panel(fig, "Noise (µV)"), 'Type', 'text', 'Units', 'normalized', 'HorizontalAlignment', 'center');
            tc.verifyTrue(any(contains(arrayfun(@(t) strjoin(string(t.String)), note), "measures no noise level")));

            [fig2, T] = plotThresholdStability(chunks(4), Visible="off");
            tc.addTeardown(@() delete(fig2));
            tc.verifyTrue(contains(string(T.Properties.Description), "No channel had a usable threshold"));
        end
    end
end


function c = chunks(cols)
%chunks  A chunkThreshold struct: 4 chunks (the last half as long) and 4 channels, or its columns COLS.
%   Channel 1 is steady, 2 doubles halfway, 3 is degenerate in the second
%   chunk, 4 in every one.
if nargin < 1; cols = 1:4; end
c = struct('startSec', [0; 10; 20; 30], 'durationSec', [10; 10; 10; 5], ...
    'threshold', [20 20 20 Inf; 20 20 Inf Inf; 20 40 22 Inf; 20 40 24 Inf], ...
    'noise', [5 5 5 0; 5 5 0 0; 5 10 5.5 0; 5 10 6 0], ...
    'degenerate', logical([0 0 0 1; 0 0 1 1; 0 0 0 1; 0 0 0 1]), ...
    'count', [10 40 10 0; 20 0 0 0; 30 0 20 0; 5 0 15 0]);
c.rate = c.count ./ c.durationSec;
for f = ["threshold" "noise" "degenerate" "count" "rate"]
    c.(f) = c.(f)(:, cols);
end
end


function a = panel(fig, label)
%panel  The axes of FIG with the y label LABEL.
ax = findall(fig, 'Type', 'axes');
a = ax(arrayfun(@(x) string(x.YLabel.String) == label, ax));
end


function [ds, root] = noisyRecording(tc)
%noisyRecording  A 2 s, two-channel one-file-per-signal Intan recording: channel 1 is 5 uV of noise, then 20; channel 2 is 8.
root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
folder = fullfile(root, "R1_260101_120000");
mkdir(folder);
rng(3);
Fs = 30000; n = 2 * Fs;
X = [5 * randn(n, 1), 8 * randn(n, 1)];
X(n/2+1:end, 1) = 4 * X(n/2+1:end, 1);
writeInfoRHD(fullfile(folder, 'info.rhd'), 2, Fs);
writeDat(fullfile(folder, 'amplifier.dat'), int16(round(X.' / 0.195)), 'int16');
writeDat(fullfile(folder, 'time.dat'), int32(0:n-1), 'int32');
writeDat(fullfile(folder, 'digitalin.dat'), uint16(zeros(1, n)), 'uint16');
ds = EphysDataset(folder);
end
