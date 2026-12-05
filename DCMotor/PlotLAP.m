%% สคริปต์พล็อตกราฟ Locked Anti-Phase (LAP): PWM Duty Cycle (%) vs Speed (rad/s และ RPM)
clear; clc; close all;

%% 1. ค้นหาและนำเข้าไฟล์ข้อมูล LAP_DC_Motor_PWM_Sweep
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end

% ค้นหาไฟล์ LAP_DC_Motor_PWM_Sweep ในโฟลเดอร์เดียวกับสคริปต์อัตโนมัติ
files = dir(fullfile(script_dir, 'LAP_DC_Motor_PWM_Sweep*.csv'));
if ~isempty(files)
    lap_file = fullfile(script_dir, files(1).name);
else
    [f, p] = uigetfile('*.csv', 'เลือกไฟล์ข้อมูล LAP (LAP_DC_Motor_PWM_Sweep_...csv)');
    if isequal(f, 0), error('ยกเลิกการเลือกไฟล์ข้อมูล'); end
    lap_file = fullfile(p, f);
end

T = readtable(lap_file);

pwm      = T.PWM_Pct;
spd_rads = T.Avg_Speed_rads;
sd_rads  = T.SD_Speed_rads;
spd_rpm  = T.Avg_Speed_RPM;
sd_rpm   = T.SD_Speed_RPM;

%% 2. สร้างกราฟความสัมพันธ์ PWM (%) vs Speed (rad/s และ RPM)
figure('Name', 'LAP PWM Sweep: Speed vs PWM', 'Color', 'w', 'Position', [120, 120, 1150, 460]);

% --- กราฟที่ 1: PWM (%) vs Angular Velocity (rad/s) ---
subplot(1, 2, 1);
hold on; grid on;
% แรเงาช่วงย่านอับ (Deadzone 30% - 60%)
patch([30 60 60 30], [-250 -250 250 250], [0.92 0.92 0.92], ...
    'EdgeColor', 'none', 'DisplayName', 'Deadzone (30%–60%)');
yline(0,  'k--', 'LineWidth', 1.0, 'HandleVisibility', 'off');
xline(50, 'r:',  'LineWidth', 1.4, 'DisplayName', '50% PWM (Zero Avg Voltage)');
errorbar(pwm, spd_rads, sd_rads, '-^', 'Color', '#77AC30', ...
    'LineWidth', 1.8, 'MarkerSize', 6, 'CapSize', 6, 'DisplayName', 'Mean \pm SD');

xlabel('PWM Duty Cycle (%)', 'FontSize', 11);
ylabel('Angular Velocity (rad/s)', 'FontSize', 11);
title('Locked Anti-Phase (LAP): PWM vs Speed (rad/s)', 'FontSize', 12);
xlim([-5, 105]);
ylim([-250, 250]);
legend('Location', 'northeast', 'FontSize', 9);

% --- กราฟที่ 2: PWM (%) vs Motor Speed (RPM) ---
subplot(1, 2, 2);
hold on; grid on;
patch([30 60 60 30], [-2400 -2400 2400 2400], [0.92 0.92 0.92], ...
    'EdgeColor', 'none', 'DisplayName', 'Deadzone (30%–60%)');
yline(0,  'k--', 'LineWidth', 1.0, 'HandleVisibility', 'off');
xline(50, 'r:',  'LineWidth', 1.4, 'DisplayName', '50% PWM (Zero Avg Voltage)');
errorbar(pwm, spd_rpm, sd_rpm, '-o', 'Color', '#0072BD', ...
    'LineWidth', 1.8, 'MarkerSize', 6, 'CapSize', 6, 'DisplayName', 'Mean \pm SD');

xlabel('PWM Duty Cycle (%)', 'FontSize', 11);
ylabel('Motor Speed (RPM)', 'FontSize', 11);
title('Locked Anti-Phase (LAP): PWM vs Speed (RPM)', 'FontSize', 12);
xlim([-5, 105]);
ylim([-2400, 2400]);
legend('Location', 'northeast', 'FontSize', 9);