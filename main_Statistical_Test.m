 c     % _________________________________________________________________________
%  MFO vs IMFO 统计学性能对比测试 (鲁棒性验证)
%  功能：
%  1. 独立运行算法 N 次 (例如 10 次 or 30 次)
%  2. 统计 Best, Worst, Mean, Std 指标
%  3. 绘制箱线图 (Boxplot) 直观展示分布情况
% _________________________________________________________________________

clear all; clc; close all;

%% 1. 实验设置
Run_Times = 10;           % 独立运行次数 (建议 10 或 30)
ESS_num = 10;             % 储能数量 (保持高难度)
ESS_Max_S = 2500;         % 最大容量
SearchAgents_no = 80;     % 种群规模
Max_iteration = 200;      % 迭代次数

% 变量边界
lb = [2*ones(1,ESS_num), 100*ones(1,ESS_num)]; 
ub = [33*ones(1,ESS_num), ESS_Max_S*ones(1,ESS_num)]; 
dim = ESS_num * 2;

% 选择测试场景 (这里以场景 B 过压为例，因为最难，最能看出稳定性)
% 如果想测场景 A，把 Scenario_Type 改为 1
Scenario_Type = 2; 
fobj = @(x) ESS_CostFunction(x, ESS_num, Scenario_Type);

%% 2. 循环测试
Results_MFO = zeros(Run_Times, 1);
Results_IMFO = zeros(Run_Times, 1);

fprintf('开始统计测试 (共 %d 次运行)...\n', Run_Times);
disp('--------------------------------------------------');

for i = 1:Run_Times
    fprintf('>>> 正在进行第 %d / %d 次运行...\n', i, Run_Times);
    
    % --- 运行 MFO ---
    t1 = tic;
    [Best_Score_M, ~, ~] = MFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
    t_m = toc(t1);
    Results_MFO(i) = Best_Score_M;
    
    % --- 运行 IMFO ---
    t2 = tic;
    [Best_Score_I, ~, ~] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
    t_i = toc(t2);
    Results_IMFO(i) = Best_Score_I;
    
    fprintf('    Run %d: MFO=%.4f (%.1fs) | IMFO=%.4f (%.1fs)\n', ...
            i, Best_Score_M, t_m, Best_Score_I, t_i);
end

%% 3. 计算统计指标
Stats_MFO = [min(Results_MFO), max(Results_MFO), mean(Results_MFO), std(Results_MFO)];
Stats_IMFO = [min(Results_IMFO), max(Results_IMFO), mean(Results_IMFO), std(Results_IMFO)];

%% 4. 结果输出与绘图

% --- 文本表格 ---
disp(' ');
disp('================================================================================');
disp('                          统计学对比结果分析 (Statistics)                       ');
disp('================================================================================');
fprintf('%-10s | %-12s | %-12s | %-12s | %-12s\n', 'Algorithm', 'Best(最优)', 'Worst(最差)', 'Mean(平均)', 'Std(标准差)');
disp('--------------------------------------------------------------------------------');
fprintf('%-10s | %-12.4f | %-12.4f | %-12.4f | %-12.4f\n', ...
    'MFO', Stats_MFO(1), Stats_MFO(2), Stats_MFO(3), Stats_MFO(4));
fprintf('%-10s | %-12.4f | %-12.4f | %-12.4f | %-12.4f\n', ...
    'IMFO', Stats_IMFO(1), Stats_IMFO(2), Stats_IMFO(3), Stats_IMFO(4));
disp('================================================================================');

% --- 箱线图 (Boxplot) ---
% 这是论文中证明算法稳定性的关键图表
figure('Name', 'Statistical Boxplot', 'Position', [300, 300, 600, 500]);
boxplot([Results_MFO, Results_IMFO], {'MFO', 'IMFO'});
title(['算法稳定性对比 (独立运行 ' num2str(Run_Times) ' 次)']);
ylabel('适应度值 (Fitness)');
grid on;

% 美化箱线图
h = findobj(gca,'Tag','Box');
patch(get(h(1),'XData'),get(h(1),'YData'),'r','FaceAlpha',0.5); % IMFO 红色
patch(get(h(2),'XData'),get(h(2),'YData'),'k','FaceAlpha',0.5); % MFO 黑色