function [target, tabName] = issueTarget(step, field)
%issueTarget  Where the app edits what a validation issue is about.
%   [TARGET, TABNAME] = issueTarget(STEP, FIELD) maps an issue of
%   EphysPipelineConfig.validate (its Step and Field columns) to the
%   control that edits it: TARGET is the name of the control's property
%   (a comma separated list for more than one; "" when the field has no
%   control of its own) and TABNAME the property of the tab that holds it
%   ("" for a step the app does not know). The Run tab's issues table
%   opens the control (openSetting), or the tab alone when TARGET is "".
%
%   Behavior issues belong to the Project tab (the search) or the Trials
%   tab (the pairing and the derived events); the Acquisition section
%   (the reader options), the Project tab; the reference, ICA (Field
%   "ICA.<name>", Step "reference"; a field without a control goes to
%   Enable ICA denoising), the line noise ("LineNoise.<name>") and the
%   denoise order ("Denoise.Order"), the Artifacts tab; Sorting's runs at once and
%   GPUs, the Run tab, as syncTabStrip attributes them.
%
%   See also openSetting, onIssueActivated, syncTabStrip.
arguments
    step (1,1) string
    field (1,1) string
end
target = "";
switch step
    case "project"
        tabName = "TabProject";
        switch field
            case "Root";                           target = "RootPathField";
            case "OutputRoot";                     target = "OutputRootField";
            case {"NamePattern", "TokenColumns"};  target = "NamePatternField";
            case "Datasets";                       target = "DatasetsTable";
            case "NewDatasetTags";                 target = "AutoTagField";
        end
    case "acquisition"
        tabName = "TabProject";
        switch field
            case "OpenEphys.Recordings";   target = "OERecordingsDropDown";
            case "OpenEphys.RecordNode";   target = "OERecordNodeField";
            case "OpenEphys.EventStream";  target = "OEEventStreamField";
            case "TDT.GainToMicrovolts";   target = "TDTGainField";
        end
    case "behavior"
        tabName = "TabProject";
        switch field
            case "SearchDirs";         target = "BehSearchDirsField";
            case "MaxStartOffsetMin";  target = "BehMaxOffsetField";
            case "TrialLine";          tabName = "TabTrials"; target = "TrialsLineDropDown";
            case "DerivedEvents";      tabName = "TabTrials"; target = "TrialsDerivedButton";
        end
    case "probe"
        tabName = "TabProbe";
        switch field
            case "DefaultProbeFile";            target = "ProbeDefaultField";
            case {"RuleSubjects", "RuleProbes"};  target = "ProbeRulesTable";
        end
    case "parallel"
        tabName = "TabRun";
        switch field
            case "MaxWorkers";  target = "RunMaxWorkersField";
            case "Enabled";     target = "RunParallelCheckBox";
        end
    case "reference"
        tabName = "TabArtifacts";
        switch field
            case "Mode";              target = "ArtRefDropDown";
            case "Local";             target = "ArtRefLocalCheckBox";
            case "BadLow";            target = "ArtRefLowField";
            case "BadHigh";           target = "ArtRefHighField";
            % the ICA section's issues come under "reference" too (its panel is on the same tab)
            case "ICA.Enabled";       target = "ICAEnableCheckBox";
            case "ICA.Method";        target = "ICAMethodDropDown";
            case "ICA.NumComponents"; target = "ICAComponentsField";
            case "ICA.FitHighpassHz"; target = "ICAHighpassField";
            case "ICA.FitLowpassHz";  target = "ICALowpassField";
            case "ICA.Tolerance";     target = "ICAToleranceField";
            case "ICA.MaxIterations"; target = "ICAMaxIterField";
            case "ICA.KeepUnconverged"; target = "ICAKeepUnconvergedCheckBox";
            case "ICA.Device";        target = "ICADeviceDropDown";
            case "ICA.Selection";     target = "ICASelectionDropDown";
            % the LineNoise and Denoise sections' too (the same tab)
            case "LineNoise.Enabled"; target = "LineNoiseEnableCheckBox";
            case "LineNoise.Hz";      target = "LineNoiseHzField";
            case "LineNoise.Harmonics"; target = "LineNoiseHarmonicsField";
            case "LineNoise.WindowSec"; target = "LineNoiseWindowField";
            case "LineNoise.MaxDeviationHz"; target = "LineNoiseMaxDevField";
            case "LineNoise.Tracking"; target = "LineNoiseTrackingDropDown";
            case "LineNoise.SmoothWindows"; target = "LineNoiseSmoothField";
            case "LineNoise.PerChannel"; target = "LineNoisePerChannelCheckBox";
            case "LineNoise.Gate";    target = "LineNoiseGateDropDown";
            case "LineNoise.MinSNR";  target = "LineNoiseMinSNRField";
            case "Denoise.Order";     target = "ArtDenoiseOrderDropDown";
            otherwise
                if startsWith(field, "ICA.")   % a field without a control (FitSegmentSec, LineHz, Suggest_*): the panel's Enable
                    target = "ICAEnableCheckBox";
                elseif startsWith(field, "LineNoise.")   % (the line noise of a step, e.g. one removeLineNoise refuses)
                    target = "LineNoiseEnableCheckBox";
                end
        end
    case "artifacts"
        tabName = "TabArtifacts";
        switch field
            case "Method";        target = "ArtMethodDropDown";
            case "Threshold";     target = "ArtThresholdField";
            case "MinChannels";   target = "ArtMinChannelsField";
            case "FilterCutoff";  target = "ArtHighpassField";
            case "Fill";          target = "ArtFillDropDown";
        end
    case "sorting"
        tabName = "TabSorting";
        switch field
            case "PythonExe";      target = "PythonExeField";
            case "Execution";      target = "ExecModeDropDown";
            case "Sorter";         target = "SortSorterDropDown";
            case "KS4ExtraJSON";   target = "ExtraSettingsArea";
            case "SIParams";       target = "SIParamsArea";
            case "BinHighpassHz";  target = "SortBinHighpassField";
            case "BinLowpassHz";   target = "SortBinLowpassField";
            case "MaxConcurrent";  tabName = "TabRun"; target = "RunKSAtOnceSpinner";
            case "Devices";        tabName = "TabRun"; target = "RunKSDevicesField";
            otherwise
                if startsWith(field, "KS4.")   % a Kilosort4 parameter: its row of the Sorting tab
                    target = "ks4." + extractAfter(field, "KS4.");
                end
        end
    case "signals"
        tabName = "TabSignals";
        switch field
            case "LFP_Fs";       target = "ConvLFPFsField";
            case "MUA_Fs";       target = "ConvMUAFsField";
            case "MatVersion";   target = "ConvMatVersionDropDown";
            case "LabelField";   target = "ConvLabelFieldDropDown";
            case "LFP_ICA";      target = "SigICALFPCheckBox";
            case "MUA_ICA";      target = "SigICAMUACheckBox";
            case "SPIKE_ICA";    target = "SigICASPIKECheckBox";
            otherwise
                if startsWith(field, "CSD"); target = csdTarget(field); end   % the CSD tab
        end
    case "spikes"
        tabName = "TabSpikes";
        switch field
            case "Band";                  target = "SpkBandLoField";
            case "Threshold";             target = "SpkThresholdField";
            case "WindowMs";              target = "SpkWinBeforeField";
            case "ThresholdScope";        target = "SpkThreshScopeDropDown";
            case "Coincidence";           target = "SpkCoincModeDropDown";
            case "CoincidenceRadiusUm";   target = "SpkCoincRadiusField";
            case "CoincidenceJitterMs";   target = "SpkCoincJitterField";
            case "ArtifactMode";          target = "SpkArtifactModeDropDown";
            case "Channels";              target = "SpkChannelsDropDown";
            case "ChannelList";           target = "SpkChannelListField";
            case "Suffix";                target = "SpkSuffixField";
        end
    case "export"
        tabName = "TabExport";
        switch field
            case "Formats";          target = "ExpNWBCheckBox";
            case "NWB.PythonExe";    target = "ExpNWBPythonField";
            case "NWB.Sex";          target = "ExpNWBSexDropDown";
            case "NWB.Age";          target = "ExpNWBAgeField";
            case "NWB.TimeZone";     target = "ExpNWBTimeZoneField";
        end
    case "analysis"
        tabName = "TabAnalysis";
        if field == "ConfigFile"; target = "AnaConfigField"; end
    case "transfer"
        tabName = "TabRun";
        switch field
            case "Enabled";      target = "RunTransferCheckBox";
            case "Destination";  target = "RunTransferDestField";
            case "Method";       target = "RunTransferMethodDropDown";
            case "When";         target = "RunTransferWhenDropDown";
            case "IfExists";     target = "RunTransferIfExistsDropDown";
            case "Verify";       target = "RunTransferHashCheckBox";
        end
    case "analysiscopy"
        tabName = "TabRun";
        target = "RunAnalysisCopyCheckBox";
    otherwise
        tabName = "";
