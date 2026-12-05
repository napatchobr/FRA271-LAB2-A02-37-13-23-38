clear; clc;
warning('off', 'all');

model = 'datacollector'; % ชื่อไฟล์ .slx ของคุณ
load_system(model);

% --- 1. พารามิเตอร์มอเตอร์และการทดสอบแบบกระชาก (1/8 ถึง 1/32) ---
fullStepsPerRev = 200;    % มอเตอร์ 1.8 deg/step = 200 steps/rev
startFreq       = 200;    % ความถี่เริ่มต้น (Hz)
freqStep        = 200;    % เพิ่มความถี่ทีละ 400 Hz
maxFreq         = 35000;  % เพดานสูงสุด 20 kHz
numRepeats      = 3;      % เก็บซ้ำความถี่ละ 3 รอบ
simTime         = 5;      % เวลาเก็บข้อมูลต่อ 1 รอบ (วินาทีจริง)
restTime        = 1.5;    % เวลาพักให้มอเตอร์หยุดสนิท (0 Hz) ก่อนกระชากรอบถัดไป
stallThreshold  = 85.0;   % เกณฑ์ถือว่ามอเตอร์เกิด Stall Lost Step (%)

% ตารางโหมด Step Drive: {ชื่อโหมด, ตัวหาร, M0, M1, M2}
modes = {
    'Step_1_8',  8,  1, 1, 0;
    'Step_1_16', 16, 0, 0, 1;
    'Step_1_32', 32, 1, 0, 1
};

% --- 2. ตั้งค่า Simulink (Logging + Real-Time + ค่าเริ่มต้น) ---
set_param(model, 'StopTime', 'inf');
set_param(model, 'LimitDataPoints', 'off');
set_param(model, 'SignalLogging', 'on');
set_param(model, 'SignalLoggingName', 'logsout');
set_param(model, 'ReturnWorkspaceOutputs', 'off');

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

AllModesSummary  = table();
stallSummaryRows = cell(size(modes, 1), 4);

