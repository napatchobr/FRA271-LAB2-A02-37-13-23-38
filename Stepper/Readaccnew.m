clear; clc; close all;

%% 1. โหลดไฟล์ข้อมูล .mat
load('Lab2_3_Simulink_FullStep_MultiRamp_3Trials.mat');

stepIncrements = AccelRampData.stepIncrements;
numTrials      = AccelRampData.numTrials;
stepDuration   = AccelRampData.stepDuration;

colors = lines(numel(stepIncrements));

figure('Name', 'Filtered Velocity vs Frequency by Ramp Rate', 'Color', 'w', 'Position', [90, 90, 1000, 500]);
hold on; grid on;

maxFreqAll = 0;
maxVelAll  = 0;

%% 2. วนลูปคำนวณค่าเฉลี่ย 3 รอบ แยกเป็น 1 เส้น ต่อ 1 อัตราเร่ง (Hz/s)
for m = 1:numel(stepIncrements)
    df        = stepIncrements(m);
    rampRate  = df / stepDuration; % คำนวณอัตราการไต่ความถี่ (Hz/s)
    fieldName = sprintf('RampStep_%dHz', df);
    d         = AccelRampData.(fieldName);

    allFreqs      = [];
    trialFreqCell = cell(1, numTrials);
    trialVelCell  = cell(1, numTrials);

    for trial = 1:numTrials
        tr    = d.Trials(trial);
        fCmd  = tr.freq_cmd;
        wFilt = tr.omega_filt;

        uFreqs    = unique(fCmd(fCmd > 0), 'stable');
        wFiltStep = zeros(size(uFreqs));

        for k = 1:numel(uFreqs)
            idxF         = find(fCmd == uFreqs(k));
            steadyIdx    = idxF(max(1, round(numel(idxF) * 0.5)) : end);
            wFiltStep(k) = mean(wFilt(steadyIdx));
        end

        trialFreqCell{trial} = uFreqs(:)';
        trialVelCell{trial}  = wFiltStep(:)';
        allFreqs             = union(allFreqs, uFreqs);
    end

    % หาค่าเฉลี่ยของความเร็วที่กรองแล้วจากทั้ง 3 รอบในแต่ละความถี่
    wMeanVec = zeros(size(allFreqs));
    for k = 1:numel(allFreqs)
        wAtFreq = [];
        for trial = 1:numTrials
            matchIdx = find(trialFreqCell{trial} == allFreqs(k), 1);
            if ~isempty(matchIdx)
                wAtFreq(end+1) = trialVelCell{trial}(matchIdx); %#ok<AGROW>
            end
        end
        wMeanVec(k) = mean(wAtFreq);
    end

    % แทรกจุดเริ่มต้น (0, 0)
    freqPlot = [0; allFreqs(:)];
    velPlot  = [0; wMeanVec(:)];

    maxFreqAll = max([maxFreqAll; freqPlot]);
    maxVelAll  = max([maxVelAll; velPlot]);

    % พล็อต 1 เส้น ต่อ 1 อัตราเร่ง (Hz/s)
    plot(freqPlot, velPlot, '-o', 'Color', colors(m,:), 'LineWidth', 1.8, ...
        'MarkerSize', 4, 'DisplayName', sprintf('%.0f Hz/s', rampRate));
end

xlim([0, maxFreqAll * 1.03]);
ylim([0, maxVelAll * 1.08]);
xlabel('Step Frequency (Hz)');
ylabel('Filtered Angular Velocity \omega (rad/s)');
title('Full Step: Filtered Angular Velocity vs Step Frequency');
legend('Location', 'northwest');