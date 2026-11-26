function auto_bp(app) 
%auto_Bb checks if bb is already detected and runs  if
%not 
%   Detailed explanation goes here
if isempty(app.bp_res)
    if ~isnan(app.settings.channel_idx.bldp)
        [data,ts,~, ~] = current_signal(app, app.settings.channel_idx.bldp);
%         data = lowpass(data,3,1/ts(1));
        try
            [footIndex, systolicIndex, notchIndex, dicroticIndex ] = bp_dect( data, 200, 1, 'mmHg', 1);
        catch
            warndlg('no proper bloodpressure waveforms detected - bloodpressure calculation skipped')
            app.bp_res.fail = true;
            return
        end
        
        %% neu
        d_foot= diff(footIndex);
        d_foot = d_foot-mean(d_foot);
        d_foot = d_foot/std(d_foot);
        d_sys= diff(systolicIndex);
        d_sys = d_sys-mean(d_sys);
        d_sys = d_sys/std(d_sys);

        %low_foot = find(d_foot<-2);
        high_foot = find(d_foot>2);

        %low_sys = find(d_sys<-2);
        high_sys = find(d_sys>2);

        if ~isempty(high_sys) & ~isempty(high_foot)
            high = unique([high_foot,high_sys]);
            %low = unique([low_foot,low_sys]);
            tmp_footIndex = {};
            tmp_systolicIndex = {};
            tmp_notchIndex = {};
            tmp_dicroticIndex = {};
            for i = length(high):-1:1
                tmp_data = data(systolicIndex(high(i)):systolicIndex(high(i)+1));
                [tmp_footIndex{i}, tmp_systolicIndex{i}, tmp_notchIndex{i}, tmp_dicroticIndex{i} ] = bp_dect( tmp_data, 200, 1, 'mmHg', 1);
                tmp_footIndex{i} = tmp_footIndex{i}-1 +systolicIndex(high(i));
                tmp_systolicIndex{i} = tmp_systolicIndex{i}-1 +systolicIndex(high(i));
                tmp_notchIndex{i} = tmp_notchIndex{i}-1 +systolicIndex(high(i));
                tmp_dicroticIndex{i} = tmp_dicroticIndex{i}-1 +systolicIndex(high(i));
            end
        end
        
        for  i = 1 :length(tmp_footIndex)
            dicroticIndex = unique([dicroticIndex, tmp_dicroticIndex{i}]);
            footIndex = unique([footIndex, tmp_footIndex{i}]);
            notchIndex = unique([notchIndex, tmp_notchIndex{i}]);
            systolicIndex = unique([systolicIndex, tmp_systolicIndex{i}]);
        end

        %%
        
        results.foot_idx = unique(footIndex);
        results.systolic_idx = unique(systolicIndex);
        results.notch_idx = unique(notchIndex);
        results.dicrotic_idx = unique(dicroticIndex);
        results.ts = ts(1);
        app.bp_res = results;
        derived_bp_signals(app)
        app.settings.done.bp = true;
    end
end
end