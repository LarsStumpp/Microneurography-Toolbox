function [results] = resp_det3(app)
%RESP_DET3 uses resp belt or spirometry flow or both to detect respiration 
%   Detailed explanation goes here
data = struct();
ch_idx = [app.settings.channel_idx.resp, app.settings.channel_idx.res_flow];

minRR = 4;      % breaths/min
maxRR = 120;     % breaths/min

results = struct();

if ~isnan(ch_idx(1))

    [data(1).data,data(1).ts,~, ~] = current_signal(app, app.settings.channel_idx.resp);
    data(1).fs = 1/data(1).ts(1);
    [b,a] = butter(3,[0.05 1.0]/((data(1).fs)/2),'bandpass');
    data(1).data_filt = movmean(filtfilt(b,a,data(1).data),round(1.5*data(1).fs));
    data(1).flow_filt = gradient(data(1).data_filt)*(data(1).fs);
    data(1).x = data(1).ts(1) : data(1).ts(1) : data(1).ts(2);

    minDist = round(data(1).fs * 60/maxRR);  % minimum samples between breaths

    prom = 0.25 * std(data(1).data_filt);  % tune this

    [inspNgPk, inspLoc] = findpeaks(-data(1).data_filt, ...
        'MinPeakDistance', minDist, 'MinPeakProminence', prom);
    
    [expPsPk, expLoc] = findpeaks(data(1).data_filt, ...
        'MinPeakDistance', minDist, 'MinPeakProminence', prom);

    if expLoc(1) < inspLoc(1)
        expLoc(1) = [];
        expPsPk(1) = [];
    end

    if inspLoc(end) < expLoc(end)
        expLoc(end) = [];
        expPsPk(end) = [];
    end
    
    idx_in = find(inspNgPk <0);

    idx_ex = nan(size(idx_in));

    for i = 1 :length(idx_in)
        try
            if expPsPk(idx_in(i)-1) > expPsPk(idx_in(i))
                idx_ex(i) = idx_in(i);
            else
                idx_ex(i) = idx_in(i)-1;
            end
        end
    end
    
    inspLoc(idx_in) = [];
    expLoc(idx_ex(~isnan(idx_ex))) = [];
    
    pkInspLoc = nan(size(inspLoc));
    pkExpLoc = nan(size(inspLoc));
    for i = 1:length(inspLoc)-1
        
        tmp_d = data(1).flow_filt(inspLoc(i):inspLoc(i+1));
        [~, tmp] = max(tmp_d);
        pkInspLoc(i) = inspLoc(i)-1+tmp;
        [~, tmp] = min(tmp_d);
        pkExpLoc(i) = inspLoc(i)-1+tmp;       
    end
    pkInspLoc(end) = [];
    pkExpLoc(end) = [];

    

    results(1).idx = [inspLoc(1:end-1),pkInspLoc,expLoc,pkExpLoc,inspLoc(2:end)];
%     results(1).ts = data(1).x(inspLoc(1:end-1));
    
end

