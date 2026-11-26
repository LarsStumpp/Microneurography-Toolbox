classdef pointer_resp_new < handle
    %POINTER manages  the data to display and the rwaves to display
    %   Detailed explanation goes here
    
    properties
        startIdx
        stopIdx
        dsplIdx
        dsplInsp
        dur
%         ax_1
%         ax_2
        length
        dual
        sigSel
    end
    
    events
        new_frame
    end
    
    methods
        function obj = pointer_resp_new (app)
            if ~isnan(app.settings.sigSel)
                obj.dual = false;
                obj.sigSel = app.settings.sigSel;
                obj.dur = int64(app.edt_window.Value*app.data(obj.sigSel).fs);
                obj.startIdx = int64(1);
                obj.stopIdx = int64(obj.startIdx +obj.dur);
                obj.dsplIdx{1} = app.respRes.ts(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1),2);
                obj.dsplInsp = app.respRes.insp(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1));
                obj.length = size(app.data(obj.sigSel).data,1);
            else
                obj.dual = true;
                obj.sigSel = 1;
                obj.dur = [int64(app.edt_window.Value*app.data(1).fs)...
                           int64(app.edt_window.Value*app.data(2).fs)];
                obj.startIdx = [int64(1),int64(1)];
                obj.stopIdx = [int64(obj.startIdx(1) +obj.dur(1)),int64(obj.startIdx(2) +obj.dur(2))];
                obj.dsplIdx{1} = app.respRes.ts(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1),2);
                obj.dsplInsp = app.respRes.insp(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1));
                obj.dsplIdx{2} = app.respRes.ts(app.respRes.ts(:,3)>= obj.startIdx(2) & app.respRes.ts(:,3)<= obj.stopIdx(2),3);
                
                obj.length = [size(app.data(1).data,1),size(app.data(2).data,1)];
            end
%             notify (obj, 'new_frame') 
        end
        


        function  obj = next_frame(obj,app)
           
            if obj.stopIdx(1) + (obj.dur(1)*4/5) > obj.length(1)
                obj.stopIdx(1) = int64(obj.length(1));
                obj.startIdx(1) = int64(obj.stopIdx(1)-obj.dur(1));
            else 
                obj.startIdx(1) = int64(obj.startIdx(1) + (obj.dur(1)*4/5));
                obj.stopIdx(1) = int64(obj.startIdx(1) +obj.dur(1));
            end

            obj.dsplIdx{1} = app.respRes.ts(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1),2);
            obj.dsplInsp = app.respRes.insp(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1));
            if obj.dual
                if obj.stopIdx(1) == int64(obj.length(1))
                    obj.stopIdx(2) = int64(obj.length(2));
                    obj.startIdx(2) = int64(obj.stopIdx(2)-obj.dur(2));
                else
                    obj.startIdx(2) = int64(double(obj.startIdx(1))/double(app.data(1).fs)*double(app.data(2).fs));
                    obj.stopIdx(2) = int64(obj.startIdx(2)+obj.dur(2));
                end
                obj.dsplIdx{2} = app.respRes.ts(app.respRes.ts(:,3)>= obj.startIdx(2) & app.respRes.ts(:,3)<= obj.stopIdx(2),3);
            end              
            notify (obj,'new_frame')
        end
        
        
        
        function  obj = prev_frame(obj,app)


            if obj.startIdx(1) - (obj.dur(1)*4/5) < 1
                obj.startIdx(1) = int64(1);
                obj.stopIdx(1) = int64(obj.startIdx(1)+obj.dur(1));
            else 
                obj.startIdx(1) = int64(obj.startIdx(1) - (obj.dur(1)*4/5));
                obj.stopIdx(1) = int64(obj.startIdx(1) +obj.dur(1));
            end

            obj.dsplIdx{1} = app.respRes.ts(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1),2);
            obj.dsplInsp = app.respRes.insp(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1));
            if obj.dual
                if obj.startIdx(1) == int64(1)
                    obj.startIdx(2) = int64(1);
                    obj.stopIdx(2) = int64(obj.startIdx(2)+obj.dur(2));
                else
                    obj.startIdx(2) = int64(double(obj.startIdx(1))/double(app.data(1).fs)*double(app.data(2).fs));
                    obj.stopIdx(2) = int64(obj.startIdx(2)+obj.dur(2));
                end
                obj.dsplIdx{2} = app.respRes.ts(app.respRes.ts(:,3)>= obj.startIdx(2) & app.respRes.ts(:,3)<= obj.stopIdx(2),3);
            end
            notify (obj,'new_frame')
        end
               
        function obj = get_frame(obj, idx,app)
            obj.startIdx(1) = int64(idx*app.data(obj.sigSel).fs);
            obj.stopIdx(1) = obj.startIdx(1) +obj.dur(1);
            if obj.startIdx(1) < 1clc
                
                obj.startIdx(1) = int64(1);
                obj.stopIdx(1) = int64(obj.startIdx(1) +obj.dur(1));
            end
            if obj.stopIdx(1) > obj.length(1)
                obj.stopIdx(1) = int64(obj.length(1));
                obj.startIdx(1) = int64(obj.stopIdx(1)-obj.dur(1));
            end
            obj.dsplIdx{1} = app.respRes.ts(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1),2);
            obj.dsplInsp = app.respRes.insp(app.respRes.ts(:,2)>= obj.startIdx(1) & app.respRes.ts(:,2)<= obj.stopIdx(1));
            if obj.dual
                if obj.startIdx(1) == int64(1)
                    obj.startIdx(2) = int64(1);
                    obj.stopIdx(2) = int64(1+obj.dur(2));
                elseif obj.stopIdx(1) == int64(obj.length(1))
                    obj.stopIdx(2) = int64(obj.length(2));
                    obj.startIdx(2) = int64(obj.stopIdx(2)-obj.dur(2));
                else
                    obj.startIdx(2) = int64(obj.startIdx(1)/app.data(1).fs*app.data(2).fs);
                    obj.stopIdx(2) = int64(obj.startIdx(2)+obj.dur(2));
                end
                obj.dsplIdx{2} = app.respRes.ts(app.respRes.ts(:,3)>= obj.startIdx(2) & app.respRes.ts(:,3)<= obj.stopIdx(2),3);
            end
            notify(obj, 'new_frame')
        end
            
    end
    
end

