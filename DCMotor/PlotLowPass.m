clear; clc; close all;

% 1. โหลดไฟล์ข้อมูล (จะได้ตัวแปรชื่อ 'data' ใน Workspace)
load('PWM50AngularVelLowPass.mat');

% 2. ดึงสัญญาณและพารามิเตอร์จาก Dataset
ts_vel_raw = data{1}.Values;   % Motor Angular Velocity (Host Serial Rx1)
ts_ps_sim  = data{2}.Values;   % PS-Simulink Converter (V)
pwm_val    = data{3}.Values;   % Parameter: PWM = 50%
ts_mux     = data{4}.Values;   % Mux [22106 x 2]
ts_mov_avg = data{5}.Values;   % Moving Average

% 3. พลอตเปรียบเทียบสัญญาณหลัก
figure('Name', 'Motor Angular Velocity & Low-Pass Analysis', 'Color', 'w', 'Position', [100 100 950 600]);
tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

% กราฟบน: เปรียบเทียบค่าดิบ (Serial Rx) กับสัญญาณจาก PS-Simulink Converter
nexttile;
plot(ts_vel_raw.Time, ts_vel_raw.Data, 'Color', [0.6 0.6 0.6 0.6], 'LineWidth', 0.8, ...
    'DisplayName', 'Motor Angular Velocity (Raw)');
hold on;
plot(ts_ps_sim.Time, ts_ps_sim.Data, 'b-', 'LineWidth', 1.5, ...
    'DisplayName', 'PS-Simulink Converter (V)');
hold off;
grid on;
ylabel('Amplitude / Velocity');
title(sprintf('Motor Response at PWM = %g%%', pwm_val));
legend('Location', 'best');

% กราฟล่าง: สัญญาณจาก Mux (2 Channels) และ Moving Average
nexttile;
plot(ts_mux.Time, ts_mux.Data(:, 1), 'Color', [0.2 0.5 0.8], 'LineWidth', 1.0, ...
    'DisplayName', 'Mux Ch1 (Raw Velocity)');
hold on;
plot(ts_mov_avg.Time, ts_mov_avg.Data, 'r--', 'LineWidth', 1.4, ...
    'DisplayName', 'Moving Average (To Workspace1)');
hold off;
grid on;
xlabel('Time (s)');
ylabel('Amplitude');
title('Mux & Moving Average Signals');
legend('Location', 'best');