end
end


function target = csdTarget(field)
%csdTarget  The CSD tab's control for a validation issue of Signals field FIELD:
%   CSD_<Name> for every setting EphysPipelineConfig.signalOptions checks (the
%   estimator's options, csdOptions, with the prefix), and CSDNyquist /
%   CSDNotch for the potentials' filters. The first control named decides
%   what is focused. A field with no control of its own (CSD_Input, CSD_Field:
%   a config that is not a section of settings) opens the tab at its Method.
switch field
    case "CSD";          target = "ConvCSDCheckBox";
    case "CSD_Reference"; target = "SigRefCSDCheckBox";
    case "CSD_ICA";      target = "SigICACSDCheckBox";
    case "CSD_Overwrite"; target = "SigOverwriteCSDCheckBox";
    case "CSD_Fs";       target = "ConvCSDFsField";
    case "CSDNyquist";   target = "ConvCSDFsField,ConvCSDHighpassField,ConvCSDLowpassField";
    case "CSDNotch";     target = "ConvCSDNotchField,ConvCSDNotchBWField,ConvCSDFsField";
    case {"CSD_HighpassOn", "CSD_HighpassHz"}; target = "ConvCSDHighpassField";
    case {"CSD_LowpassOn", "CSD_LowpassHz"};   target = "ConvCSDLowpassField";
    case {"CSD_NotchOn", "CSD_NotchHz"};       target = "ConvCSDNotchField";
    case "CSD_NotchBW";  target = "ConvCSDNotchBWField";
    case "CSD_Method";   target = "ConvCSDMethodDropDown";
    case "CSD_Layout";   target = "ConvCSDLayoutDropDown,ConvCSDMethodDropDown";   % "2d" needs kCSD
    case "CSD_Columns";  target = "ConvCSDColumnsDropDown";
    case "CSD_Grid";     target = "ConvCSDGridDropDown";
    case "CSD_StepUm";   target = "ConvCSDStepUmField";
    case "CSD_Cond";     target = "ConvCSDCondField";
    case "CSD_CondTop";  target = "ConvCSDCondTopField,ConvCSDCondField";   % the step iCSD takes one medium
    case "CSD_DiamMm";   target = "ConvCSDDiamField";
    case "CSD_SmoothMm"; target = "ConvCSDSmoothField";
    case "CSD_ThreePoint"; target = "ConvCSDThreePointCheckBox";
    case "CSD_Vaknin";   target = "ConvCSDVakninCheckBox";
    case "CSD_SurfaceMm"; target = "ConvCSDSurfaceField";
    case "CSD_KSelect";  target = "ConvCSDKSelectDropDown";
    case "CSD_KR";       target = "ConvCSDKRField";
    case "CSD_KLambda";  target = "ConvCSDKLambdaField";
    case "CSD_KRs";      target = "ConvCSDKRsField";
    case "CSD_KLambdas"; target = "ConvCSDKLambdasField";
    case "CSD_KSampleN"; target = "ConvCSDKSampleNField";
    case "CSD_KH";       target = "ConvCSDKHField";
    case "CSD_KNSources"; target = "ConvCSDKNSourcesField";
    case "CSD_KSrcType"; target = "ConvCSDKSrcTypeDropDown";
    case "CSD_KExtMm";   target = "ConvCSDKExtField";
    otherwise;           target = "ConvCSDMethodDropDown";   % CSD_Input, CSD_Field, ...: the tab
end
end
