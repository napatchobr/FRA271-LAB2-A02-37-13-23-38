clear; clc; close all;

%% 1. ตั้งค่าชื่อโมเดล Simulink และพารามิเตอร์การทดลอง
modelName        = 'datacollector';        % ชื่อไฟล์ .slx ของคุณ
microStep        = 1;                      % Full Step (Full Drive: M0=0, M1=0, M2=0)
stepsPerRev      = 200 * microStep;

% ตั้งค่าลอจิกควบคุมทิศทาง (DIR) และเปิด/ปิดไดรเวอร์ (EN)
dirVal           = '1';                    % ทิศทางการหมุน ('1' หรือ '0')
enActiveVal      = '0';                    % ค่า EN ตอนสั่งให้มอเตอร์ทำงาน (Active-Low = '0')
enDisableVal     = '1';                    % ค่า EN ตอนสั่งตัดกำลังมอเตอร์ (Active-Low = '1')

stepIncrements   = [100, 250, 500];    % รูปแบบการเพิ่มความถี่ทีละ 50, 100, 200, 300 Hz
numTrials        = 3;                      % จำนวนรอบที่ทำซ้ำต่อ 1 รูปแบบ
maxFreqLimit     = 10000;                   % เพดานความถี่สูงสุด (Hz)
minLostCheckFreq = 1000;                    % ห้ามตัดสินว่า Lost Step ที่ความถี่ต่ำกว่า 300 Hz
stepDuration     = 1;                    % ค้างในแต่ละขั้นความถี่ 0.5 วินาที
minVelThresh     = 2.5;                    % เกณฑ์ Lost Step: ความเร็วจริงต่ำกว่า 1.5 rad/s
filterWindow     = 25;                     % ขนาดหน้าต่าง Gaussian Filter

% โหลดโมเดล Simulink ขึ้นมาเตรียมพร้อม
if ~bdIsLoaded(modelName)
    load_system(modelName);
end

% ตั้งค่าโหมด Full Step (M0, M1, M2), ทิศทาง (DIR), สถานะ EN และรีเซ็ตความถี่เป็น 0
set_param([modelName '/M0'], 'Value', '0');
set_param([modelName '/M1'], 'Value', '0');
set_param([modelName '/M2'], 'Value', '0');
set_param([modelName '/DIR'], 'Value', dirVal);
set_param([modelName '/EN'], 'Value', enDisableVal);
set_param([modelName '/Stepper Frequency'], 'Value', '0');

%% 2. เตรียมโครงสร้างตัวแปรสำหรับเก็บลงไฟล์ .mat
AccelRampData.mcu            = 'Nucleo-G474RE';
AccelRampData.modeName       = 'FullStep';
AccelRampData.microStep      = microStep;
AccelRampData.stepDuration   = stepDuration;
AccelRampData.stepIncrements = stepIncrements;
AccelRampData.numTrials      = numTrials;
AccelRampData.minVelThresh   = minVelThresh;

fprintf('เริ่มการทดสอบ Full Step ผ่าน Simulink (%d รูปแบบ x %d รอบ | ขั้นละ %.2f s | ตัดเมื่อ w < %.2f rad/s ตั้งแต่ %d Hz)\n', ...
        numel(stepIncrements), numTrials, stepDuration, minVelThresh, minLostCheckFreq);
fprintf('============================================================================================\n');

