clear; clc; close all;

% 1. เลือกไฟล์ .mat ของโหมดที่ต้องการดูค่าดิบ
fileName = 'Lab2_2_FullStep_AbruptLostStep.mat'; % เปลี่ยนเป็น HalfStep, Step_1_8, Step_1_16, Step_1_32 ได้
load(fileName);

freqFields = fieldnames(ModeData);
numFreqs   = numel(freqFields);

% เรียงลำดับความถี่จากน้อยไปมาก
rawFreqs = zeros(numFreqs, 1);
for k = 1:numFreqs
    rawFreqs(k) = sscanf(freqFields{k}, 'Freq_%dHz');
end
[sortedFreqs, sortIdx] = sort(rawFreqs, 'ascend');
freqFields = freqFields(sortIdx);

% กำหนดจำนวนคอลัมน์ของตารางกราฟย่อย (ปรับได้ตามจำนวนความถี่)
nCols = 3;
nRows = ceil(numFreqs / nCols);

% --- รูปที่ 1: พล็อตค่าดิบแยกตามช่วงความถี่ (เทียบเส้นทฤษฎีและแสดงค่า Lost Steps) ---
figure('Name', ['Raw Data & Lost Steps per Frequency - ' modeName], ...
       'Color', 'w', 'Position', [40, 40, 1300, max(500, nRows * 230)]);

avgLostSteps = zeros(numFreqs, 1);
stdLostSteps = zeros(numFreqs, 1);
avgLossPct   = zeros(numFreqs, 1);

for k = 1:numFreqs
    fField = freqFields{k};
    fVal   = sortedFreqs(k);
    runs   = fieldnames(ModeData.(fField));
    
    subplot(nRows, nCols, k); hold on; grid on;
    
    lostVec = zeros(numel(runs), 1);
    pctVec  = zeros(numel(runs), 1);
    
    % พล็อตเส้นทฤษฎี (เส้นประสีดำ)
    w_theo = ModeData.(fField).(runs{1}).omega_theo;
    yline(w_theo, '--k', 'LineWidth', 1.4, 'DisplayName', 'Theory');
    
    % พล็อตข้อมูลดิบทั้ง 3 รอบ (Run1, Run2, Run3)
    runColors = [0.00 0.45 0.74;   % น้ำเงิน (Run 1)
                 0.85 0.33 0.10;   % ส้มแดง (Run 2)
                 0.47 0.67 0.19];  % เขียว (Run 3)
             
    for r = 1:numel(runs)
        d = ModeData.(fField).(runs{r});
        plot(d.time, d.angular_velocity, 'Color', runColors(r,:), 'LineWidth', 1.1, ...
             'DisplayName', sprintf('Run %d', r));
        
        lostVec(r) = d.total_lost_steps;
        pctVec(r)  = d.total_loss_pct;
    end
    
    avgLostSteps(k) = mean(lostVec);
    stdLostSteps(k) = std(lostVec);
    avgLossPct(k)   = mean(pctVec);
    statusStr       = ModeData.(fField).(runs{1}).status;
    
    % แรเงาพื้นที่ช่องว่างของ Run 1 ให้เห็นส่วนที่ Lost Step ชัดเจน
    d1 = ModeData.(fField).(runs{1});
    [t_u, uIdx] = unique(d1.time, 'stable');
    w_u = d1.angular_velocity(uIdx);
    fill([t_u; flipud(t_u)], [w_u; repmat(w_theo, size(t_u))], ...
         [1 0.8 0.8], 'FaceAlpha', 0.25, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    
    % ตั้งชื่อหัวกราฟย่อยพร้อมค่า Lost Steps เฉลี่ยและสถานะ
    titleStr = sprintf('%d Hz [%s] | Lost: %.1f steps (%.1f%%)', ...
                       fVal, statusStr, avgLostSteps(k), avgLossPct(k));
    if strcmp(statusStr, 'STALLED')
        title(titleStr, 'Color', [0.8 0 0], 'FontWeight', 'bold', 'FontSize', 9.5);
    elseif strcmp(statusStr, 'LOST_STEP')
        title(titleStr, 'Color', [0.85 0.4 0], 'FontWeight', 'bold', 'FontSize', 9.5);
    else
        title(titleStr, 'Color', [0 0.5 0], 'FontWeight', 'bold', 'FontSize', 9.5);
    end
    
    xlim([0, 5]);
    ylim([0, max(w_theo * 1.25, 1)]);
    if k > (nRows - 1) * nCols
        xlabel('Time (s)');
    end
    if mod(k, nCols) == 1
        ylabel('\omega (rad/s)');
    end
    if k == 1
        legend('Location', 'southeast', 'FontSize', 7.5);
    end
end

sgtitle(sprintf('Raw Angular Velocity vs Time (0 - 5 s) & Lost Steps | Mode: %s', modeName), ...
        'FontSize', 13, 'FontWeight', 'bold', 'Interpreter', 'none');

% --- รูปที่ 2: กราฟสรุปจำนวน Lost Steps และ % Loss ของแต่ละช่วงความถี่ ---
figure('Name', ['Lost Steps Summary - ' modeName], 'Color', 'w', 'Position', [100, 100, 900, 420]);

yyaxis left
errorbar(sortedFreqs, avgLostSteps, stdLostSteps, '-o', 'LineWidth', 1.6, 'MarkerSize', 6, 'CapSize', 6);
ylabel('Total Lost Steps (steps)');

yyaxis right
plot(sortedFreqs, avgLossPct, '--s', 'LineWidth', 1.5, 'MarkerSize', 6);
ylabel('Step Loss Percentage (%)');
ylim([0, 105]);

grid on;
xlabel('Command Step Frequency (Hz)');
title(sprintf('Summary of Lost Steps & Loss %% per Frequency Interval (%s)', modeName), 'Interpreter', 'none');
legend({'Mean Lost Steps \pm SD', 'Step Loss (%)'}, 'Location', 'northwest');