function auto_min_vent(app)

if ~isnan(app.settings.channel_idx.res_flow)
    ch_idx = find(contains(vertcat(app.data.name),'min. vent.'));
    if isempty(ch_idx)
        ch_idx  = length(app.data)+1;
    end

    [flow,ts,~, ~] = current_signal(app, app.settings.channel_idx.res_flow);
    fsFlow = 1/ts(1);
    flow = flow(:);
    
    t = (0:length(flow)-1)' / fsFlow;
    
    %% Optional light filtering
    [b,a] = butter(4, 5/(fsFlow/2), 'low');
    flowFilt = filtfilt(b,a,flow);
    
    %% Breath-by-breath tidal volume and minute ventilation
    flowRes = round(app.resp_res.idx*fsFlow);

    nBreaths = size(flowRes,1);
    
    VT = nan(nBreaths,1);          % tidal volume, L
    VT2 = nan(nBreaths,2);          % tidal volume, L
    RR = nan(nBreaths,1);          % breath-by-breath respiration rate, breaths/min
    VE_breath = nan(nBreaths,1);   % breath-by-breath minute ventilation, L/min
    breathTime = nan(nBreaths,1);  % time assigned to each breath, seconds
    %% new

    for i = 1:nBreaths
        
        tmpInsp = [t(flowRes(i,1):flowRes(i,3)),flowFilt(flowRes(i,1):flowRes(i,3))];
        tmpExp = [t(flowRes(i,3):flowRes(i,5)),flowFilt(flowRes(i,3):flowRes(i,5))];
        
        VT2(i,:) = [trapz(tmpInsp(:,1),tmpInsp(:,2))*(-1),trapz(tmpExp(:,1),tmpExp(:,2))];
    end
    
    %% old 
    for i = 1:nBreaths
    
        inspStart = flowRes(i,1);
        nextInspStart = flowRes(i,5);
    
        idx = inspStart:nextInspStart;
    
        % Inspiratory tidal volume
        inspIdx = flowRes(i,1):flowRes(i,3);
        VT(i) = trapz(t(inspIdx), max(flowFilt(inspIdx)*(-1),0));
    
        % Breath duration
        breathDur = t(nextInspStart) - t(inspStart);
    
        % Breath-by-breath respiratory rate
        RR(i) = 60 / breathDur;
    
        % Breath-by-breath minute ventilation
        VE_breath(i) = VT(i) * RR(i);
    
        breathTime(i) = t(inspStart);
    end
    %%
    %% Continuous breath-by-breath VE at the same sampling rate as flow
    VE_signal = nan(size(flowFilt));
    
    for i = 1:nBreaths-1
        idx = flowRes(i,1):flowRes(i+1,1);
        VE_signal(idx) = VE_breath(i);
    end
    valid = ~isnan(VE_breath);

    VE_interp = interp1( ...
        breathTime(valid), ...
        VE_breath(valid), ...
        t, ...
        'previous', ...
        'extrap');
        %%
    app.data(ch_idx).name = 'min. vent.';
    app.data(ch_idx).unit = 'l/min';
    app.data(ch_idx).tic_multipl = app.data(app.settings.channel_idx.res_flow).tic_multipl;
    
    if size(VE_interp,2)> size(VE_interp,1)
        VE_interp = VE_interp';
    end
    app.data(ch_idx).data = VE_interp;
    app.data(ch_idx).derived = true;
    app.data(ch_idx).ts = app.data(app.settings.channel_idx.res_flow).ts;
       
     
end
end

