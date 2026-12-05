clear; clc; close all;

% รายชื่อไฟล์ .mat ทั้ง 3 โหมด
fileList = { ...
    'Lab2_2_FullStep_AbruptLostStep.mat', ...
    'Lab2_2_HalfStep_AbruptLostStep.mat', ...
    'Lab2_2_Step_1_4_AbruptLostStep.mat' ...
    };

modeTitles   = {'Mode 1: Full Step (1/1)', 'Mode 2: Half Step (1/2)', 'Mode 3: 1/4 Step'};
numMainFreqs = 7;  % จำนวนความถี่หลักที่แสดงต่อ 1 โหมด
filterWindow = 35; % ระดับความเรียบของตัวกรอง Gaussian

figure('Name', 'Comparison of All 3 Modes (Subplots)', 'Color', 'w', 'Position', [80, 40, 1150, 820]);

for m = 1:3
    subplot(3, 1, m); hold on; grid on;

    % เลือกไฟล์ของแต่ละโหมด (เช็กชื่อไฟล์สำรองให้โหมด 1/4 อัตโนมัติ)
    currentFile = fileList{m};
    if m == 3 && ~isfile(currentFile) && isfile('Lab2_2_QuarterStep_AbruptLostStep.mat')
        currentFile = 'Lab2_2_QuarterStep_AbruptLostStep.mat';
    end

    if ~isfile(currentFile)
        title([modeTitles{m} ' - File Not Found']);
        continue;
    end

    dataStruct = load(currentFile);
    ModeData   = dataStruct.ModeData;

    % ดึงและเรียงลำดับความถี่จากน้อยไปมาก
    freqFields = fieldnames(ModeData);
    rawFreqs   = zeros(numel(freqFields), 1);
    for k = 1:numel(freqFields)
        rawFreqs(k) = sscanf(freqFields{k}, 'Freq_%dHz');
    end
    [availFreqs, sortIdx] = sort(rawFreqs, 'ascend');
    freqFields = freqFields(sortIdx);

    % คัดเลือกเฉพาะความถี่หลักตั้งแต่ต่ำสุดจนถึงจุด Stall
    pickIdx    = unique(round(linspace(1, numel(availFreqs), min(numMainFreqs, numel(availFreqs)))));
    availFreqs = availFreqs(pickIdx);
    freqFields = freqFields(pickIdx);

    colors = turbo(numel(availFreqs));

    for k = 1:numel(availFreqs)
        d = ModeData.(freqFields{k}).Run1;
        [t_u, uIdx] = unique(d.time, 'stable');
        w_filt      = smoothdata(d.angular_velocity(uIdx), 'gaussian', filterWindow);

        plot(t_u, w_filt, '-', 'Color', colors(k,:), 'LineWidth', 1.6, ...
            'DisplayName', sprintf('%d Hz', availFreqs(k)));
    end

    xlim([0, 5]);
    ylabel('\omega (rad/s)');
    title(modeTitles{m}, 'FontWeight', 'bold');
    legend('Location', 'eastoutside', 'Interpreter', 'none');

    % ใส่ป้ายแกน X เฉพาะกราฟล่างสุด
    if m == 3
        xlabel('Time (s)');
    end
end

sgtitle(sprintf('Filtered Angular Velocity Across Microstepping Modes (Gaussian Window = %d)', filterWindow), ...
    'FontSize', 13, 'FontWeight', 'bold');