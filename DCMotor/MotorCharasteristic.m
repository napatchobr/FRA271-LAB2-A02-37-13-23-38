%% สคริปต์สร้างกราฟ DC Motor Characteristics (4 แกนตั้งในกราฟเดียวตามรูปแบบตัวอย่าง)
% อ่านข้อมูลจากไฟล์ No-Load Sweep และ Stall Torque Test ที่ความถี่ 2,000 Hz
clear; clc; close all;

%% 1. กำหนดพารามิเตอร์ทางกายภาพของชุดทดลอง
r_arm    = 0.10;   % ความยาวแขนวัดแรงบิดจากจุดศูนย์กลางเพลาถึงจุดกดตาชั่ง (m) เช่น 10 cm = 0.10 m
V_supply = 12.0;   % แรงดันไฟเลี้ยงหลักของวงจรขับมอเตอร์ (V)
g        = 9.81;   % ความเร่งเนื่องจากแรงโน้มถ่วง (m/s^2)

% ค้นหาไฟล์ในโฟลเดอร์เดียวกับสคริปต์ .m นี้
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end

nl_file    = fullfile(script_dir, '2000HzDC_Motor_PWM_Sweep_20261126_000732.csv');
stall_file = fullfile(script_dir, 'StallTorqueCurrent.csv');

% หากไม่พบไฟล์ ให้เปิดหน้าต่างเลือกไฟล์อัตโนมัติ
if ~isfile(nl_file)
    [f1, p1] = uigetfile('*.csv', 'เลือกไฟล์ No-Load Sweep (2000HzDC_Motor_PWM_Sweep_...csv)');
    if isequal(f1, 0), error('ยกเลิกการเลือกไฟล์ No-Load Sweep'); end
    nl_file = fullfile(p1, f1);
end
if ~isfile(stall_file)
    [f2, p2] = uigetfile('*.csv', 'เลือกไฟล์ Stall Torque (StallTorqueCurrent.csv)');
    if isequal(f2, 0), error('ยกเลิกการเลือกไฟล์ Stall Torque'); end
    stall_file = fullfile(p2, f2);
end

%% 2. นำเข้าข้อมูล No-Load PWM Sweep
T_nl      = readtable(nl_file);
pwm_nl    = T_nl.PWM_Pct;
curr_nl   = T_nl.Avg_Current_A;
speed_rad = abs(T_nl.Avg_Speed_rads);   % ใช้ขนาดความเร็วเชิงมุม (rad/s)
speed_rpm = abs(T_nl.Avg_Speed_RPM);    % ใช้ขนาดความเร็วรอบ (RPM)

% หักค่าออฟเซ็ตกระแสคงค้างที่ 0% PWM
I_offset_nl  = curr_nl(pwm_nl == 0);
curr_nl_corr = curr_nl - I_offset_nl;

%% 3. นำเข้าข้อมูล Stall Torque Test (3 รอบ: แถวที่ 3 ถึง 23, คอลัมน์ A ถึง K)
raw_st    = readmatrix(stall_file, 'Range', 'A3:K23');
pwm_st    = raw_st(:, 1);
curr_st_3 = raw_st(:, [2, 6, 10]);      % กระแสทั้ง 3 รอบ (A)
wght_st_3 = raw_st(:, [3, 7, 11]);      % น้ำหนักทั้ง 3 รอบ (g)

avg_curr_st = mean(curr_st_3, 2);
avg_wght_st = mean(wght_st_3, 2);

% หักค่าออฟเซ็ตกระแสคงค้างที่ 0% PWM และคำนวณแรงบิดหยุดหมุน (N.m)
I_offset_st  = avg_curr_st(pwm_st == 0);
curr_st_corr = avg_curr_st - I_offset_st;
force_st     = (avg_wght_st / 1000) * g;    % แรงกดบนตาชั่ง (N)
torque_st    = force_st * r_arm;            % แรงบิดหยุดหมุน (N.m)

%% 4. คำนวณกราฟคุณลักษณะทั้ง 4 เส้นที่ 100% PWM (Rated Voltage)
idx_nl_100 = find(pwm_nl == 100, 1);
idx_st_100 = find(pwm_st == 100, 1);

w0_100    = speed_rad(idx_nl_100);          % ความเร็วไร้ภาระ (rad/s)
rpm0_100  = speed_rpm(idx_nl_100);          % ความเร็วไร้ภาระ (RPM)
I0_100    = curr_nl_corr(idx_nl_100);       % กระแสไร้ภาระ (A)
tau_s_100 = torque_st(idx_st_100);          % แรงบิดหยุดหมุนสูงสุด (N.m)
Is_100    = curr_st_corr(idx_st_100);       % กระแสหยุดหมุนสูงสุด (A)

% สร้างเวกเตอร์แรงบิดตั้งแต่ 0 ถึง Stall Torque (300 จุด)
tau   = linspace(0, tau_s_100, 300);

% สมการคุณลักษณะของ DC Motor
rpm    = rpm0_100 * (1 - tau / tau_s_100);                  % 1) Speed (rpm)
omega  = w0_100   * (1 - tau / tau_s_100);                  %    Angular Velocity (rad/s)
I_arm  = I0_100 + (Is_100 - I0_100) * (tau / tau_s_100);    % 2) Current (A)
P_mech = tau .* omega;                                      % 3) Mechanical Power (W)
P_elec = V_supply * I_arm;                                  %    Electrical Input Power (W)
Eff    = (P_mech ./ P_elec) * 100;                          % 4) Efficiency (%)

