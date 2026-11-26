
function auto_etco2(app)
%AUTO_ETCO2 Summary of this function goes here
%   Detailed explanation goes here
if ~isnan(app.settings.channel_idx.co2)
%% new
    ch_idx = find(contains(vertcat(app.data.name),'etCO2'));
    if isempty(ch_idx)
        ch_idx  = length(app.data)+1;
    end
    
    [data,ts,~, unit] = current_signal(app, app.settings.channel_idx.co2);
    fs = 1/ts(1);
    t = ts(1):ts(1):ts(2);
    ts_out = ts;
   %% Robust EtCO2 detection using respiratory-cycle timing
%
% Inputs:
%   data         CO2 signal
%   fs           CO2 sampling frequency [Hz]
%   unit         contains 'mmHg' or '%CO2'
%   resp_res.idx(:,3) = start expiration [s]
%   resp_res.idx(:,5) = approximate end expiration [s]
%
% Outputs:
%   etco2
%   idx_endexp_co2
%   t_endexp_co2
%   etco2_signal

data = data(:);
N = numel(data);
t = (0:N-1)' / fs;

%% Unit label only -- no absolute detection thresholds

if contains(unit,'mmHg','IgnoreCase',true)
    unit_label = 'mmHg';

elseif contains(unit,'%CO2','IgnoreCase',true) || ...
       contains(unit,'% CO2','IgnoreCase',true)
    unit_label = '%CO2';

else
    warning 'CO2 unit not recognized assume mmHg';
    unit_label = 'mmHg';
end


%% Light smoothing
% Keep this short so very fast inspiratory downstrokes survive.

smoothTime = 0.025;                   % 25 ms
nSmooth = max(3,round(smoothTime*fs));

co2 = movmean(data,nSmooth,'omitnan');

% derivative
dco2 = gradient(co2) * fs;


%% Respiratory-cycle times

tStartExp = app.resp_res.idx(:,3);
tEndExp   = app.resp_res.idx(:,5);

nBreaths = size(app.resp_res.idx,1);

etco2          = nan(nBreaths,1);
idx_endexp_co2 = nan(nBreaths,1);


%% Parameters

% Search around the flow-defined end expiration.
% This accommodates delay between flow and CO2.
searchBefore = 0.8;       % seconds before flow end-expiration
searchAfter  = 1.5;       % seconds after flow end-expiration

% Region used to determine whether a candidate is a true CO2 fall
dropWindow = 0.5;         % seconds after candidate

% EtCO2 plateau window
plateauWindow = 0.30;     % seconds before downstroke onset
plateauGap    = 0.01;     % avoid onset itself


for i = 1:nBreaths

    if ~isfinite(tStartExp(i)) || ~isfinite(tEndExp(i))
        continue
    end

    %% ---------------------------------------------------------
    % Define local search window
    % ----------------------------------------------------------

    ts = max(tStartExp(i), ...
             tEndExp(i) - searchBefore);

    te = min(t(end), ...
             tEndExp(i) + searchAfter);

    i1 = max(1,round(ts*fs)+1);
    i2 = min(N,round(te*fs)+1);

    if i2 <= i1
        continue
    end

    seg      = co2(i1:i2);
    segSlope = dco2(i1:i2);


    %% ---------------------------------------------------------
    % Find negative-slope candidates
    % ----------------------------------------------------------
    %
    % We find local minima of dCO2.
    % No minimum flank duration is imposed.

    [~,locs] = findpeaks(-segSlope);

    if isempty(locs)
        continue
    end


    %% ---------------------------------------------------------
    % Score each candidate by LOCAL morphology
    % ----------------------------------------------------------

    score = -inf(size(locs));

    for j = 1:numel(locs)

        kLocal = locs(j);
        k      = i1 + kLocal - 1;

        % Must actually be falling
        if dco2(k) >= 0
            continue
        end

        % CO2 level immediately before candidate
        preWin = round(0.20*fs);

        p1 = max(1,k-preWin);
        p2 = max(1,k-1);

        pre = co2(p1:p2);

        if isempty(pre)
            continue
        end

        preLevel = median(pre,'omitnan');


        % Lowest CO2 shortly after candidate
        a2 = min(N,k + round(dropWindow*fs));

        post = co2(k:a2);

        if isempty(post)
            continue
        end

        postLow = prctile(post,10);

        localDrop = preLevel - postLow;


        % Estimate local breath amplitude instead of using
        % absolute mmHg / %CO2 limits.
        localRange = prctile(seg,95) - prctile(seg,5);

        if localRange <= 0
            continue
        end

        normalizedDrop = localDrop / localRange;


        % Score combines:
        %   1) steepness
        %   2) size of subsequent CO2 fall relative to this breath

        slopeNorm = abs(dco2(k)) / ...
                    (median(abs(segSlope),'omitnan') + eps);

        score(j) = normalizedDrop * slopeNorm;

    end


    %% ---------------------------------------------------------
    % Select strongest morphological candidate
    % ----------------------------------------------------------

    [bestScore,best] = max(score);

    if ~isfinite(bestScore)
        continue
    end

    kSteep = i1 + locs(best) - 1;


    %% ---------------------------------------------------------
    % Find ACTUAL onset of downstroke
    % ----------------------------------------------------------
    %
    % kSteep is generally inside the fall.
    %
    % Walk backward until the negative slope returns close
    % to the local pre-downstroke baseline.

    backWindow = round(0.40*fs);

    b1 = max(2,kSteep-backWindow);

    localD = dco2(b1:kSteep);

    % Characteristic steepest negative slope
    minSlope = min(localD);

    % Use 15% of the steepest slope as onset criterion
    onsetThreshold = 0.15 * minSlope;

    candidates = find(localD < onsetThreshold);

    if isempty(candidates)
        kOnset = kSteep;
    else
        kOnset = b1 + candidates(1) - 1;
    end


    idx_endexp_co2(i) = kOnset;


    %% ---------------------------------------------------------
    % Calculate EtCO2 immediately before downstroke
    % ----------------------------------------------------------

    pgap = round(plateauGap*fs);
    pwin = round(plateauWindow*fs);

    p2 = max(1,kOnset-pgap);
    p1 = max(1,p2-pwin+1);

    plateau = data(p1:p2);
    plateau = plateau(isfinite(plateau));

    if isempty(plateau)
        continue
    end

    % Terminal plateau:
    % high percentile is preferable to mean because Phase III
    % often slopes upward.
    etco2(i) = prctile(plateau,90);

