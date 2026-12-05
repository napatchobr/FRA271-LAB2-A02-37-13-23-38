clear; clc; close all;

% ย้ายไปยังโฟลเดอร์ที่เก็บไฟล์ .mat
dataDir = 'C:\Users\Piyougkun\Downloads\waijung_18.11a\waijung_18.11a';
if isfolder(dataDir)
    cd(dataDir);
end

load('Lab2_2_AllModesSummary.mat');

modes  = unique(AllModesSummary.Mode, 'stable');
freqs  = unique(AllModesSummary.Freq_Hz);
colors = lines(numel(modes));

figure('Name', 'Lab 2.2 - All Microstepping Modes Comparison', 'Color', 'w', 'Position', [100, 80, 950, 680]);

% --- กราฟบน: ความเร็วเชิงมุมวัดได้จริง (Solid + Error bar) เทียบกับค่าทฤษฎี (Dashed) ---
hold on; grid on;

for m = 1:numel(modes)
    modeName = modes{m};
    subMode  = AllModesSummary(strcmp(AllModesSummary.Mode, modeName), :);

    meanMeas = zeros(size(freqs));
    stdMeas  = zeros(size(freqs));
    theoVal  = zeros(size(freqs));

    for f = 1:numel(freqs)
        idx = (subMode.Freq_Hz == freqs(f));
        meanMeas(f) = mean(subMode.Meas_rad_s(idx));
        stdMeas(f)  = std(subMode.Meas_rad_s(idx));
        theoVal(f)  = mean(subMode.Theo_rad_s(idx));
    end

    errorbar(freqs, meanMeas, stdMeas, '-o', 'Color', colors(m,:), ...
        'LineWidth', 1.5, 'MarkerSize', 5, 'DisplayName', [modeName ' (Measured)']);

    plot(freqs, theoVal, '--', 'Color', colors(m,:), ...
        'LineWidth', 1.0, 'HandleVisibility', 'off');
end

xlabel('Step Frequency (Hz)');
ylabel('Angular Velocity (rad/s)');
title('Angular Velocity vs Step Frequency (Solid = Measured, Dashed = Theoretical)');
legend('Location', 'northwest', 'Interpreter', 'none');

% --- กราฟล่าง: เปอร์เซ็นต์ความคลาดเคลื่อน (% Error / Step Loss) ---