% แสดงสรุปค่าสำคัญใน Command Window
[P_max, idx_pmax]     = max(P_mech);
[Eff_max, idx_effmax] = max(Eff);
fprintf('=== สรุปค่าคุณลักษณะมอเตอร์ที่ 100%% PWM (r = %.2f m, V = %.1f V) ===\n', r_arm, V_supply);
fprintf('No-Load Speed (w0)   : %.2f rad/s (%.2f rpm)\n', w0_100, rpm0_100);
fprintf('No-Load Current (I0) : %.4f A\n', I0_100);
fprintf('Stall Torque         : %.4f Nm\n', tau_s_100);
fprintf('Stall Current (Is)   : %.4f A\n', Is_100);
fprintf('Max Mechanical Power : %.2f W @ %.4f Nm\n', P_max, tau(idx_pmax));
fprintf('Max Efficiency       : %.2f %% @ %.4f Nm\n', Eff_max, tau(idx_effmax));

%% 5. พล็อตกราฟ Motor performance characteristics (4 เส้น 4 แกนตั้งในกรอบเดียว)
figure('Name', 'Motor performance characteristics', 'Color', 'w', 'Position', [150, 120, 780, 520]);

% พิกัดกรอบกราฟหลัก (เว้นพื้นที่ด้านขวาไว้สำหรับแกน Current, Power, Efficiency)
pos = [0.11, 0.13, 0.55, 0.78];

% กำหนดเพดานสูงสุดของแต่ละแกน Y (เผื่อพื้นที่ด้านบน 35% ให้ Legend ไม่ทับเส้นกราฟ)
rpm_ylim = ceil((rpm0_100 * 1.35) / 500) * 500;
I_ylim   = ceil((Is_100   * 1.35) * 2) / 2;
P_ylim   = ceil((P_max    * 1.35) * 2) / 2;
Eff_ylim = 100;

% --- แกนหลักที่ 1 (ซ้าย): Speed (rpm) และแกน X: Torque (Nm) ---
ax1 = axes('Position', pos, 'Color', 'w', 'Box', 'off', 'TickDir', 'in', 'FontSize', 10);
hold(ax1, 'on');
p1 = plot(ax1, tau, rpm, 'k-', 'LineWidth', 2.2, 'DisplayName', 'Speed');
% วาดเส้นกรอบด้านบนปิดกล่องให้เรียบร้อยโดยไม่ให้ขีดสเกลด้านซ้ายซ้อนกับแกนขวา
line(ax1, [0, tau_s_100], [rpm_ylim, rpm_ylim], 'Color', 'k', 'LineWidth', 0.5, 'HandleVisibility', 'off');
xlim(ax1, [0, tau_s_100]);
ylim(ax1, [0, rpm_ylim]);
xlabel(ax1, 'Torque (Nm)', 'FontSize', 11);
ylabel(ax1, 'Speed (rpm)', 'FontSize', 11);
title(ax1, 'Motor performance characteristics', 'FontSize', 12, 'FontWeight', 'normal');

% --- แกนที่ 2 (ขวาชิดกรอบ): Current (A) ---
ax2 = axes('Position', pos, 'Color', 'none', 'XColor', 'none', ...
           'YAxisLocation', 'right', 'YColor', 'k', 'Box', 'off', 'TickDir', 'in', 'FontSize', 10);
hold(ax2, 'on');
xlim(ax2, [0, tau_s_100]);
ylim(ax2, [0, I_ylim]);
ylabel(ax2, 'Current (A)', 'FontSize', 11);

% พล็อตเส้น Current, Power และ Efficiency บนพิกัด X เดียวกัน
p2 = plot(ax2, tau, I_arm, '-', 'Color', [1.0, 0.65, 0.0], 'LineWidth', 2.2, 'DisplayName', 'Current');
p3 = plot(ax2, tau, P_mech * (I_ylim / P_ylim),   'b-', 'LineWidth', 2.2, 'DisplayName', 'Power');
p4 = plot(ax2, tau, Eff    * (I_ylim / Eff_ylim), '-', 'Color', [0.0, 0.70, 0.0], 'LineWidth', 2.2, 'DisplayName', 'Efficiency');

% --- แกนที่ 3 (ขวาถัดออกมา): Power (W) ---
ax3 = axes('Position', [pos(1), pos(2), pos(3) + 0.105, pos(4)], ...
           'Color', 'none', 'XColor', 'none', 'YAxisLocation', 'right', ...
           'YColor', 'k', 'Box', 'off', 'TickDir', 'out', 'FontSize', 10);
ylim(ax3, [0, P_ylim]);
ylabel(ax3, 'Power (W)', 'FontSize', 11);

% --- แกนที่ 4 (ขวาสุด): Efficiency (%) ---
ax4 = axes('Position', [pos(1), pos(2), pos(3) + 0.210, pos(4)], ...
           'Color', 'none', 'XColor', 'none', 'YAxisLocation', 'right', ...
           'YColor', 'k', 'Box', 'off', 'TickDir', 'out', 'FontSize', 10);
ylim(ax4, [0, Eff_ylim]);
ylabel(ax4, 'Efficiency (%)', 'FontSize', 11);

% แสดงกล่องคำอธิบายเส้นกราฟ (Legend) มุมขวาบน
legend(ax1, [p1, p2, p3, p4], {'Speed', 'Current', 'Power', 'Efficiency'}, ...
       'Location', 'northeast', 'Box', 'on', 'FontSize', 10);