try
    for m = 1:numel(stepIncrements)
        df           = stepIncrements(m);
        freqSequence = df : df : maxFreqLimit;
        fieldName    = sprintf('RampStep_%dHz', df);
        
        fprintf('\n================ [รูปแบบที่ %d/%d] เพิ่มความถี่ทีละ %d Hz (ทำซ้ำ %d รอบ) ================\n', ...
                m, numel(stepIncrements), df, numTrials);
        
        alphaMaxList = zeros(1, numTrials);
        lostFreqList = nan(1, numTrials);
        
        for trial = 1:numTrials
            fprintf('\n  --- รอบที่ %d/%d (Ramp +%d Hz / %.2f s) ---\n', trial, numTrials, df, stepDuration);
            
            % ตั้งความถี่เป็น 0, ตั้ง DIR และเปิด EN ก่อนเริ่มรัน Simulink
            set_param([modelName '/Stepper Frequency'], 'Value', '0');
            set_param([modelName '/DIR'], 'Value', dirVal);
            set_param([modelName '/EN'], 'Value', enActiveVal);
            set_param(modelName, 'SimulationCommand', 'start');
            
            % รอจนกว่า Simulink จะเข้าสู่สถานะ Running และเปิดพอร์ต Serial สำเร็จ
            while ~strcmp(get_param(modelName, 'SimulationStatus'), 'running')
                pause(0.05);
            end
            pause(0.5); % รอให้การสื่อสาร Serial เสถียร
            
            % เชื่อมต่อ RuntimeObject เพื่ออ่านค่าจากบล็อก Host Serial Rx1 (Port 2: Motor Angular Velocity)
            rtoRx = get_param([modelName '/Host Serial Rx1'], 'RuntimeObject');
            
            cmdTimeLog   = [];
            cmdFreqLog   = [];
            stepSummary  = struct();
            isLostStep   = false;
            lostFreq     = NaN;
            
            tRunStart = tic;
            
            for idx = 1:numel(freqSequence)
                targetFreq = freqSequence(idx);
                omegaTheo  = (targetFreq / stepsPerRev) * 2 * pi;
                
                % อัปเดตค่าความถี่เข้าบล็อก Stepper Frequency แบบ Real-time
                tCmdNow = toc(tRunStart);
                set_param([modelName '/Stepper Frequency'], 'Value', num2str(targetFreq));
                set_param(modelName, 'SimulationCommand', 'update');
                
                cmdTimeLog(end+1, 1) = tCmdNow;    %#ok<AGROW>
                cmdFreqLog(end+1, 1) = targetFreq; %#ok<AGROW>
                
                tStepStart   = tic;
                stepOmegaVec = [];
                
                % เฝ้าดูค่าความเร็วจริงตลอดระยะเวลาของขั้นนี้
                while toc(tStepStart) < stepDuration
                    wLive = abs(double(rtoRx.OutputPort(2).Data));
                    
                    % เก็บช่วงครึ่งหลังไว้คำนวณค่าความเร็วคงตัวของขั้นนี้
                    if toc(tStepStart) >= (stepDuration * 0.5)
                        stepOmegaVec(end+1) = wLive; %#ok<AGROW>
                    end
                    pause(0.01);
                end
                
                if isempty(stepOmegaVec)
                    wSteady = 0;
                else
                    wSteady = mean(stepOmegaVec);
                end
                
                lossPct = max(0, (1 - (wSteady / omegaTheo)) * 100);
                
                stepSummary(idx).freq_hz    = targetFreq;
                stepSummary(idx).omega_theo = omegaTheo;
                stepSummary(idx).omega_meas = wSteady;
                stepSummary(idx).loss_pct   = lossPct;
                
                fprintf('    Step %2d | Cmd: %4d Hz | Theo: %6.2f rad/s | Meas: %6.2f rad/s | Loss: %5.1f%%\n', ...
                        idx, targetFreq, omegaTheo, wSteady, lossPct);
                
                % ตรวจจับ Lost Step เมื่อความถี่ >= minLostCheckFreq และความเร็วต่ำกว่า 1.5 rad/s
                if (targetFreq >= minLostCheckFreq) && (wSteady < minVelThresh)
                    isLostStep = true;
                    lostFreq   = targetFreq;
                    fprintf('    >>> พบ LOST STEP ที่ %d Hz! (ความเร็ว %.2f < %.2f rad/s) สั่งหยุดมอเตอร์ <<<\n', ...
                            lostFreq, wSteady, minVelThresh);
                    break;
                end
            end
            
            % สั่งความถี่เป็น 0 และตัด EN ก่อนกด Stop Simulink
            set_param([modelName '/Stepper Frequency'], 'Value', '0');
            set_param([modelName '/EN'], 'Value', enDisableVal);
            set_param(modelName, 'SimulationCommand', 'update');
            pause(0.2);
            set_param(modelName, 'SimulationCommand', 'stop');
            
            % รอจนกว่า Simulink จะหยุดและส่งข้อมูลลง Workspace เรียบร้อย
            while ~strcmp(get_param(modelName, 'SimulationStatus'), 'stopped')
                pause(0.05);
            end
            pause(0.3);
            
            % ดึงข้อมูลความละเอียดสูง (1 kHz) จากตัวแปร dc_data ที่ Simulink บันทึกไว้
            if evalin('base', 'exist(''dc_data'', ''var'')')
                dcTs         = evalin('base', 'dc_data');
                timeRaw      = dcTs.Time;
                omegaRaw     = abs(double(dcTs.Data(:, 1)));
                currentFilt  = double(dcTs.Data(:, 2));
            else
                logsOut      = evalin('base', 'logsout');
                velSig       = logsOut.get('Motor Angular Velocity').Values;
                timeRaw      = velSig.Time;
                omegaRaw     = abs(double(velSig.Data));
                currentFilt  = nan(size(timeRaw));
            end
            
            % จับคู่ค่าความถี่คำสั่ง (freq_cmd) ให้ตรงกับแกนเวลาของ Simulink
            freqCmdSeries = zeros(size(timeRaw));
            for k = 1:numel(cmdTimeLog)
                freqCmdSeries(timeRaw >= cmdTimeLog(k)) = cmdFreqLog(k);
            end
            omegaTheoSeries = (freqCmdSeries / stepsPerRev) * 2 * pi;
            
            % กรองสัญญาณความเร็วและคำนวณความเร่งเชิงมุม (alpha = dw/dt)
            [timeUnique, uIdx] = unique(timeRaw, 'stable');
            omegaRawUnique     = omegaRaw(uIdx);
            freqCmdUnique      = freqCmdSeries(uIdx);
            omegaTheoUnique    = omegaTheoSeries(uIdx);
            currentUnique      = currentFilt(uIdx);
            
            omegaFilt = smoothdata(omegaRawUnique, 'gaussian', filterWindow);
            alphaMeas = gradient(omegaFilt, timeUnique);
            
            if isLostStep
                validIdx = (freqCmdUnique > 0) & (freqCmdUnique < lostFreq);
            else
                validIdx = freqCmdUnique > 0;
            end
            
            if any(validIdx)
                alphaMaxValid = max(alphaMeas(validIdx));
            else
                alphaMaxValid = max(alphaMeas);
            end
            
            alphaMaxList(trial) = alphaMaxValid;
            lostFreqList(trial) = lostFreq;
            
            fprintf('    => รอบที่ %d: ความเร่งสูงสุดก่อน Lost Step = %.2f rad/s^2 (Lost @ %d Hz)\n', ...
                    trial, alphaMaxValid, lostFreq);
            
            % บันทึกข้อมูลรายรอบลง Structure
            AccelRampData.(fieldName).Trials(trial).trial_num         = trial;
            AccelRampData.(fieldName).Trials(trial).freq_sequence     = freqSequence(1:idx);
            AccelRampData.(fieldName).Trials(trial).time              = timeUnique;
            AccelRampData.(fieldName).Trials(trial).freq_cmd          = freqCmdUnique;
            AccelRampData.(fieldName).Trials(trial).omega_theo        = omegaTheoUnique;
            AccelRampData.(fieldName).Trials(trial).omega_raw         = omegaRawUnique;
            AccelRampData.(fieldName).Trials(trial).omega_filt        = omegaFilt;
            AccelRampData.(fieldName).Trials(trial).current_filtered  = currentUnique;
            AccelRampData.(fieldName).Trials(trial).angular_accel     = alphaMeas;
            AccelRampData.(fieldName).Trials(trial).alpha_max_valid   = alphaMaxValid;
            AccelRampData.(fieldName).Trials(trial).is_lost_step      = isLostStep;
            AccelRampData.(fieldName).Trials(trial).lost_freq_hz      = lostFreq;
            AccelRampData.(fieldName).Trials(trial).stepSummary       = stepSummary;
            
            % พักให้โรเตอร์นิ่งสนิทก่อนเริ่มรอบถัดไป
            pause(1.5);
        end
        
        % สรุปค่าสถิติรวมทั้ง 3 รอบของรูปแบบนี้
        AccelRampData.(fieldName).step_increment_hz = df;
        AccelRampData.(fieldName).alpha_max_all     = alphaMaxList;
        AccelRampData.(fieldName).alpha_max_mean    = mean(alphaMaxList);
        AccelRampData.(fieldName).alpha_max_std     = std(alphaMaxList);
        AccelRampData.(fieldName).lost_freq_all     = lostFreqList;
        AccelRampData.(fieldName).lost_freq_mean    = mean(lostFreqList, 'omitnan');
        
        fprintf('\n  [สรุป Ramp +%d Hz ทั้ง %d รอบ] alpha_max = %.2f +/- %.2f rad/s^2 | Lost เฉลี่ย = %.0f Hz\n', ...
                df, numTrials, AccelRampData.(fieldName).alpha_max_mean, ...
                AccelRampData.(fieldName).alpha_max_std, AccelRampData.(fieldName).lost_freq_mean);
    end
