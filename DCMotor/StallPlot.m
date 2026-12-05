%% สคริปต์พล็อตกราฟแสดงความสัมพันธ์ของ Stall Torque (อ่านข้อมูล 3 รอบจาก StallTorqueCurrent.csv)
clear; clc; close all;

%% 1. กำหนดพารามิเตอร์ทางกายภาพของชุดทดลอง
r_arm = 0.11;   % ความยาวแขนวัดแรงบิดจากจุดศูนย์กลางเพลาถึงจุดกดตาชั่ง (m) เช่น 10 cm = 0.10 m
g     = 9.81;   % ความเร่งเนื่องจากแรงโน้มถ่วง (m/s^2)

% ค้นหาไฟล์ StallTorqueCurrent.csv ในโฟลเดอร์เดียวกับสคริปต์ .m นี้
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
stall_file = fullfile(script_dir, 'StallTorqueCurrent.csv');

if ~isfile(stall_file)
    [f, p] = uigetfile('*.csv', 'เลือกไฟล์ Stall Torque (StallTorqueCurrent.csv)');
    if isequal(f, 0), error('ยกเลิกการเลือกไฟล์ข้อมูล'); end
    stall_file = fullfile(p, f);
end

%% 2. นำเข้าข้อมูลและคำนวณค่าสถิติจากทั้ง 3 รอบ (แถวที่ 3 ถึง 23, คอลัมน์ A ถึง K)
raw_data  = readmatrix(stall_file, 'Range', 'A3:K23');
pwm       = raw_data(:, 1);                 % ระดับ PWM Duty Cycle (0 - 100%)
curr_3    = raw_data(:, [2, 6, 10]);        % กระแสไฟฟ้าทั้ง 3 รอบ (A)
wght_3    = raw_data(:, [3, 7, 11]);        % น้ำหนักบนตาชั่งทั้ง 3 รอบ (g)

% หักค่าออฟเซ็ตกระแสเริ่มต้นที่ 0% PWM
curr_offset = mean(curr_3(pwm == 0, :), 'all');
curr_3_corr = curr_3 - curr_offset;

% คำนวณแรงกด (N) และแรงบิดหยุดหมุน (N.m และ mN.m)
force_3      = (wght_3 / 1000) * g;
torque_3_Nm  = force_3 * r_arm;
torque_3_mNm = torque_3_Nm * 1000;

% คำนวณค่าเฉลี่ย (Mean) และส่วนเบี่ยงเบนมาตรฐาน (SD)
avg_curr    = mean(curr_3_corr, 2);
sd_curr     = std(curr_3_corr, 0, 2);

avg_tau_mNm = mean(torque_3_mNm, 2);
sd_tau_mNm  = std(torque_3_mNm, 0, 2);

%% 3. วิเคราะห์การถดถอยเชิงเส้น (Linear Regression) ในช่วงทำงาน 20% - 100% PWM
idx_act = pwm >= 20;

% ความสัมพันธ์ที่ 1: Stall Torque (mN.m) vs PWM (%)
p_tp   = polyfit(pwm(idx_act), avg_tau_mNm(idx_act), 1);
y_tp   = polyval(p_tp, pwm(idx_act));
r2_tp  = 1 - sum((avg_tau_mNm(idx_act) - y_tp).^2) / sum((avg_tau_mNm(idx_act) - mean(avg_tau_mNm(idx_act))).^2);

% ความสัมพันธ์ที่ 2: Stall Current (A) vs PWM (%) [ช่วง 0% - 100%]
p_cp   = polyfit(pwm, avg_curr, 1);
y_cp   = polyval(p_cp, pwm);
r2_cp  = 1 - sum((avg_curr - y_cp).^2) / sum((avg_curr - mean(avg_curr)).^2);

% ความสัมพันธ์ที่ 3: Stall Torque (mN.m) vs Stall Current (A) -> ความชันคือ Kt
p_tc   = polyfit(avg_curr(idx_act), avg_tau_mNm(idx_act), 1);
y_tc   = polyval(p_tc, avg_curr(idx_act));
r2_tc  = 1 - sum((avg_tau_mNm(idx_act) - y_tc).^2) / sum((avg_tau_mNm(idx_act) - mean(avg_tau_mNm(idx_act))).^2);

