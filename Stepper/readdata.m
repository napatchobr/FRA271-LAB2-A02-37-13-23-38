clear; clc; close all;

% เปลี่ยนชื่อไฟล์ตามโหมดที่ต้องการดู เช่น 'Lab2_2_FullStep.mat' หรือ 'Lab2_2_Step_1_32.mat'
fileName = 'Lab2_2_FullStep.mat';
load(fileName);

figure('Name', ['Detail Plot - ' modeName], 'Color', 'w', 'Position', [120, 80, 950, 680]);

% --- กราฟบน: สัญญาณความเร็วต่อเนื่องตลอดการทดลองของโหมดนี้ ---
subplot(2, 1, 1);
plot(t_full, w_full, 'LineWidth', 1.2);
grid on;
xlabel('Total Time (s)');
ylabel('Angular Velocity (rad/s)');
title(['Continuous Speed Profile - ' modeName ' (200 Hz to 1600 Hz)'], 'Interpreter', 'none');

% --- กราฟล่าง: เทียบสัญญาณความเร็วแต่ละความถี่ (Run 1) ซ้อนกัน ---
subplot(2, 1, 2);
hold on; grid on;

freqFields = fieldnames(ModeData);
colors     = jet(numel(freqFields));

for k = 1:numel(freqFields)
    fName = freqFields{k};
    d = ModeData.(fName).Run1; % เปลี่ยนเป็น Run2 หรือ Run3 ได้
    plot(d.time, d.angular_velocity, 'Color', colors(k,:), 'LineWidth', 1.2, 'DisplayName', fName);
end

xlabel('Time per Step (s)');
ylabel('Angular Velocity (rad/s)');
title(['Step Response Comparison by Frequency (Run 1) - ' modeName], 'Interpreter', 'none');
legend('Location', 'eastoutside', 'Interpreter', 'none');