catch ME
    set_param([modelName '/Stepper Frequency'], 'Value', '0');
    set_param([modelName '/EN'], 'Value', enDisableVal);
    if strcmp(get_param(modelName, 'SimulationStatus'), 'running')
        set_param(modelName, 'SimulationCommand', 'update');
        pause(0.1);
        set_param(modelName, 'SimulationCommand', 'stop');
    end
    rethrow(ME);
end

%% 3. บันทึกข้อมูลทั้งหมดลงไฟล์ .mat
saveFileName = 'Lab2_3_Simulink_FullStep_MultiRamp_3Trials.mat';
save(saveFileName, 'AccelRampData');
fprintf('\n============================================================================================\n');
fprintf('บันทึกข้อมูลทั้ง %d รูปแบบ (รูปแบบละ %d รอบ) ลงไฟล์ "%s" เรียบร้อยแล้ว\n', ...
        numel(stepIncrements), numTrials, saveFileName);

%% 4. พล็อตกราฟความเร็วเชิงมุม (แกน Y) เทียบกับความถี่ (แกน X) ทั้ง 3 รอบ + เส้นค่าเฉลี่ย
colors = turbo(numel(stepIncrements));
figure('Name', 'Velocity vs Frequency (Full Step - 3 Trials)', 'Color', 'w', 'Position', [70, 80, 1100, 500]);
hold on; grid on;

