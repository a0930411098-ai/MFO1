% _________________________________________________________________________
%  MFO vs IMFO 全维度性能对比测试主程序 (Final Version)
%  
%  对比维度：
%  1. 收敛速度与精度 (Fitness)
%  2. 分项指标详情 (f1电压, f2成本, f3网损)
%  3. 最终选址定容方案 (Location & Capacity)
%  4. 电压治理效果曲线
% _________________________________________________________________________

clear all; clc; close all;
rng(1);
%% 1. 通用实验参数
ESS_num = 10;              % 储能数量
ESS_Max_S = 1500;         % 单机最大容量 (kVA)
SearchAgents_no = 50;     % 种群规模
Max_iteration = 200;       % 迭代次数

lb = [2*ones(1,ESS_num), 100*ones(1,ESS_num)]; 
ub = [33*ones(1,ESS_num), ESS_Max_S*ones(1,ESS_num)]; 
dim = ESS_num * 2;

%% ==================================================
%%  第一轮：场景 A (重载欠压) 对比
%% ==================================================
disp('==================================================');
disp('>>> [Scenario A] 正在进行重载欠压场景对比...');
fobj_A = @(x) ESS_CostFunction(x, ESS_num, 1);

% 1. 运行 MFO
disp('   Running MFO ...'); t1=tic;
[Score_MFO_A, Pos_MFO_A, Curve_MFO_A] = MFO(SearchAgents_no, 100, lb, ub, dim, fobj_A);
Time_MFO_A = toc(t1);
[~, ~, F_obj_MFO_A, Det_MFO_A] = ESS_CostFunction(Pos_MFO_A, ESS_num, 1);

% 2. 运行 IMFO
disp('   Running IMFO ...'); t2=tic;
[Score_IMFO_A, Pos_IMFO_A, Curve_IMFO_A] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj_A);
Time_IMFO_A = toc(t2);
[~, ~, F_obj_IMFO_A, Det_IMFO_A] = ESS_CostFunction(Pos_IMFO_A, ESS_num, 1);

%% ==================================================
%%  第二轮：场景 B (光伏过压) 对比
%% ==================================================
disp('--------------------------------------------------');
disp('>>> [Scenario B] 正在进行光伏过压场景对比...');
fobj_B = @(x) ESS_CostFunction(x, ESS_num, 2);

% 1. 运行 MFO
disp('   Running MFO ...'); t3=tic;
[Score_MFO_B, Pos_MFO_B, Curve_MFO_B] = MFO(SearchAgents_no, 100, lb, ub, dim, fobj_B);
Time_MFO_B = toc(t3);
[~, ~, F_obj_MFO_B, Det_MFO_B] = ESS_CostFunction(Pos_MFO_B, ESS_num, 2);

% 2. 运行 IMFO
disp('   Running IMFO ...'); t4=tic;
[Score_IMFO_B, Pos_IMFO_B, Curve_IMFO_B] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj_B);
Time_IMFO_B = toc(t4);
[~, ~, F_obj_IMFO_B, Det_IMFO_B] = ESS_CostFunction(Pos_IMFO_B, ESS_num, 2);

%% ==================================================
%%  数据解析与文本输出
%% ==================================================
% 提取配置方案函数
get_cfg = @(pos) [round(pos(1:ESS_num)); pos(ESS_num+1:end)];

Cfg_MFO_A = get_cfg(Pos_MFO_A); Cfg_IMFO_A = get_cfg(Pos_IMFO_A);
Cfg_MFO_B = get_cfg(Pos_MFO_B); Cfg_IMFO_B = get_cfg(Pos_IMFO_B);

disp(' ');
disp('####################################################################');
disp('                        算法深度对比报告                            ');
disp('####################################################################');

% --- 表1: 综合指标对比 ---
disp('【表1: 综合性能指标对比】');
fprintf('%-8s | %-6s | %-10s | %-10s | %-10s | %-10s | %-8s\n', ...
    '场景', '算法', 'Fitness', 'f1(电压)', 'f2(成本)', 'f3(网损)', '耗时(s)');
disp('--------------------------------------------------------------------');
fprintf('A(重载)  | MFO    | %-10.4f | %-10.4f | %-10.4f | %-10.4f | %-8.2f\n', ...
    Score_MFO_A, F_obj_MFO_A(1), F_obj_MFO_A(2), F_obj_MFO_A(3), Time_MFO_A);
fprintf('A(重载)  | IMFO   | %-10.4f | %-10.4f | %-10.4f | %-10.4f | %-8.2f\n', ...
    Score_IMFO_A, F_obj_IMFO_A(1), F_obj_IMFO_A(2), F_obj_IMFO_A(3), Time_IMFO_A);
