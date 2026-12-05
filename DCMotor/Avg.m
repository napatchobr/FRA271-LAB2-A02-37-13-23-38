modelName = 'MotorXploer'; % Replace with your .slx filename (without .slx)

% Check that the simulation is actually running
if ~strcmp(get_param(modelName, 'SimulationStatus'), 'running')
    error('Start the Simulink model first before running this script.');
end

% Let the running simulation collect data for 5 seconds
disp('Collecting data for 5 seconds...');
pause(5);

% Briefly pause the simulation so Simulink flushes out.simout to the workspace
set_param(modelName, 'SimulationCommand', 'pause');
pause(0.2); % Give MATLAB a moment to write the variable

% Read out.simout from the base workspace
out = evalin('base', 'out');
rawData = out.simout;

% Resume the simulation immediately
set_param(modelName, 'SimulationCommand', 'continue');

% Extract values and timestamps
if isa(rawData, 'timeseries')
    t = rawData.Time;
    vals = double(rawData.Data);
elseif isstruct(rawData)
    t = rawData.time;
    vals = double(rawData.signals.values);
else
    % Fallback if saved as an Array (uses all logged samples)
    t = [];
    vals = double(rawData);
end

% Filter to only the last 5 seconds of data (if timestamps are available)
if ~isempty(t)
    idx = t >= (t(end) - 5);
    vals = vals(idx);
end

pa1_avg = mean(vals, 'omitnan');
fprintf('Average PA1 over the last 5 seconds: %.4f\n', pa1_avg);