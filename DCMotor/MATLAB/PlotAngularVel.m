%% โหลดไฟล์ .mat และดึงข้อมูลเวลา + ค่าความเร็วเชิงมุมแบบรองรับหลายชนิด
S = load('PWM30AngularVel.mat');

[t, y, sigName, sigUnits] = extractSignalData(S);

assert(~isempty(t) && ~isempty(y), ...
    'ไม่พบข้อมูลเวลาและสัญญาณในไฟล์นี้ ตัวแปรในไฟล์คือ: %s', strjoin(fieldnames(S), ', '));

%% Plot กราฟ
figure('Color', 'w', 'Name', sigName);
plot(t, y, 'LineWidth', 1.5);
grid on;
xlabel('Time (s)');
if ~isempty(sigUnits)
    ylabel(sprintf('%s (%s)', sigName, sigUnits));
else
    ylabel(sigName);
end
title(sprintf('%s vs Time', sigName), 'Interpreter', 'none');

%% Helper Function สำหรับดึงข้อมูลจากตัวแปรหลายรูปแบบ
function [t, y, sigName, sigUnits] = extractSignalData(S)
    t = []; y = []; sigName = 'Motor Angular Velocity'; sigUnits = '';
    vars = fieldnames(S);

    for k = 1:numel(vars)
        val = S.(vars{k});
        [t, y, sigName, sigUnits] = tryParseObject(val, vars{k});
        if ~isempty(t) && ~isempty(y)
            return;
        end
    end
end

function [t, y, sigName, sigUnits] = tryParseObject(val, fallbackName)
    t = []; y = []; sigName = fallbackName; sigUnits = '';

    % 1. กรณีเป็น timeseries
    if isa(val, 'timeseries')
        t = val.Time(:);
        y = double(squeeze(val.Data));
        if ~isempty(val.Name), sigName = val.Name; end
        if isprop(val, 'DataInfo') && ~isempty(val.DataInfo.Units)
            sigUnits = val.DataInfo.Units;
        end
        return;
    end

    % 2. กรณีเป็น timetable
    if isa(val, 'timetable')
        t = seconds(val.Time - val.Time(1));
        firstVar = val.Properties.VariableNames{1};
        y = double(squeeze(val.(firstVar)));
        sigName = firstVar;
        if ~isempty(val.Properties.VariableUnits{1})
            sigUnits = val.Properties.VariableUnits{1};
        end
        return;
    end

    % 3. กรณีเป็น Simulink.SimulationData.Dataset
    if isa(val, 'Simulink.SimulationData.Dataset') && val.numElements >= 1
        elem = val.get(1);
        [t, y, sigName, sigUnits] = tryParseObject(elem, fallbackName);
        return;
    end

    % 4. กรณีเป็น Simulink.SimulationData.Signal
    if isa(val, 'Simulink.SimulationData.Signal')
        if ~isempty(val.Name), sigName = val.Name; end
        [t, y, ~, sigUnits] = tryParseObject(val.Values, sigName);
        return;
    end

    % 5. กรณีเป็น struct ที่มี .Time และ .Data หรือซ้อนอยู่ข้างใน
    if isstruct(val) && numel(val) == 1
        if isfield(val, 'Time') && isfield(val, 'Data')
            t = double(val.Time(:));
            y = double(squeeze(val.Data));
            if isfield(val, 'Name') && ~isempty(val.Name), sigName = val.Name; end
            return;
        end
        sub = fieldnames(val);
        for m = 1:numel(sub)
            [t, y, sigName, sigUnits] = tryParseObject(val.(sub{m}), sub{m});
            if ~isempty(t) && ~isempty(y)
                return;
            end
        end
    end
end