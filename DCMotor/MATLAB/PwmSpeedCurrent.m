%% สคริปต์สั่งเปลี่ยน PWM (0-100%) อัตโนมัติ เก็บค่าซ้ำ 3 รอบ (Current, rad/s, RPM) บันทึก CSV และพล็อตกราฟ
modelName     = 'MotorXploer';                          % ชื่อไฟล์ .slx ของคุณ
pwmBlockPath  = 'MotorXploer/PWM Range(0-100%)';        % <-- เช็กด้วยคำสั่ง gcb แล้วแก้ให้ตรง
duty_list     = 0:5:100;                                % ระดับ % Duty Cycle (0, 5, 10, ..., 100)
num_trials    = 3;                                      % จำนวนรอบที่ทำซ้ำ (3 รอบ)
settle_time   = 2.0;                                    % เวลารอให้มอเตอร์เร่งรอบจนนิ่ง (วินาที)
sample_time   = 3.0;                                    % เวลาเก็บค่าเฉลี่ยในแต่ละจุด (วินาที)

% ตรวจสอบว่า Simulink กำลัง Run อยู่หรือไม่
if ~strcmp(get_param(modelName, 'SimulationStatus'), 'running')
    error('กรุณากด Run โมเดล MotorXploer.slx (และรอ Auto-Zero 2 วินาที) ก่อนรันโค้ดนี้');
end

num_steps = length(duty_list);
% เตรียมตัวแปรเมทริกซ์เก็บข้อมูล [แถว = ระดับ PWM, คอลัมน์ = รอบที่ 1..3]
raw_speed_rads = zeros(num_steps, num_trials);
raw_speed_rpm  = zeros(num_steps, num_trials);
raw_current_A  = zeros(num_steps, num_trials);

disp('=== เริ่มกระบวนการทดสอบอัตโนมัติ 3 รอบ ===');

for trial = 1:num_trials
    fprintf('\n--- กำลังทำงานรอบที่ %d / %d ---\n', trial, num_trials);
    
    for i = 1:num_steps
        duty = duty_list(i);
        
        % 1. สั่งเปลี่ยนค่า PWM (%) ใน Simulink อัตโนมัติ (0 ถึง 100)
        set_param(pwmBlockPath, 'Value', num2str(duty));
        fprintf('  [รอบ %d] ตั้งค่า PWM = %3d%% -> รอความเร็วนิ่ง %.1f วิ...\n', ...
            trial, duty, settle_time);
        pause(settle_time);
        
        % 2. เก็บข้อมูลตามเวลาที่กำหนด
        pause(sample_time);
        
        % 3. หยุดชั่วคราวเพื่อดึงข้อมูลจาก To Workspace แล้วรันต่อทันที
        set_param(modelName, 'SimulationCommand', 'pause');
        pause(0.15);
        out = evalin('base', 'out');
        ts = out.dc_data;
        set_param(modelName, 'SimulationCommand', 'continue');
        
        % 4. คัดเฉพาะข้อมูลช่วง sample_time วินาทีล่าสุด
        idx = ts.Time >= (ts.Time(end) - sample_time);
        data_win = double(ts.Data(idx, :)); % [Speed_rads, Current_A]
        
        speed_rads = mean(data_win(:, 1));
        speed_rpm  = speed_rads * 60 / (2*pi);
        curr_A     = mean(data_win(:, 2));
        
        raw_speed_rads(i, trial) = speed_rads;
        raw_speed_rpm(i, trial)  = speed_rpm;
        raw_current_A(i, trial)  = curr_A;
        
        fprintf('           บันทึกผล: Speed = %.2f rad/s (%.2f RPM) | Current = %.4f A\n', ...
            speed_rads, speed_rpm, curr_A);
    end
    
    % สั่งหยุดมอเตอร์พัก 2 วินาที ก่อนเริ่มรอบถัดไป
    set_param(pwmBlockPath, 'Value', '0');
    pause(2.0);
end

