%% 1. กำหนดรายการไฟล์ที่ต้องการรัน FFT พร้อมกัน
pwmList = 30:5:100; % 30, 35, 40, ..., 100
files = arrayfun(@(p) sprintf('PWM%dAngularVel.mat', p), pwmList, 'UniformOutput', false);

% ช่วงเวลาที่ต้องการตัดมาวิเคราะห์ (เช่น นาทีที่ 1.0 วินาทีขึ้นไป เพื่อเอาเฉพาะช่วง Steady State)
t_start_steady = 1.0;

%% 2. วนลูปคำนวณ FFT ของทุกไฟล์และพล็อตเปรียบเทียบ
figure('Color', 'w', 'Name', 'Multi-PWM FFT Comparison', 'Position', [80, 80, 1050, 620]);

% กราฟบน: ซ้อนสเปกตรัม FFT ทุกไฟล์เพื่อดูความถี่เด่น/ความถี่ Noise ที่เกิดซ้ำ
ax_all = subplot(2, 1, 1);
hold(ax_all, 'on'); grid(ax_all, 'on');
colors = jet(numel(files));

peakFreqs = nan(size(pwmList));
peakAmps  = nan(size(pwmList));
all_Fs    = nan(size(pwmList));

for i = 1:numel(files)
    fname = files{i};
    if ~isfile(fname)
        warning('ไม่พบไฟล์ %s ข้ามไฟล์นี้', fname);
        continue;
    end

    S = load(fname);
    [t, y, ~, ~] = extractSignalData(S);
    if isempty(t) || isempty(y)
        warning('อ่านข้อมูลจากไฟล์ %s ไม่สำเร็จ ข้ามไฟล์นี้', fname);
        continue;
    end

    % เลือกเฉพาะช่วง Steady State (ถ้าข้อมูลสั้นกว่า t_start_steady ให้ใช้ทั้งหมด)
    idx = t >= t_start_steady;
    if nnz(idx) < 20
        t_use = t;
        y_use = y;
    else
        t_use = t(idx);
        y_use = y(idx);
    end

    Ts = mean(diff(t_use));
    Fs = 1 / Ts;
    all_Fs(i) = Fs;
    N = numel(y_use);

    % ลบค่าเฉลี่ย (DC) ออกก่อนทำ FFT เพื่อดูความถี่ผันผวน/Noise ชัดขึ้น
    y_ac = y_use - mean(y_use);

    % ใช้ Hann Window ลด Spectral Leakage
    w = hann(N);
    corrFactor = N / sum(w); % ชดเชยแอมพลิจูดจาก window
    Y_fft = fft(y_ac .* w) * corrFactor;

    P2 = abs(Y_fft / N);
    P1 = P2(1:floor(N/2)+1);
    P1(2:end-1) = 2 * P1(2:end-1);
    f = Fs * (0:floor(N/2)) / N;

    plot(ax_all, f, P1, 'Color', colors(i,:), 'LineWidth', 1.2, ...
         'DisplayName', sprintf('PWM %d%%', pwmList(i)));

    % หาความถี่ที่แอมพลิจูดสูงสุด (ตัด DC 0 Hz ออก)
    if numel(P1) > 1
        [maxAmp, idxMax] = max(P1(2:end));
        peakFreqs(i) = f(idxMax + 1);
        peakAmps(i)  = maxAmp;
    end
end

xlabel(ax_all, 'Frequency (Hz)');
ylabel(ax_all, 'Amplitude (rad/s)');
title(ax_all, 'FFT Spectrum Comparison Across PWM 30% - 100%');
legend(ax_all, 'Location', 'eastoutside');

% กราฟล่าง: Heatmap แสดงแอมพลิจูดความถี่ตามระดับ PWM (ช่วยให้เห็นแถบ Noise ชัดขึ้น)
ax_hm = subplot(2, 1, 2);
f_common = linspace(0, min(all_Fs(~isnan(all_Fs)))/2, 500);
specMatrix = zeros(numel(pwmList), numel(f_common));

for i = 1:numel(files)
    if ~isfile(files{i}), continue; end
    S = load(files{i});
    [t, y] = extractSignalData(S);
    idx = t >= t_start_steady;
    if nnz(idx) < 20, t_use = t; y_use = y; else, t_use = t(idx); y_use = y(idx); end
    Ts = mean(diff(t_use)); Fs = 1/Ts; N = numel(y_use);
    y_ac = y_use - mean(y_use);
    Y_fft = fft(y_ac);
    P2 = abs(Y_fft / N);
    P1 = P2(1:floor(N/2)+1);
    P1(2:end-1) = 2 * P1(2:end-1);
    f = Fs * (0:floor(N/2)) / N;
    specMatrix(i, :) = interp1(f, P1, f_common, 'linear', 0);