end


%% Remove failed breaths

valid = isfinite(etco2) & isfinite(idx_endexp_co2);

etco2          = etco2(valid);
idx_endexp_co2 = idx_endexp_co2(valid);

t_endexp_co2 = (idx_endexp_co2-1)/fs;


%% Create step trace

etco2_signal = nan(N,1);

for i = 1:length(etco2)-1
    etco2_signal(idx_endexp_co2(i):idx_endexp_co2(i+1)-1) = ...
        etco2(i);
end

if ~isempty(etco2)
    etco2_signal(idx_endexp_co2(end):end) = etco2(end);
end


% %% Plot diagnostic
% 
% figure
% 
% plot(t,data);
% hold on
% 
% plot(t,co2,'LineWidth',1.2);
% 
% plot(t_endexp_co2,etco2,'rv', ...
%     'MarkerFaceColor','r', ...
%     'MarkerSize',7);
% plot(t,etco2_signal,'LineWidth',1.2);
% xlabel('Time [s]')
% ylabel(['CO_2 [' unit_label ']'])
% 
% legend('Raw CO_2', ...
%        'Smoothed CO_2', ...
%        'Detected EtCO_2',...
%        'EtCO2 stepsignal');
% 
% grid on
app.data(ch_idx).name = 'etCO2';
app.data(ch_idx).unit = unit_label;%unit{1,1};
app.data(ch_idx).tic_multipl = app.data(app.settings.channel_idx.co2).tic_multipl;
app.data(ch_idx).data = etco2_signal;
app.data(ch_idx).derived = true;
app.data(ch_idx).ts = ts_out;
    %% old
%     if isempty(find(contains(vertcat(app.data.name),'etCO2')))
%         [data,ts,~, ~] = current_signal(app, app.settings.channel_idx.co2);
%         t= ts(1):ts(1):ts(2);
%         [b,a] =  butter (2, 10/(1/ts(1)));
%         data_flt = filtfilt(b,a,data);
%         [pks,lcs] = findpeaks(data_flt,'MinPeakDistance',1000,'MinPeakProminence',std(data_flt));
%         pks(2:end+1) = pks;
%         pks(end+1)= pks(end);
%         lcs = [1;lcs;length(data_flt)];
%         data_co2 = interp1(t(lcs),pks,t);
%         app.data(end+1).name = 'etCO2';
%         app.data(end).unit = 'mmHg';
%         app.data(end).tic_multipl = app.data(app.settings.channel_idx.co2).tic_multipl;
%         app.data(end).data = data_co2';
%         app.data(end).derived = true;
%         app.data(end).ts = ts;
%     end 
    %%
end
end