Kt_mNm = p_tc(1);           % ค่าคงตัวแรงบิด (mN.m/A)
Kt_Nm  = Kt_mNm / 1000;     % ค่าคงตัวแรงบิด (N.m/A)

fprintf('=== สรุปผลการวิเคราะห์ Stall Torque (r = %.2f m) ===\n', r_arm);
fprintf('Max Stall Torque (100%% PWM)  : %.2f ± %.2f mN.m (%.4f N.m)\n', avg_tau_mNm(end), sd_tau_mNm(end), avg_tau_mNm(end)/1000);
fprintf('Max Stall Current (100%% PWM) : %.3f ± %.3f A\n', avg_curr(end), sd_curr(end));
fprintf('Torque Constant (Kt)         : %.2f mN.m/A (%.5f N.m/A), R^2 = %.4f\n', Kt_mNm, Kt_Nm, r2_tc);

%% 4. สร้างกราฟความสัมพันธ์ทั้ง 3 รูปแบบ
figure('Name', 'Stall Torque Relationships', 'Color', 'w', 'Position', [80, 140, 1320, 430]);

% --- กราฟที่ 1: Stall Torque (mN.m) vs PWM Duty Cycle (%) ---
subplot(1, 3, 1);
hold on; grid on;
errorbar(pwm, avg_tau_mNm, sd_tau_mNm, '-o', 'Color', '#0072BD', ...
         'LineWidth', 1.8, 'MarkerSize', 6, 'CapSize', 5, 'DisplayName', 'Mean \pm SD (3 Trials)');
pwm_fit = linspace(15, 100, 100);
plot(pwm_fit, polyval(p_tp, pwm_fit), 'r--', 'LineWidth', 1.4, ...
     'DisplayName', sprintf('Linear Fit (R^2 = %.4f)', r2_tp));
xlabel('PWM Duty Cycle (%)', 'FontSize', 11);
ylabel('Stall Torque (mN\cdotm)', 'FontSize', 11);
title('1. Stall Torque vs. PWM Duty Cycle', 'FontSize', 11.5);
xlim([-5, 105]);
legend('Location', 'northwest', 'FontSize', 9);

% --- กราฟที่ 2: Stall Current (A) vs PWM Duty Cycle (%) ---
subplot(1, 3, 2);
hold on; grid on;
errorbar(pwm, avg_curr, sd_curr, '-s', 'Color', '#D95319', ...
         'LineWidth', 1.8, 'MarkerSize', 6, 'CapSize', 5, 'DisplayName', 'Mean \pm SD (3 Trials)');
plot(pwm, polyval(p_cp, pwm), 'k--', 'LineWidth', 1.4, ...
     'DisplayName', sprintf('Linear Fit (R^2 = %.4f)', r2_cp));
xlabel('PWM Duty Cycle (%)', 'FontSize', 11);
ylabel('Stall Current (A)', 'FontSize', 11);
title('2. Stall Current vs. PWM Duty Cycle', 'FontSize', 11.5);
xlim([-5, 105]);
legend('Location', 'northwest', 'FontSize', 9);

% --- กราฟที่ 3: Stall Torque (mN.m) vs Armature Current (A) ---
subplot(1, 3, 3);
hold on; grid on;
errorbar(avg_curr, avg_tau_mNm, sd_tau_mNm, '-^', 'Color', '#77AC30', ...
         'LineWidth', 1.8, 'MarkerSize', 6, 'CapSize', 5, 'DisplayName', 'Mean \pm SD');
curr_fit = linspace(0.5, max(avg_curr), 100);
plot(curr_fit, polyval(p_tc, curr_fit), 'r--', 'LineWidth', 1.4, ...
     'DisplayName', sprintf('K_t = %.2f mN\\cdotm/A (R^2 = %.4f)', Kt_mNm, r2_tc));
xlabel('Stall Current (A)', 'FontSize', 11);
ylabel('Stall Torque (mN\cdotm)', 'FontSize', 11);
title('3. Stall Torque vs. Armature Current', 'FontSize', 11.5);
legend('Location', 'northwest', 'FontSize', 9);