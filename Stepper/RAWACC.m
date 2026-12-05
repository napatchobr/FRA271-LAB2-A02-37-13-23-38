clear; clc; close all;

%% 1. โหลดไฟล์ข้อมูลที่บันทึกไว้
load('Lab2_3_Simulink_FullStep_MultiRamp_3Trials.mat');

stepIncrements = AccelRampData.stepIncrements;
numTrials      = AccelRampData.numTrials;
stepDuration   = AccelRampData.stepDuration;
stepsPerRev    = 200 * AccelRampData.microStep;

%% 2. พล็อตกราฟความเร็วเชิงมุม (แกน Y) เทียบกับความถี่ (แกน X)
palette = [
    0.00, 0.45, 0.74;  % น้ำเงินเข้ม (Blue)
    0.85, 0.33, 0.10;  % ส้มอิฐ (Vermilion)
    0.13, 0.55, 0.35;  % เขียวมรกต (Emerald)
    0.49, 0.18, 0.56;  % ม่วงเข้ม (Purple)
    0.93, 0.69, 0.13   % เหลืองมัสตาร์ด (สำรอง)
];

fig = figure('Name', 'Angular Velocity vs Step Frequency (Full Step Mode)', ...
             'Color', 'w', 'Position', [80, 80, 1080, 560]);
ax = axes(fig);
hold(ax, 'on');

maxPlottedFreq = 0;
maxPlottedVel  = 0;

for m = 1:numel(stepIncrements)
    df        = stepIncrements(m);
    rampRate  = df / stepDuration;
    fieldName = sprintf('RampStep_%dHz', df);
    d         = AccelRampData.(fieldName);
    c         = palette(mod(m-1, size(palette,1)) + 1, :);
    
    % รวบรวมความถี่ทั้งหมดที่เกิดขึ้นในทั้ง 3 รอบ
    allFreqs = [];
    for trial = 1:numTrials
        fTrial = [d.Trials(trial).stepSummary.freq_hz];
        allFreqs = union(allFreqs, fTrial);
        maxPlottedFreq = max([maxPlottedFreq, fTrial]);
    end
    allFreqs = allFreqs(:)';
    
    % คำนวณค่าเฉลี่ย (Mean) และส่วนเบี่ยงเบนมาตรฐาน (SD) ในแต่ละขั้นความถี่
    wMeanVec = nan(size(allFreqs));
    wStdVec  = nan(size(allFreqs));
    for k = 1:numel(allFreqs)
        wAtFreq = [];
        for trial = 1:numTrials
            fTrial = [d.Trials(trial).stepSummary.freq_hz];
            wTrial = [d.Trials(trial).stepSummary.omega_meas];
            matchIdx = find(fTrial == allFreqs(k), 1);
            if ~isempty(matchIdx)
                wAtFreq(end+1) = wTrial(matchIdx); %#ok<AGROW>
            end
        end
        wMeanVec(k) = mean(wAtFreq);
        wStdVec(k)  = std(wAtFreq);
    end
    
    % แทรกจุดเริ่มต้น (0, 0)
    fPlot = [0, allFreqs];
    wMean = [0, wMeanVec];
    wStd  = [0, wStdVec];
    maxPlottedVel = max([maxPlottedVel, wMean + wStd]);
    
    % 1) แรเงาช่วงความแปรปรวน +/- 1 SD ของทั้ง 3 รอบ
    fill(ax, [fPlot, fliplr(fPlot)], [wMean + wStd, fliplr(max(0, wMean - wStd))], c, ...
         'FaceAlpha', 0.12, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    
    % 2) พล็อตเส้นย่อยของทั้ง 3 รอบแบบเส้นประบางๆ
    for trial = 1:numTrials
        fTrial = [0, [d.Trials(trial).stepSummary.freq_hz]];
        wTrial = [0, [d.Trials(trial).stepSummary.omega_meas]];
        plot(ax, fTrial, wTrial, '--', 'Color', [c, 0.35], 'LineWidth', 1.0, 'HandleVisibility', 'off');
    end
    
    % 3) พล็อตเส้นค่าเฉลี่ยหลัก พร้อมชื่อ Legend
    lbl = sprintf('%.0f Hz/s (+%d Hz / %.1f s)', rampRate, df, stepDuration);
    
    plot(ax, fPlot, wMean, '-o', ...
         'Color', c, ...
         'LineWidth', 2.2, ...
         'MarkerSize', 5.5, ...
         'MarkerFaceColor', c, ...
         'MarkerEdgeColor', 'w', ...
         'DisplayName', lbl);
end

% 4) พล็อตเส้นความเร็วตามทฤษฎี
fTheoLine = linspace(0, maxPlottedFreq * 1.02, 200);
wTheoLine = (fTheoLine / stepsPerRev) * 2 * pi;
plot(ax, fTheoLine, wTheoLine, ':', 'Color', [0.2 0.2 0.2], 'LineWidth', 1.8, ...
     'DisplayName', 'Theoretical Velocity');

% ปรับแต่งขอบเขต หัวกราฟ แกน X/Y และ Legend
xlim(ax, [0, maxPlottedFreq * 1.04]);
ylim(ax, [0, max([maxPlottedVel, max(wTheoLine)]) * 1.08]);

title(ax, 'Angular Velocity vs. Step Frequency under Different Ramp Rates (Full Step Mode)', ...
      'FontSize', 13.5, 'FontWeight', 'bold');
xlabel(ax, 'Step Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel(ax, 'Angular Velocity, \omega (rad/s)', 'FontSize', 12, 'FontWeight', 'bold');

set(ax, 'FontName', 'Arial', 'FontSize', 11, 'LineWidth', 1.1, ...
        'TickDir', 'out', 'Box', 'off', ...
        'XGrid', 'on', 'YGrid', 'on', ...
        'XMinorGrid', 'on', 'YMinorGrid', 'on', ...
        'GridAlpha', 0.18, 'MinorGridAlpha', 0.08);

lgd = legend(ax, 'Location', 'northwest');
title(lgd, 'Ramp Rate (\Deltaf / \Deltat)');
set(lgd, 'FontSize', 10, 'Box', 'on', 'EdgeColor', [0.85 0.85 0.85], 'Color', [1 1 1 0.92]);