disp('--------------------------------------------------------------------');
fprintf('B(过压)  | MFO    | %-10.4f | %-10.4f | %-10.4f | %-10.4f | %-8.2f\n', ...
    Score_MFO_B, F_obj_MFO_B(1), F_obj_MFO_B(2), F_obj_MFO_B(3), Time_MFO_B);
fprintf('B(过压)  | IMFO   | %-10.4f | %-10.4f | %-10.4f | %-10.4f | %-8.2f\n', ...
    Score_IMFO_B, F_obj_IMFO_B(1), F_obj_IMFO_B(2), F_obj_IMFO_B(3), Time_IMFO_B);
disp('====================================================================');

% --- 表2: 选址定容方案对比 ---
disp(' ');
disp('【表2: 选址定容方案对比 (位置 / 容量kVA)】');
disp('--------------------------------------------------------------------');
disp('场景 A (重载欠压):');
fprintf('  MFO 方案: '); fprintf('[N%d: %.0f]  ', Cfg_MFO_A); fprintf('\n');
fprintf('  IMFO方案: '); fprintf('[N%d: %.0f]  ', Cfg_IMFO_A); fprintf('\n');
disp('--------------------------------------------------------------------');
disp('场景 B (光伏过压):');
fprintf('  MFO 方案: '); fprintf('[N%d: %.0f]  ', Cfg_MFO_B); fprintf('\n');
fprintf('  IMFO方案: '); fprintf('[N%d: %.0f]  ', Cfg_IMFO_B); fprintf('\n');
disp('####################################################################');

%% ==================================================
%%  绘图展示
%% ==================================================

% --- 图1: 收敛曲线对比 ---
figure('Name', '1. Convergence Comparison', 'Position', [50, 200, 800, 350]);
subplot(1, 2, 1);
plot(Curve_MFO_A, 'k--', 'LineWidth', 1.5); hold on; plot(Curve_IMFO_A, 'r-', 'LineWidth', 2);
title('场景A (重载) 收敛对比'); legend('MFO', 'IMFO'); grid on;
subplot(1, 2, 2);
plot(Curve_MFO_B, 'k--', 'LineWidth', 1.5); hold on; plot(Curve_IMFO_B, 'r-', 'LineWidth', 2);
title('场景B (过压) 收敛对比'); legend('MFO', 'IMFO'); grid on;

% --- 图2: 电压治理效果对比 ---
figure('Name', '2. Voltage Profile Comparison', 'Position', [50, 500, 800, 350]);
subplot(1, 2, 1);
plot(Det_MFO_A.V_base, 'b:', 'LineWidth', 1.5); hold on;
plot(Det_MFO_A.V_ctrl, 'k-o', 'MarkerSize',4); plot(Det_IMFO_A.V_ctrl, 'r-*', 'LineWidth',1.5);
yline(0.93, 'g--'); title('场景A 电压对比'); legend('原始','MFO','IMFO'); ylim([0.88 1.05]); grid on;

subplot(1, 2, 2);
plot(Det_MFO_B.V_base, 'b:', 'LineWidth', 1.5); hold on;
plot(Det_MFO_B.V_ctrl, 'k-o', 'MarkerSize',4); plot(Det_IMFO_B.V_ctrl, 'r-*', 'LineWidth',1.5);
yline(1.07, 'g--'); title('场景B 电压对比'); legend('原始','MFO','IMFO'); ylim([0.95 1.18]); grid on;

% --- 图3: 分项指标 (f1, f2, f3) 对比柱状图 ---
figure('Name', '3. Indicators Comparison', 'Position', [900, 200, 600, 500]);

% 数据准备
data_A = [F_obj_MFO_A; F_obj_IMFO_A]; % 2x3
data_B = [F_obj_MFO_B; F_obj_IMFO_B]; % 2x3

subplot(2,1,1);
b1 = bar(data_A, 'grouped');
title('场景A 分项指标对比 (MFO vs IMFO)');
xticklabels({'MFO', 'IMFO'});
legend('f1(电压)', 'f2(成本)', 'f3(网损)', 'Location', 'BestOutside');
grid on;

subplot(2,1,2);
b2 = bar(data_B, 'grouped');
title('场景B 分项指标对比 (MFO vs IMFO)');
xticklabels({'MFO', 'IMFO'});
legend('f1(电压)', 'f2(成本)', 'f3(网损)', 'Location', 'BestOutside');
grid on;