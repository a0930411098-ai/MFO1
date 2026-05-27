% _________________________________________________________________________
%  IMFO 不同迭代次数 (Max_iteration) 性能对比实验
%  
%  目的：
%  验证算法在不同“时间预算”下的表现。
%  由于 IMFO 的自适应因子 alpha 和体力参数 epsilon 都依赖于 Max_iteration，
%  改变此参数会直接改变算法的搜索轨迹和收敛策略。
% _________________________________________________________________________

clear all; clc; close all;

%% 1. 实验设置
ESS_num = 10;             % 储能数量 (建议保持较高维度以体现差异)
ESS_Max_S = 2500;         % 容量上限
SearchAgents_no = 60;     % 种群规模固定

% 定义要对比的迭代次数列表
Iter_List = [100, 300, 500]; 
Colors = {'b-', 'g-', 'r-'}; % 绘图颜色：蓝、绿、红

% 选择场景 (建议选场景 B 过压，难度大)
Scenario_Type = 2; 
fobj = @(x) ESS_CostFunction(x, ESS_num, Scenario_Type);

% 变量边界
lb = [2*ones(1,ESS_num), 100*ones(1,ESS_num)]; 
ub = [33*ones(1,ESS_num), ESS_Max_S*ones(1,ESS_num)]; 
dim = ESS_num * 2;

%% 2. 循环测试不同迭代次数
Results = struct(); % 结构体存储结果

fprintf('==========================================================\n');
fprintf('   IMFO 迭代次数敏感性分析 (Max_iteration Sensitivity)   \n');
fprintf('==========================================================\n');

for k = 1:length(Iter_List)
    curr_iter = Iter_List(k);
    fprintf('>>> 正在运行实验 %d/%d: Max_iteration = %d ...\n', k, length(Iter_List), curr_iter);
    
    % 计时并运行
    t_start = tic;
    [Best_Score, Best_Pos, Curve] = IMFO(SearchAgents_no, curr_iter, lb, ub, dim, fobj);
    elapsed_time = toc(t_start);
    
    % 获取详细指标
    [~, ~, F_objs, ~] = ESS_CostFunction(Best_Pos, ESS_num, Scenario_Type);
    
    % 存储数据
    Results(k).Iter = curr_iter;
    Results(k).Score = Best_Score;
    Results(k).Curve = Curve;
    Results(k).Time = elapsed_time;
    Results(k).f1 = F_objs(1);
    Results(k).f2 = F_objs(2);
    Results(k).f3 = F_objs(3);
    
    fprintf('    完成. Fitness: %.4f | 耗时: %.2f s\n', Best_Score, elapsed_time);
end

%% 3. 结果可视化

% --- 绘图 1: 收敛曲线对比 ---
figure('Name', 'Iteration Comparison', 'Position', [200, 200, 900, 500]);
hold on;

for k = 1:length(Iter_List)
    % 绘制每条曲线
    % 为了能在同一张图上看清，横坐标归一化 (0% -> 100% 进度) 
    % 或者直接用真实迭代次数（这里用真实次数，更能看出长跑的优势）
    plot(1:Iter_List(k), Results(k).Curve, Colors{k}, 'LineWidth', 2);
end

title(['IMFO 在不同迭代设定下的收敛轨迹 (场景 B)']);
xlabel('迭代次数 (Iterations)');
ylabel('适应度值 (Fitness)');
grid on;

% 生成图例
legend_str = cell(1, length(Iter_List));
for k = 1:length(Iter_List)
    legend_str{k} = ['Max\_Iter = ' num2str(Iter_List(k))];
end
legend(legend_str, 'Location', 'NorthEast');

% --- 绘图 2: 最终指标对比柱状图 ---
figure('Name', 'Metrics Comparison', 'Position', [200, 200, 600, 500]);
fitness_vals = [Results.Score];
cost_vals = [Results.f2];

subplot(2,1,1);
bar(fitness_vals, 'FaceColor', [0.2 0.6 0.8]);
xticklabels(legend_str);
ylabel('Fitness (越小越好)');
title('最终适应度对比');
grid on;

% 在柱子上标数值
for i = 1:length(fitness_vals)
    text(i, fitness_vals(i), num2str(fitness_vals(i), '%.4f'), ...
         'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
end

subplot(2,1,2);
bar(cost_vals, 'FaceColor', [0.8 0.4 0.2]);
xticklabels(legend_str);
ylabel('投资成本 f2 (越小越好)');
title('最终投资成本对比');
grid on;

%% 4. 详细数据表格输出
disp(' ');
disp('####################################################################');
disp('                        实验结果汇总表                              ');
disp('####################################################################');
fprintf('%-10s | %-10s | %-10s | %-10s | %-10s | %-10s\n', ...
        'Max_Iter', 'Fitness', 'f1(电压)', 'f2(成本)', 'f3(网损)', '耗时(s)');
disp('--------------------------------------------------------------------');

for k = 1:length(Iter_List)
    fprintf('%-10d | %-10.4f | %-10.4f | %-10.4f | %-10.4f | %-10.2f\n', ...
        Results(k).Iter, ...
        Results(k).Score, ...
        Results(k).f1, ...
        Results(k).f2, ...
        Results(k).f3, ...
        Results(k).Time);
end
disp('####################################################################');