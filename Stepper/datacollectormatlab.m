clear; clc;
warning('off', 'all');

model = 'datacollector'; % ชื่อไฟล์ .slx ของคุณ
load_system(model);

% --- 1. พารามิเตอร์มอเตอร์และการทดลอง ---
fullStepsPerRev = 200;          % มอเตอร์ 1.8 deg/step = 200 steps/rev
freqList        = 200:200:1600; % ความถี่ 200 ถึง 1600 Hz
numRepeats      = 3;            % เก็บซ้ำความถี่ละ 3 รอบ
simTime         = 5;            % เวลาเก็บข้อมูลต่อ 1 รอบ (วินาทีจริง)

% ตารางโหมด Step Drive: {ชื่อโหมด, ตัวหาร, M0, M1, M2}
modes = {
    'FullStep',  1,  0, 0, 0;
    'HalfStep',  2,  1, 0, 0;
    'Step_1_4',  4,  0, 1, 0;
    'Step_1_8',  8,  1, 1, 0;
    'Step_1_16', 16, 0, 0, 1;
    'Step_1_32', 32, 1, 0, 1
};

% --- 2. ตั้งค่า Simulink (Logging + Real-Time + ค่าเริ่มต้น) ---
set_param(model, 'StopTime', 'inf');
set_param(model, 'LimitDataPoints', 'off');
set_param(model, 'SignalLogging', 'on');
set_param(model, 'SignalLoggingName', 'logsout');
set_param(model, 'ReturnWorkspaceOutputs', 'off'); % ให้ส่ง logsout ลง Base Workspace โดยตรง

try
    set_param(model, 'EnablePacing', 'on');
    set_param(model, 'PacingRate', '1');
catch
end

set_param([model '/EN'], 'Value', '0');                % 0 = เปิดใช้งานไดรเวอร์ (Active-Low)
set_param([model '/DIR'], 'Value', '1');               % กำหนดทิศทางหมุน
set_param([model '/PWM Range(0-100%)'], 'Value', '0'); % ปิด PWM DC motor
set_param([model '/Motor Frequency'], 'Value', '0');
set_param([model '/Stepper Frequency'], 'Value', '0');

AllModesSummary = table();