maxPlottedFreq = 0;

for m = 1:numel(stepIncrements)
    df        = stepIncrements(m);
    fieldName = sprintf('RampStep_%dHz', df);
    d         = AccelRampData.(fieldName);
    c         = colors(m, :);
    
    % พล็อตเส้นบางๆ ของแต่ละรอบ (3 รอบ) และรวบรวมข้อมูลเพื่อหาค่าเฉลี่ย
    allFreqs = [];
    for trial = 1:numTrials
        fTrial = [d.Trials(trial).stepSummary.freq_hz];
        wTrial = [d.Trials(trial).stepSummary.omega_meas];
        allFreqs = union(allFreqs, fTrial);
        maxPlottedFreq = max([maxPlottedFreq, fTrial]);
        
        plot(fTrial, wTrial, '--', 'Color', [c, 0.35], 'LineWidth', 1.0, 'HandleVisibility', 'off');
    end
    
    % คำนวณค่าเฉลี่ยของความเร็วในแต่ละความถี่จากทั้ง 3 รอบ
    wMeanVec = nan(size(allFreqs));
    for k = 1:numel(allFreqs)
        wAtFreq = [];
        for trial = 1:numTrials
            fTrial = [d.Trials(trial).stepSummary.freq_hz];
            wTrial = [d.Trials(trial).stepSummary.omega_meas];
            matchIdx = find(fTrial == allFreqs(k), 1);
            if ~isempty(matchIdx)
                wAtFreq(end+1) = wTrial(matchIdx); %#ok<AGROW>
            end
        end
        wMeanVec(k) = mean(wAtFreq);
    end
    
    lbl = sprintf('Step +%d Hz/%.2fs (Mean Lost @ %.0f Hz | \\alpha_{max}=%.1f\\pm%.1f rad/s^2)', ...
                  df, stepDuration, d.lost_freq_mean, d.alpha_max_mean, d.alpha_max_std);
    
    plot(allFreqs, wMeanVec, '-o', 'Color', c, 'LineWidth', 1.8, 'MarkerSize', 5, 'DisplayName', lbl);
end

% พล็อตเส้นความเร็วตามทฤษฎีเทียบไว้เป็นเส้นประสีดำ
fTheoLine = linspace(0, maxPlottedFreq, 200);
wTheoLine = (fTheoLine / stepsPerRev) * 2 * pi;
plot(fTheoLine, wTheoLine, ':k', 'LineWidth', 1.5, 'DisplayName', 'Theoretical \omega');

xlabel('Step Frequency (Hz)');
ylabel('Angular Velocity \omega (rad/s)');
title(sprintf('Nucleo-G474RE Full Step: Velocity vs Frequency (%d Trials Mean & Individual Runs)', numTrials));
legend('Location', 'northwest');