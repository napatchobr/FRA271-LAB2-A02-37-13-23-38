clear; clc; close all;

% 1. โหลดไฟล์ CSV
filename = '2000HzDC_Motor_PWM_Sweep_20261126_000732.csv';
T = readtable(filename);

pwm = T.PWM_Pct;

% หมายเหตุ: หากต้องการกลับเครื่องหมายความเร็วให้เป็นค่าบวก ให้เปลี่ยนตัวคูณ signDir เป็น -1
signDir = 1; % ใช้ 1 สำหรับค่าตามไฟล์จริง (ติดลบตามทิศ Encoder) หรือ -1 สำหรับขนาดความเร็ว

%% Figure 1: แสดงผลแยก 3 กราฟ (Speed rad/s, Speed RPM, Current A) พร้อม R1-R3 และ SD
figure('Name', '2000Hz DC Motor PWM Sweep - Detailed', 'Color', 'w', 'Position', [100, 80, 950, 820]);

% --- Subplot 1: Angular Speed (rad/s) ---
subplot(3, 1, 1);
hold on;
plot(pwm, signDir * T.Speed_R1_rads, '--o', 'Color', [0.7 0.7 0.7], 'MarkerSize', 4, 'DisplayName', 'Run 1');
plot(pwm, signDir * T.Speed_R2_rads, '--s', 'Color', [0.55 0.55 0.55], 'MarkerSize', 4, 'DisplayName', 'Run 2');
plot(pwm, signDir * T.Speed_R3_rads, '--^', 'Color', [0.4 0.4 0.4], 'MarkerSize', 4, 'DisplayName', 'Run 3');
errorbar(pwm, signDir * T.Avg_Speed_rads, T.SD_Speed_rads, '-o', ...
    'Color', [0 0.4470 0.7410], 'LineWidth', 1.8, 'MarkerFaceColor', [0 0.4470 0.7410], ...
    'DisplayName', 'Average \pm SD');
hold off;
grid on;
xlim([0 100]);
ylabel('Angular Speed (rad/s)');
title('DC Motor PWM Sweep (2000 Hz): Angular Speed (rad/s) vs. PWM Duty Cycle');
legend('Location', 'best');

% --- Subplot 2: Rotational Speed (RPM) ---
subplot(3, 1, 2);
hold on;
plot(pwm, signDir * T.Speed_R1_RPM, '--o', 'Color', [0.7 0.7 0.7], 'MarkerSize', 4, 'DisplayName', 'Run 1');
plot(pwm, signDir * T.Speed_R2_RPM, '--s', 'Color', [0.55 0.55 0.55], 'MarkerSize', 4, 'DisplayName', 'Run 2');
plot(pwm, signDir * T.Speed_R3_RPM, '--^', 'Color', [0.4 0.4 0.4], 'MarkerSize', 4, 'DisplayName', 'Run 3');
errorbar(pwm, signDir * T.Avg_Speed_RPM, T.SD_Speed_RPM, '-o', ...
    'Color', [0.4660 0.6740 0.1880], 'LineWidth', 1.8, 'MarkerFaceColor', [0.4660 0.6740 0.1880], ...
    'DisplayName', 'Average \pm SD');
hold off;
grid on;
xlim([0 100]);
ylabel('Speed (RPM)');
title('Rotational Speed (RPM) vs. PWM Duty Cycle');
legend('Location', 'best');

% --- Subplot 3: Armature Current (A) ---
subplot(3, 1, 3);
hold on;
plot(pwm, T.Curr_R1_A, '--o', 'Color', [0.7 0.7 0.7], 'MarkerSize', 4, 'DisplayName', 'Run 1');
plot(pwm, T.Curr_R2_A, '--s', 'Color', [0.55 0.55 0.55], 'MarkerSize', 4, 'DisplayName', 'Run 2');
plot(pwm, T.Curr_R3_A, '--^', 'Color', [0.4 0.4 0.4], 'MarkerSize', 4, 'DisplayName', 'Run 3');
errorbar(pwm, T.Avg_Current_A, T.SD_Current_A, '-o', ...
    'Color', [0.8500 0.3250 0.0980], 'LineWidth', 1.8, 'MarkerFaceColor', [0.8500 0.3250 0.0980], ...
    'DisplayName', 'Average \pm SD');
hold off;
grid on;
xlim([0 100]);
xlabel('PWM Duty Cycle (%)');
ylabel('Current (A)');
title('Armature Current (A) vs. PWM Duty Cycle');
legend('Location', 'best');

%% Figure 2: พล็อต Speed (rad/s) และ Current (A) ทับกันด้วยแกน Y ซ้าย-ขวา (yyaxis)
figure('Name', 'Speed & Current Overlay', 'Color', 'w', 'Position', [180, 150, 850, 450]);

yyaxis left
errorbar(pwm, signDir * T.Avg_Speed_rads, T.SD_Speed_rads, '-o', ...
    'LineWidth', 1.8, 'MarkerFaceColor', 'auto');
ylabel('Average Angular Speed (rad/s)');

yyaxis right
errorbar(pwm, T.Avg_Current_A, T.SD_Current_A, '-s', ...
    'LineWidth', 1.8, 'MarkerFaceColor', 'auto');
ylabel('Average Current (A)');

grid on;
xlim([0 100]);
xlabel('PWM Duty Cycle (%)');
title('2000 Hz DC Motor: Average Angular Speed & Current vs. PWM (%)');
legend({'Avg Speed (rad/s)', 'Avg Current (A)'}, 'Location', 'best');