end

imagesc(ax_hm, f_common, pwmList, specMatrix);
set(ax_hm, 'YDir', 'normal');
colorbar(ax_hm);
xlabel(ax_hm, 'Frequency (Hz)');
ylabel(ax_hm, 'PWM Duty Cycle (%)');
title(ax_hm, 'FFT Amplitude Map (PWM vs Frequency)');

% แสดงตารางสรุปความถี่เด่นใน Command Window
T_summary = table(pwmList(:), all_Fs(:), peakFreqs(:), peakAmps(:), ...
    'VariableNames', {'PWM_Percent', 'Fs_Hz', 'Dominant_Noise_Freq_Hz', 'Peak_Amp_rad_s'});
disp(T_summary);

%% 3. สร้าง Bode Plot ของ Low-Pass Filter เพื่อเลือก Cutoff Frequency (fc)
% ปรับ candidate_fc ให้ครอบคลุมช่วงความถี่ที่ต้องการพิจารณาเทียบกับความถี่ Noise จากกราฟ FFT ด้านบน
candidate_fc = [2, 5, 10, 20]; % หน่วย Hz (แก้ตัวเลขได้ตามต้องการ)

figure('Color', 'w', 'Name', 'Candidate Low-Pass Filters Bode Plot', 'Position', [140, 120, 900, 550]);
hold on;

for k = 1:numel(candidate_fc)
    fc = candidate_fc(k);
    wc = 2 * pi * fc;
    % 1st-Order Low-Pass Filter: H(s) = wc / (s + wc)
    sys_lpf = tf(wc, [1, wc]);
    h = bodeplot(sys_lpf);
    setoptions(h, 'FreqUnits', 'Hz', 'PhaseUnits', 'deg', 'Grid', 'on');
end

% เพิ่มเส้นกำกับความถี่ fc ที่เลือกเพื่อดูจุด -3 dB บน Magnitude Plot
ax_bode = findall(gcf, 'type', 'axes');
if numel(ax_bode) >= 2
    axes(ax_bode(2)); hold on; % แกน Magnitude
    yline(-3, '--k', '-3 dB (Cutoff)', 'LabelHorizontalAlignment', 'left');
    for k = 1:numel(candidate_fc)
        xline(candidate_fc(k), ':', sprintf('%g Hz', candidate_fc(k)), ...
              'LabelVerticalAlignment', 'bottom');
    end
end
title('Bode Plot of Candidate 1st-Order Low-Pass Filters');
legend(arrayfun(@(c) sprintf('fc = %g Hz', c), candidate_fc, 'UniformOutput', false), ...
       'Location', 'southwest');

%% 4. Helper Function สำหรับอ่านข้อมูลจากไฟล์ .mat
function [t, y, sigName, sigUnits] = extractSignalData(S)
    t = []; y = []; sigName = 'Motor Angular Velocity'; sigUnits = '';
    vars = fieldnames(S);
    for k = 1:numel(vars)
        [t, y, sigName, sigUnits] = tryParseObject(S.(vars{k}), vars{k});
        if ~isempty(t) && ~isempty(y), return; end
    end
end

function [t, y, sigName, sigUnits] = tryParseObject(val, fallbackName)
    t = []; y = []; sigName = fallbackName; sigUnits = '';
    if isa(val, 'timeseries')
        t = val.Time(:);
        y = double(squeeze(val.Data));
        if ~isempty(val.Name), sigName = val.Name; end
        if isprop(val, 'DataInfo') && ~isempty(val.DataInfo.Units)
            sigUnits = val.DataInfo.Units;
        end
    elseif isa(val, 'timetable')
        t = seconds(val.Time - val.Time(1));
        firstVar = val.Properties.VariableNames{1};
        y = double(squeeze(val.(firstVar)));
        sigName = firstVar;
    elseif isa(val, 'Simulink.SimulationData.Dataset') && val.numElements >= 1
        [t, y, sigName, sigUnits] = tryParseObject(val.get(1), fallbackName);
    elseif isa(val, 'Simulink.SimulationData.Signal')
        if ~isempty(val.Name), sigName = val.Name; end
        [t, y, ~, sigUnits] = tryParseObject(val.Values, sigName);
    elseif isstruct(val) && numel(val) == 1
        if isfield(val, 'Time') && isfield(val, 'Data')
            t = double(val.Time(:));
            y = double(squeeze(val.Data));
        else
            sub = fieldnames(val);
            for m = 1:numel(sub)
                [t, y, sigName, sigUnits] = tryParseObject(val.(sub{m}), sub{m});
                if ~isempty(t) && ~isempty(y), return; end
            end
        end
    end
end