% --- 3. วนลูปหลักแยกตามโหมด Step Drive ---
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
    
    stepsPerRev    = fullStepsPerRev * microStep;
    radPerMicroStp = (2 * pi) / stepsPerRev;
    
    fprintf('\n====================================================================\n');
    fprintf('[%s] เริ่มโหมด: %s (1/%d) | เพิ่มทีละ %d Hz จนกว่าจะเจอ Stall\n', ...
        datestr(now, 'HH:MM:SS'), modeName, microStep, freqStep);
    fprintf('====================================================================\n');
    
    set_param(model, 'SimulationCommand', 'start');
    while ~strcmp(get_param(model, 'SimulationStatus'), 'running')
        pause(0.1);
    end
    pause(0.5);
    
    winLog = struct('freq', {}, 'rep', {}, 't_start', {}, 't_end', {}, 'omega_theo', {}, 'rpm_theo', {});
    idxWin = 1;
    
    step_freq      = double(startFreq);
    foundStallFreq = NaN;
    
    while step_freq <= maxFreq
        revPerSec  = step_freq / stepsPerRev;
        omega_theo = revPerSec * 2 * pi;
        rpm_theo   = revPerSec * 60;
        stallCount = 0;
        
        for rep = 1:numRepeats
            % 1) รีเซ็ตเป็น 0 Hz ให้มอเตอร์หยุดนิ่งสนิทก่อนสั่งกระชาก
            set_param([model '/Stepper Frequency'], 'Value', '0');
            set_param(model, 'SimulationCommand', 'update');
            pause(restTime);
            
            % 2) สั่งเปลี่ยนความถี่ฉับพลัน (0 -> step_freq) และเริ่มจับเวลาทันที
            t_start = get_param(model, 'SimulationTime');
            set_param([model '/Stepper Frequency'], 'Value', num2str(step_freq));
            set_param(model, 'SimulationCommand', 'update');
            
            liveSamples = [];
            for sec = 1:simTime
                pause(1);
                live_w = NaN;
                try
                    rto = get_param([model '/Host Serial Rx1'], 'RuntimeObject');
                    if ~isempty(rto) && rto.NumOutputPorts >= 2
                        live_w = abs(double(rto.OutputPort(2).Data(1)));
                    end
                catch
                end
                
                if ~isnan(live_w)
                    if sec > (simTime * 0.5)
                        liveSamples(end+1) = live_w; %#ok<AGROW>
                    end
                    live_loss = max(0, (1 - live_w / omega_theo) * 100);
                    fprintf('\r   [%s] %s | 0 -> %5.0f Hz | รอบ %d/%d (%d/%d s) -> w = %6.2f/%6.2f rad/s | Loss ~ %5.1f%%', ...
                        datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, sec, simTime, live_w, omega_theo, live_loss);
                else
                    fprintf('\r   [%s] %s | 0 -> %5.0f Hz | รอบ %d/%d -> เก็บค่า %d/%d s...', ...
                        datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, sec, simTime);
                end
                drawnow;
            end
            
            t_end = get_param(model, 'SimulationTime');
            fprintf('\n   [%s] จบรอบกระชาก: %s | 0 -> %5.0f Hz | รอบ %d/%d (SimTime: %.2f - %.2f s)\n', ...
                datestr(now, 'HH:MM:SS'), modeName, step_freq, rep, numRepeats, t_start, t_end);
            
            winLog(idxWin).freq       = step_freq;
            winLog(idxWin).rep        = rep;
            winLog(idxWin).t_start    = t_start;
            winLog(idxWin).t_end      = t_end;
            winLog(idxWin).omega_theo = omega_theo;
            winLog(idxWin).rpm_theo   = rpm_theo;
            idxWin = idxWin + 1;
            
            if ~isempty(liveSamples)
                estLossPct = (1 - mean(liveSamples) / omega_theo) * 100;
                if estLossPct >= stallThreshold
                    stallCount = stallCount + 1;
                end
            end
        end
        
        if stallCount == numRepeats
            foundStallFreq = step_freq;
            fprintf('   [%s] >>> เจอ STALL LOST STEP ที่ %.0f Hz (ครบ %d รอบ) หยุดเพิ่มความถี่โหมด %s <<<\n', ...
                datestr(now, 'HH:MM:SS'), step_freq, numRepeats, modeName);
            break;
        end
        
        step_freq = step_freq + freqStep;
    end
    
    % หยุดมอเตอร์และสั่ง Stop Simulink
    set_param([model '/Stepper Frequency'], 'Value', '0');
    set_param(model, 'SimulationCommand', 'update');
    pause(0.3);
    set_param(model, 'SimulationCommand', 'stop');
    while ~strcmp(get_param(model, 'SimulationStatus'), 'stopped')
        pause(0.1);
    end
    pause(0.5);
    
    % --- 4. ดึงข้อมูลและคำนวณ Lost Steps ---
    if evalin('base', 'exist(''logsout'', ''var'')')
        logsout = evalin('base', 'logsout');
    elseif evalin('base', 'exist(''out'', ''var'')')
        outObj  = evalin('base', 'out');
        logsout = outObj.logsout;
    else
        error('ไม่พบตัวแปร logsout ใน Workspace');
    end
    
    sigVel = logsout.getElement('Motor Angular Velocity');
    t_full = sigVel.Values.Time;
    w_full = abs(squeeze(sigVel.Values.Data));
    
    hasSig2 = (logsout.numElements >= 2);
    if hasSig2
        sig2_full = squeeze(logsout{2}.Values.Data);
        t_sig2    = logsout{2}.Values.Time;
    else
        sig2_full = [];
        t_sig2    = [];
    end
    
    totalLogged = numel(winLog);
    ModeData    = struct();
    summaryRows = cell(totalLogged, 11);
    
    for k = 1:totalLogged
        f_val  = winLog(k).freq;
        r_val  = winLog(k).rep;
        t0     = winLog(k).t_start;
        t1     = winLog(k).t_end;
        w_theo = winLog(k).omega_theo;
        
        idxAll = (t_full >= t0) & (t_full <= t1);
        t_seg  = t_full(idxAll) - t0;
        w_seg  = w_full(idxAll);
        
        if hasSig2
            idxS2    = (t_sig2 >= t0) & (t_sig2 <= t1);
            sig2_seg = sig2_full(idxS2);
        else
            sig2_seg = [];
        end
        
        dt_total        = t_seg(end) - t_seg(1);
        theta_theo_all  = w_theo * dt_total;
        theta_meas_all  = trapz(t_seg, w_seg);
        total_lost_stps = (theta_theo_all - theta_meas_all) / radPerMicroStp;
        total_loss_pct  = (1 - (theta_meas_all / theta_theo_all)) * 100;
        
        idxSteady  = t_seg >= (simTime * 0.5);
        w_st       = w_seg(idxSteady);
        if isempty(w_st)
            w_st = w_seg;
        end
        omega_meas = mean(w_st);
        std_meas   = std(w_st);
        steady_err = (1 - (omega_meas / w_theo)) * 100;
        
        if steady_err >= stallThreshold
            statusStr = 'STALLED';
        elseif total_lost_stps > 5 || steady_err > 5
            statusStr = 'LOST_STEP';
        else
            statusStr = 'NORMAL';
        end
        
        freqField = sprintf('Freq_%dHz', round(f_val));
        runField  = sprintf('Run%d', r_val);
        
        ModeData.(freqField).(runField).time             = t_seg;
        ModeData.(freqField).(runField).angular_velocity = w_seg;
        ModeData.(freqField).(runField).signal2          = sig2_seg;
        ModeData.(freqField).(runField).omega_theo       = w_theo;
        ModeData.(freqField).(runField).omega_meas       = omega_meas;
        ModeData.(freqField).(runField).std_meas         = std_meas;
        ModeData.(freqField).(runField).total_lost_steps = total_lost_stps;
        ModeData.(freqField).(runField).total_loss_pct   = total_loss_pct;
        ModeData.(freqField).(runField).steady_err_pct   = steady_err;
        ModeData.(freqField).(runField).status           = statusStr;
        
        summaryRows(k, :) = {modeName, microStep, f_val, r_val, w_theo, omega_meas, ...
                             std_meas, total_lost_stps, total_loss_pct, steady_err, statusStr};
    end
    
    ModeSummaryTable = cell2table(summaryRows, ...
        'VariableNames', {'Mode', 'MicrostepDiv', 'Freq_Hz', 'Run', 'Theo_rad_s', 'Steady_rad_s', ...
                          'Std_rad_s', 'Total_LostSteps', 'Total_Loss_Pct', 'Steady_Loss_Pct', 'Status'});
    
    maxSafeFreq = foundStallFreq - freqStep;
    if isnan(foundStallFreq)
        maxSafeFreq = step_freq - freqStep;
    end
    stallSummaryRows(m, :) = {modeName, microStep, maxSafeFreq, foundStallFreq};
    
    % --- 5. บันทึกไฟล์ .mat แยกตามโหมด Step Drive ---
    fileName = sprintf('Lab2_2_%s_AbruptLostStep.mat', modeName);
    save(fileName, 'modeName', 'microStep', 'm0_val', 'm1_val', 'm2_val', ...
         'foundStallFreq', 'ModeData', 'ModeSummaryTable', 't_full', 'w_full', 'sig2_full', 'logsout', '-v7.3');
    
    fprintf('\n[%s] >>> SAVE ไฟล์สำเร็จ: %s (Stall ที่ %.0f Hz) <<<\n', ...
        datestr(now, 'HH:MM:SS'), fileName, foundStallFreq);
    drawnow;
    
    AllModesSummary = [AllModesSummary; ModeSummaryTable]; %#ok<AGROW>
    pause(1);
end

% --- 6. ปิดการทำงานไดรเวอร์และบันทึกตารางสรุปเฉพาะชุดหลัง ---
set_param([model '/Stepper Frequency'], 'Value', '0');
set_param([model '/EN'], 'Value', '1');

StallLimitTable = cell2table(stallSummaryRows, ...
    'VariableNames', {'Mode', 'MicrostepDiv', 'Max_Working_Freq_Hz', 'Stall_Freq_Hz'});

disp('=== ตารางสรุปความถี่สูงสุดที่ออกตัวได้และจุดเกิด Stall (1/8 - 1/32) ===');
disp(StallLimitTable);
disp(AllModesSummary);

save('Lab2_2_Part2_1_8_to_1_32_Summary.mat', 'AllModesSummary', 'StallLimitTable', '-v7.3');
fprintf('[%s] >>> SAVE ตารางสรุปชุดหลังสำเร็จ: Lab2_2_Part2_1_8_to_1_32_Summary.mat <<<\n', datestr(now, 'HH:MM:SS'));