if ~isnan(ch_idx(2))

    [data(2).data,data(2).ts,~, ~] = current_signal(app, app.settings.channel_idx.res_flow);
    data(2).fs = 1/data(2).ts(1);
    [b,a] = butter(4, 10/((data(2).fs)/2), 'low');
    data(2).data_filt = filtfilt(b,a,data(2).data)*(-1);
    data(2).flow_filt = filtfilt(b,a,data(2).data)*(-1); 
    data(2).x = data(2).ts(1) : data(2).ts(1) : data(2).ts(2);

    zeroXLoc = find(data(2).flow_filt .* circshift(data(2).flow_filt,1) <0);
    
    if isempty(zeroXLoc)
        ch_idx(2) = nan;
    else

        if zeroXLoc(1) == 1
            zeroXLoc(1) = [];
        end
    
        remIdx = find(diff(zeroXLoc) < data(2).fs/3);
        
        if ~isempty(remIdx)
            while ~isempty(remIdx)
                tmp_idx = [];
        
                if length(remIdx) >1
                    tmp_idx= remIdx(end);
                    remIdx(end) = [];
        
                    while ~isempty(remIdx) & tmp_idx(1)-1 == remIdx(end) 
                        tmp_idx = [remIdx(end),tmp_idx];
                        remIdx(end) = [];
                    end
                else
                    tmp_idx = remIdx;
                    remIdx = [];
                end
        
                toDel = [];
        
                if length(tmp_idx) == 1
                    toDel = [tmp_idx,tmp_idx+1];
                else
                    if data(2).flow_filt(zeroXLoc(tmp_idx(1))+1) - data(2).flow_filt(zeroXLoc(tmp_idx(1))-1) >= 0 
                        tmp_idx(1) = [];
                    else
                        tmp_idx(end) = [];
                    end
                    toDel = tmp_idx;
                    toDel(end+1) = toDel(end)+1;
        
                end
        
                zeroXLoc(toDel) = [];
            end
        end
        
        results(2).idx = [];
        remLast = false;
        while ~isempty(zeroXLoc)
            if data(2).flow_filt(zeroXLoc(1)+1) - data(2).flow_filt(zeroXLoc(1)-1) >= 0 
                tmp = nan(1,5);
                
                tmp(1) = zeroXLoc(1);
                zeroXLoc(1) = [];
    
                while isnan(tmp(3))
                    if ~isempty(zeroXLoc)
                        if data(2).flow_filt(zeroXLoc(1)+1) - data(2).flow_filt(zeroXLoc(1)+1) <= 0
                            tmp(3) = zeroXLoc(1);
                            zeroXLoc(1) = [];
                        else
                            zeroXLoc(1) = [];
                        end
                    else
                        remLast = true;
                        break
                    end
    
                end
    
                while isnan(tmp(5)) & ~remLast
                    if ~isempty(zeroXLoc)
                        if data(2).flow_filt(zeroXLoc(1)+1) - data(2).flow_filt(zeroXLoc(1)-1) >= 0
                            tmp(5) = zeroXLoc(1);
                            
                        else
                            zeroXLoc(1) = [];
                        end
                    else
                        remLast = true;
                        break
                    end
                end
                if ~remLast
                    [~,tmpIdx] = max(data(2).flow_filt(tmp(1):tmp(3)));
                    tmp(2) = tmp(1)+ tmpIdx-1; 
                    
                    [~,tmpIdx] = min(data(2).flow_filt(tmp(3):tmp(5)));
                    tmp(4) = tmp(3)+ tmpIdx-1;
                    results(2).idx(end+1,:) = tmp;
    
                end
    
            else
                zeroXLoc(1) = [];
            end
    
        end
    end
%     results(2).ts =  data(2).x(results(2).idx(:,1));

end

if sum(~isnan(ch_idx))==1

    if isnan(ch_idx(1))
        results(1) = [];
        results.idx = results.idx/data(2).fs;
    else
%         results(2) = [];
        results.idx = results.idx/data(1).fs;
    end
else
    fsFlow = data(2).fs;
    fsBelt = data(1).fs;
    
    flowT = results(2).idx / fsFlow;   % seconds
    beltT = results(1).idx / fsBelt;   % seconds
    
    tol = 0.5;
    
    combined = flowT;
    source = repmat("flow", size(flowT,1), 1);
    
    for i = 1:size(beltT,1)
    
        beltStart = beltT(i,1);
        beltEnd   = beltT(i,5);
    
        flowStart = flowT(:,1);
        flowEnd   = flowT(:,5);
    
        overlap = flowStart < beltEnd & flowEnd > beltStart;
    
        closeStart = abs(flowStart - beltStart) < tol;
    
        if ~any(overlap | closeStart)
            combined = [combined; beltT(i,:)];
            source = [source; "belt"];
        end
    end
    
    [~,idx] = sort(combined(:,1));
    combined = combined(idx,:);
    source = source(idx);
    results = struct();
    results.idx = combined;
    
end
results.dt = results.idx(:,5)-results.idx(:,1);
results.rate_inst = 60* results.dt.^(-1); 
results.dt_mean = mean(results.dt);
results.rate_mean = mean(results.rate_inst);
