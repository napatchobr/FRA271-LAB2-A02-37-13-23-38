% Recalculate summary statistics from the rounded values in the report appendix.
% This is a supplementary cross-check, NOT the original image-measurement script.
% It does not digitize screenshots or recreate the original MATLAB figures.
clear; clc;
root = fileparts(fileparts(mfilename('fullpath')));
S = readtable(fullfile(root,'Data','scope_measurements_report.csv'),'TextType','string');
P = readtable(fullfile(root,'Data','motor_pilot_report.csv'),'TextType','string');
R = readtable(fullfile(root,'Data','condition_summary_report.csv'),'TextType','string');
p = 7; % 14 magnetic poles / 2
G = R(:,{'direction','speed_ref_rpm'});
for k = 1:height(G)
    a = S.frequency_Hz_reported(S.speed_ref_rpm == G.speed_ref_rpm(k));
    b = abs(P.mechanical_speed_rpm(P.speed_ref_rpm == G.speed_ref_rpm(k)));
    G.n_scope(k) = numel(a); G.n_pilot(k) = numel(b);
    G.mean_frequency_Hz(k) = mean(a);
    G.SD_Hz(k) = std(a,0); G.min_Hz(k) = min(a); G.max_Hz(k) = max(a);
    G.CV_percent(k) = 100*std(a,0)/mean(a);
    G.calculated_rpm(k) = 60*mean(a)/p;
    G.pilot_rpm(k) = mean(b);
    G.difference_percent(k) = 100*(G.calculated_rpm(k)-G.pilot_rpm(k))/G.pilot_rpm(k);
end
E = G.calculated_rpm-G.pilot_rpm;
fprintf('MAE: %.2f rpm, RMSE: %.2f rpm\n',mean(abs(E)),sqrt(mean(E.^2)));
for d = ["Forward","Reverse"]
    ix = G.direction == d;
    x = G.mean_frequency_Hz(ix); y = G.pilot_rpm(ix);
    c = polyfit(x,y,1); yhat = polyval(c,x);
    r2 = 1-sum((y-yhat).^2)/sum((y-mean(y)).^2);
    fprintf('%s: slope %.5f, intercept %.3f, R^2 %.6f\n',d,c(1),c(2),r2);
end
disp(G);
% Rounded source values can produce small differences from the original run.