% --- 3. วนลูปหลักแยกตามโหมด Step Drive (1 รอบลูป = 1 ไฟล์ .mat) ---
for m = 1:size(modes, 1)
    modeName  = modes{m, 1};
    microStep = modes{m, 2};
    m0_val    = modes{m, 3};
    m1_val    = modes{m, 4};
    m2_val    = modes{m, 5};
    
    set_param([model '/M0'], 'Value', num2str(m0_val));
    set_param([model '/M1'], 'Value', num2str(m1_val));
    set_param([model '/M2'], 'Value', num2str(m2_val));
    set_param([model '/Stepper Frequency'], 'Value', '0');
    
    fprintf('\n====================================================================\n');
    fprintf('[%s] เริ่มโหมด: %s (1/%d) | M0=%d, M1=%d, M2=%d\n', ...
        datestr(now, 'HH:MM:SS'), modeName, microStep, m0_val, m1_val, m2_val);
    fprintf('====================================================================\n');
    
    % สั่ง Start Simulink แบบ Real-Time ต่อเนื่องสำหรับโหมดนี้
    set_param(model, 'SimulationCommand', 'start');
    while ~strcmp(get_param(model, 'SimulationStatus'), 'running')
        pause(0.1);
    end
    pause(0.5);
    
    totalSteps = numel(freqList) * numRepeats;
    winLog = struct('freq', cell(1, totalSteps), 'rep', [], ...
                    't_start', [], 't_end', [], 'omega_theo', [], 'rpm_theo', []);
    idxWin = 1;
    
    for f = 1:numel(freqList)
        step_freq = double(freqList(f));
        set_param([model '/Stepper Frequency'], 'Value', num2str(step_freq));
        set_param(model, 'SimulationCommand', 'update'); % บังคับอัปเดตความถี่เข้าโมเดลขณะรัน
        
        stepsPerRev = fullStepsPerRev * microStep;
        revPerSec   = step_freq / stepsPerRev;
        omega_theo  = revPerSec * 2 * pi;
        rpm_theo    = revPerSec * 60;
        
        for rep = 1:numRepeats
            t_start = get_param(model, 'SimulationTime');
            
            for sec = 1:simTime
                pause(1);
                live_w = NaN;
                try
                    rto = get_param([model '/Host Serial Rx1'], 'RuntimeObject');
                    if ~isempty(rto) && rto.NumOutputPorts >= 2
                        live_w = double(rto.OutputPort(2).Data(1));
                    end
                catch
                end
                
                if ~isnan(live_w)
                    fprintf('\r   [%s] %s | %4.0f Hz | รอบ %d/%d (%d/%d s) -> ความเร็วสด: %6.2f rad/s (ทฤษฎี %6.2f)', ...
                        datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, sec, simTime, live_w, omega_theo);
                else
                    fprintf('\r   [%s] %s | %4.0f Hz | รอบ %d/%d -> กำลังเก็บค่า Real-Time %d/%d s...', ...
                        datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, sec, simTime);
                end
                drawnow;
            end
            
            t_end = get_param(model, 'SimulationTime');
            fprintf('\n   [%s] เก็บช่วงข้อมูลแล้ว: %s | %4.0f Hz | รอบ %d/%d (SimTime: %.2f - %.2f s)\n', ...
                datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, t_start, t_end);
            
            winLog(idxWin).freq       = step_freq;
            winLog(idxWin).rep        = rep;
            winLog(idxWin).t_start    = t_start;
            winLog(idxWin).t_end      = t_end;
            winLog(idxWin).omega_theo = omega_theo;
            winLog(idxWin).rpm_theo   = rpm_theo;
            idxWin = idxWin + 1;
        end
    end
    
    % หยุดมอเตอร์และสั่ง Stop Simulink เพื่อดึงข้อมูลทั้งหมดของโหมดนี้
    set_param([model '/Stepper Frequency'], 'Value', '0');
    set_param(model, 'SimulationCommand', 'update');
    pause(0.3);
    set_param(model, 'SimulationCommand', 'stop');
    while ~strcmp(get_param(model, 'SimulationStatus'), 'stopped')
        pause(0.1);
    end
    pause(0.5); % รอให้ Simulink ส่งตัวแปรลง Workspace เสร็จสมบูรณ์
    
    % --- 4. ดึงข้อมูลจาก logsout (รองรับทั้ง logsout โดยตรง และ out.logsout) ---
    if evalin('base', 'exist(''logsout'', ''var'')')
        logsout = evalin('base', 'logsout');
    elseif evalin('base', 'exist(''out'', ''var'')')
        outObj = evalin('base', 'out');
        logsout = outObj.logsout;
    else
        error('ไม่พบตัวแปร logsout ใน Workspace: กรุณาคลิกขวาที่เส้นสัญญาณ Motor Angular Velocity ใน Simulink แล้วเลือก Log Selected Signals');
    end
    
    sigVel  = logsout.getElement('Motor Angular Velocity');
    t_full  = sigVel.Values.Time;
    w_full  = squeeze(sigVel.Values.Data);
    
    hasSig2 = (logsout.numElements >= 2);
    if hasSig2
        sig2_full = squeeze(logsout{2}.Values.Data);
        t_sig2    = logsout{2}.Values.Time;
    else
        sig2_full = [];
        t_sig2    = [];
    end
    
    ModeData    = struct();
    summaryRows = cell(totalSteps, 8);
    
    for k = 1:totalSteps
        f_val   = winLog(k).freq;
        r_val   = winLog(k).rep;
        t0      = winLog(k).t_start;
        t1      = winLog(k).t_end;
        w_theo  = winLog(k).omega_theo;
        rpm_th  = winLog(k).rpm_theo;
        
        idxAll = (t_full >= t0) & (t_full <= t1);
        t_seg  = t_full(idxAll) - t0;
        w_seg  = w_full(idxAll);
        
        if hasSig2
            idxS2    = (t_sig2 >= t0) & (t_sig2 <= t1);
            sig2_seg = sig2_full(idxS2);
        else
            sig2_seg = [];
        end
        
        idxSteady = t_seg >= (simTime * 0.5);
        w_steady  = w_seg(idxSteady);
        if isempty(w_steady), w_steady = w_seg; end
        
        omega_meas = mean(w_steady);
        rpm_meas   = omega_meas * 60 / (2 * pi);
        std_meas   = std(w_steady);
        err_pct    = abs(omega_meas - w_theo) / w_theo * 100;
        
        freqField = sprintf('Freq_%dHz', round(f_val));
        runField  = sprintf('Run%d', r_val);
        
        ModeData.(freqField).(runField).time             = t_seg;
        ModeData.(freqField).(runField).angular_velocity = w_seg;
        ModeData.(freqField).(runField).signal2          = sig2_seg;
        ModeData.(freqField).(runField).omega_theo       = w_theo;
        ModeData.(freqField).(runField).rpm_theo         = rpm_th;
        ModeData.(freqField).(runField).omega_meas       = omega_meas;
        ModeData.(freqField).(runField).rpm_meas         = rpm_meas;
        ModeData.(freqField).(runField).std_meas         = std_meas;
        ModeData.(freqField).(runField).err_pct          = err_pct;
        
        summaryRows(k, :) = {modeName, microStep, f_val, r_val, w_theo, omega_meas, std_meas, err_pct};
    end
    
    ModeSummaryTable = cell2table(summaryRows, ...
        'VariableNames', {'Mode', 'MicrostepDiv', 'Freq_Hz', 'Run', 'Theo_rad_s', 'Meas_rad_s', 'Std_rad_s', 'Error_Pct'});
    
    % --- 5. บันทึกไฟล์ .mat แยกเฉพาะตามโหมด Step Drive ---
    fileName = sprintf('Lab2_2_%s.mat', modeName);
    save(fileName, 'modeName', 'microStep', 'm0_val', 'm1_val', 'm2_val', ...
         'ModeData', 'ModeSummaryTable', 't_full', 'w_full', 'sig2_full', 'logsout', '-v7.3');
    
    fprintf('\n[%s] >>> SAVE ไฟล์สำเร็จ: %s (รวมครบ %d ความถี่ x %d รอบ) <<<\n', ...
        datestr(now, 'HH:MM:SS'), fileName, numel(freqList), numRepeats);
    drawnow;
    
    AllModesSummary = [AllModesSummary; ModeSummaryTable]; %#ok<AGROW>
    pause(1);
end

% --- 6. ปิดการทำงานไดรเวอร์และบันทึกตารางสรุปรวม ---
set_param([model '/Stepper Frequency'], 'Value', '0');
set_param([model '/EN'], 'Value', '1');

disp(AllModesSummary);
save('Lab2_2_AllModesSummary.mat', 'AllModesSummary', '-v7.3');
fprintf('[%s] >>> SAVE ตารางสรุปรวมทั้งหมดสำเร็จ: Lab2_2_AllModesSummary.mat <<<\n', datestr(now, 'HH:MM:SS'));