disp('=== เก็บข้อมูลครบ 3 รอบเรียบร้อย กำลังคำนวณค่าเฉลี่ย บันทึก CSV และสร้างกราฟ ===');

%% คำนวณค่าเฉลี่ย (Mean) และส่วนเบี่ยงเบนมาตรฐาน (SD) จากทั้ง 3 รอบ
avg_speed_rads = mean(raw_speed_rads, 2);
sd_speed_rads  = std(raw_speed_rads, 0, 2);

avg_speed_rpm  = mean(raw_speed_rpm, 2);
sd_speed_rpm   = std(raw_speed_rpm, 0, 2);

avg_current_A  = mean(raw_current_A, 2);
sd_current_A   = std(raw_current_A, 0, 2);

% สร้างตารางสรุปผล (PWM %, Current, Speed rad/s, Speed RPM)
SummaryTable = table(duty_list', ...
    raw_current_A(:,1), raw_current_A(:,2), raw_current_A(:,3), avg_current_A, sd_current_A, ...
    raw_speed_rads(:,1), raw_speed_rads(:,2), raw_speed_rads(:,3), avg_speed_rads, sd_speed_rads, ...
    raw_speed_rpm(:,1), raw_speed_rpm(:,2), raw_speed_rpm(:,3), avg_speed_rpm, sd_speed_rpm, ...
    'VariableNames', {'PWM_Pct', ...
                      'Curr_R1_A', 'Curr_R2_A', 'Curr_R3_A', 'Avg_Current_A', 'SD_Current_A', ...
                      'Speed_R1_rads', 'Speed_R2_rads', 'Speed_R3_rads', 'Avg_Speed_rads', 'SD_Speed_rads', ...
                      'Speed_R1_RPM', 'Speed_R2_RPM', 'Speed_R3_RPM', 'Avg_Speed_RPM', 'SD_Speed_RPM'});

disp(SummaryTable);

%% บันทึกข้อมูลเป็นไฟล์ CSV ลงในโฟลเดอร์ปัจจุบันของ MATLAB
timestamp_str = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
csv_filename  = sprintf('DC_Motor_PWM_Sweep_%s.csv', timestamp_str);
writetable(SummaryTable, csv_filename);
fprintf('บันทึกไฟล์ CSV สำเร็จ: %s (อยู่ในโฟลเดอร์ %s)\n', csv_filename, pwd);

%% พล็อตกราฟพร้อมแถบความคลาดเคลื่อน (Error Bar)
figure('Name', 'PWM Duty Cycle Sweep (3-Trial Average)', 'Color', 'w', 'Position', [100 100 1200 380]);

% กราฟที่ 1: PWM (%) vs Current (A)
subplot(1, 3, 1);
errorbar(duty_list, avg_current_A, sd_current_A, '-s', 'Color', '#D95319', 'LineWidth', 1.5, 'MarkerSize', 6, 'CapSize', 8);
xlabel('PWM Duty Cycle (%)');
ylabel('Motor Current (A)');
title('PWM vs Current (Mean \pm SD)');
xlim([-5 105]); grid on;

% กราฟที่ 2: PWM (%) vs Speed (rad/s)
subplot(1, 3, 2);
errorbar(duty_list, avg_speed_rads, sd_speed_rads, '-^', 'Color', '#77AC30', 'LineWidth', 1.5, 'MarkerSize', 6, 'CapSize', 8);
xlabel('PWM Duty Cycle (%)');
ylabel('Angular Velocity (rad/s)');
title('PWM vs Speed (rad/s)');
xlim([-5 105]); grid on;

% กราฟที่ 3: PWM (%) vs Speed (RPM)
subplot(1, 3, 3);
errorbar(duty_list, avg_speed_rpm, sd_speed_rpm, '-o', 'Color', '#0072BD', 'LineWidth', 1.5, 'MarkerSize', 6, 'CapSize', 8);
xlabel('PWM Duty Cycle (%)');
ylabel('Motor Speed (RPM)');
title('PWM vs Speed (RPM)');
xlim([-5 105]); grid on;