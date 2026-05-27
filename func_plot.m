% MFO 绘图工具函数
% 功能: 绘制基准测试函数的 3D 表面图 (Surface Plot)
% 注意: 仅用于可视化，只展示前两个维度 (x1, x2) 的变化

function func_plot(func_name)

% 获取函数的边界范围，用于确定绘图的坐标轴范围
[lb,ub,dim,fobj]=Get_Functions_details(func_name);

% ---------------- 定义绘图网格范围 ----------------     
% 根据不同的函数，设置合适的 x 和 y 轴采样点
switch func_name 
    case 'F1' 
        x=-100:2:100; y=x; % 范围 [-100,100]，步长 2
    case 'F2' 
        x=-100:2:100; y=x; 
    case 'F3' 
        x=-100:2:100; y=x; 
    case 'F4' 
        x=-100:2:100; y=x; 
    case 'F5' 
        x=-200:2:200; y=x; 
    case 'F6' 
        x=-100:2:100; y=x; 
    case 'F7' 
        x=-1:0.03:1;  y=x; 
    case 'F8' 
        x=-500:10:500;y=x; 
    case 'F9' 
        x=-5:0.1:5;   y=x;   
    case 'F10' 
        x=-20:0.5:20; y=x;
    case 'F11' 
        x=-500:10:500; y=x;
    case 'F12' 
        x=-10:0.1:10; y=x;
    case 'F13' 
        x=-5:0.08:5; y=x;
    case 'F14' 
        x=-100:2:100; y=x;
    case 'F15' 
        x=-5:0.1:5; y=x;
    case 'F16' 
        x=-1:0.01:1; y=x;
    case 'F17' 
        x=-5:0.1:5; y=x;
    case 'F18' 
        x=-5:0.06:5; y=x;
    case 'F19' 
        x=-5:0.1:5; y=x;
    case 'F20' 
        x=-5:0.1:5; y=x;        
    case 'F21' 
        x=-5:0.1:5; y=x;
    case 'F22' 
        x=-5:0.1:5; y=x;     
    case 'F23' 
        x=-5:0.1:5; y=x;  
end    

% ---------------- 计算函数高度值 (Z轴) ----------------
L=length(x);
f=[];

for i=1:L
    for j=1:L
        % 对于大多数函数，计算二维输入 [x, y] 的目标函数值
        if strcmp(func_name,'F15')==0 && strcmp(func_name,'F19')==0 && strcmp(func_name,'F20')==0 && strcmp(func_name,'F21')==0 && strcmp(func_name,'F22')==0 && strcmp(func_name,'F23')==0
            f(i,j)=fobj([x(i),y(j)]);
        end
        
        % --- 特殊处理高维固定函数 ---
        % 对于某些特定函数(如F15)，其定义维度大于2。
        % 为了画出3D图，我们将前两维设为变量 x,y，其余维度固定为 0。
        
        if strcmp(func_name,'F15')==1
            f(i,j)=fobj([x(i),y(j),0,0]);
        end
        if strcmp(func_name,'F19')==1
            f(i,j)=fobj([x(i),y(j),0]);
        end
        if strcmp(func_name,'F20')==1
            f(i,j)=fobj([x(i),y(j),0,0,0,0]);
        end       
        if strcmp(func_name,'F21')==1 || strcmp(func_name,'F22')==1 ||strcmp(func_name,'F23')==1
            f(i,j)=fobj([x(i),y(j),0,0]);
        end          
    end
end

% ---------------- 绘制曲面 ----------------
surfc(x,y,f,'LineStyle','none'); % 绘制包含等高线的曲面图，不显示网格线

end