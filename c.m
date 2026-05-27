%% ========================================================================
%  MFO vs IMFO 算法性能对比测试主函数 (完整集成版)
%  场景：配电网重构与无功优化对比
%  作者：Gemini (基于王杰鑫论文复现)
%  日期：2026-01-29
%% ========================================================================
clear; clc; close all;
% rng(1); % 固定随机种子，保证实验可重复性

%% 1. 实验参数设定
ESS_num = 4;              % 储能/控制变量数量
Max_iteration = 300;      % 最大迭代次数
SearchAgents_no = 30;     % 种群规模

% 决策变量范围设定：[位置(节点2-33), 容量(100-1500kVA)]
lb = [2 * ones(1, ESS_num), 100 * ones(1, ESS_num)]; 
ub = [33 * ones(1, ESS_num), 2000 * ones(1, ESS_num)]; 
dim = ESS_num * 2;

% 定义目标函数：此处以场景2(光伏过压)为例
fobj = @(x) ESS_CostFunction(x, ESS_num, 1); 

%% 2. 算法运行
disp('>>> 正在运行第一次实验 (Standard MFO)...');
% rng(1); % 运行前重置种子
tic;
[Score_MFO, Pos_MFO, Curve_MFO] = MFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
Time_MFO = toc;

disp('>>> 正在运行第二次实验 (Improved IMFO)...');
%               
% rng(1); % 再次运行前重新重置种子，确保 RNG 状态完全一致
tic;
[Score_IMFO, Pos_IMFO, Curve_IMFO] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
Time_IMFO = toc;

%% 3. 指标深度解析 (复现论文评价体系)
[~, ~, F_obj_M, Det_M] = fobj(Pos_MFO);
[~, ~, F_obj_I, Det_I] = fobj(Pos_IMFO);

% 打印综合指标对比表 (修正后的代码)
fprintf(['\n', repmat('=',1,65), '\n']); 
fprintf('%-15s | %-15s | %-15s | %-10s\n', '测试指标', '标准 MFO', '改进 IMFO', '提升率(%)');
fprintf([repmat('-',1,65), '\n']);
fprintf('%-15s | %-15.4f | %-15.4f | %-10.2f%%\n', '最优适应度', Score_MFO, Score_IMFO, (Score_MFO-Score_IMFO)/Score_MFO*100);
fprintf('%-15s | %-15.4f | %-15.4f | %-10.2f%%\n', '电压偏差(f1)', F_obj_M(1), F_obj_I(1), (F_obj_M(1)-F_obj_I(1))/F_obj_M(1)*100);
fprintf('%-15s | %-15.4f | %-15.4f | %-10.2f%%\n', '投资成本(f2)', F_obj_M(2), F_obj_I(2), (F_obj_M(2)-F_obj_I(2))/F_obj_M(2)*100);
fprintf('%-15s | %-15.4f | %-15.4f | %-10.2f%%\n', '网损(f3/MW)', F_obj_M(3), F_obj_I(3), (F_obj_M(3)-F_obj_I(3))/F_obj_M(3)*100);
fprintf('%-15s | %-15.2fs | %-15.2fs | %-10.2f%%\n', '计算耗时', Time_MFO, Time_IMFO, (Time_MFO-Time_IMFO)/Time_MFO*100);
fprintf(['\n', repmat('=',1,65), '\n']);

%% 4. 绘图展示 (收敛性与电压治理效果)
% 图1: 收敛特性曲线图
figure('Color', 'w', 'Name', '收敛过程对比');
plot(Curve_MFO, 'b--', 'LineWidth', 1.5); hold on;
plot(Curve_IMFO, 'r-', 'LineWidth', 2);
xlabel('迭代次数'); ylabel('综合适应度值');
title('算法收敛特性对比');
legend('标准 MFO', '改进 IMFO (Circle+动态逃逸+透镜反向)');
grid on;

% 图2: 节点电压分布图 (验证电压改善效果)
figure('Color', 'w', 'Name', '电压分布对比');
plot(Det_M.V_base, 'k:', 'LineWidth', 1.5, 'Marker', 'none'); hold on;
plot(Det_M.V_ctrl, 'b-o', 'LineWidth', 1, 'MarkerSize', 4);
plot(Det_I.V_ctrl, 'r-s', 'LineWidth', 1, 'MarkerSize', 4);
yline(0.93, 'g--', '下限 0.93'); yline(1.07, 'g--', '上限 1.07');
xlabel('节点编号'); ylabel('电压幅值 (pu)');
title('优化前后节点电压分布对比');
legend('原始状态', 'MFO 优化', 'IMFO 优化');
ylim([0.9 1.1]); grid on;

%% 5. 最终选址定容结果展示 (新增部分)
% 解析决策变量：前 ESS_num 个为位置，后 ESS_num 个为容量
MFO_Loc = round(Pos_MFO(1:ESS_num));       % 位置需取整
MFO_Cap = Pos_MFO(ESS_num+1:end);          % 容量保留小数
IMFO_Loc = round(Pos_IMFO(1:ESS_num));
IMFO_Cap = Pos_IMFO(ESS_num+1:end);

fprintf(['\n', repmat('=',1,60), '\n']);
fprintf('>>> 最终储能选址定容方案对比 <<<\n');
fprintf([repmat('-',1,60), '\n']);
fprintf('%-8s | %-22s | %-22s\n', 'ESS序号', '标准 MFO (节点 / 容量)', '改进 IMFO (节点 / 容量)');
fprintf([repmat('-',1,60), '\n']);

for i = 1:ESS_num
    fprintf('  #%d     | Node %-2d : %6.1f kVA   | Node %-2d : %6.1f kVA\n', ...
        i, MFO_Loc(i), MFO_Cap(i), IMFO_Loc(i), IMFO_Cap(i));
end
fprintf([repmat('=',1,60), '\n']);

% 


% 图3: 选址定容对比直方图 (直观展示)
figure('Color', 'w', 'Name', '选址定容详细对比');
b = bar([MFO_Cap; IMFO_Cap]');
b(1).FaceColor = [0.2 0.4 0.8]; % MFO 蓝色
b(2).FaceColor = [0.8 0.2 0.2]; % IMFO 红色
xlabel('储能装置编号 (ESS Index)');
ylabel('配置容量 (kVA)');
title('各储能节点选址与容量配置对比');
legend('MFO', 'IMFO');
grid on;

% 在柱状图上方标注选址节点
xtips1 = b(1).XEndPoints;
ytips1 = b(1).YEndPoints;
labels1 = string(MFO_Loc);
text(xtips1, ytips1, labels1, 'HorizontalAlignment','center',...
    'VerticalAlignment','bottom', 'FontSize', 8, 'Color', 'b', 'FontWeight','bold');

xtips2 = b(2).XEndPoints;
ytips2 = b(2).YEndPoints;
labels2 = string(IMFO_Loc);
text(xtips2, ytips2, labels2, 'HorizontalAlignment','center',...
    'VerticalAlignment','bottom', 'FontSize', 8, 'Color', 'r', 'FontWeight','bold');
    
text(0.5, max([MFO_Cap, IMFO_Cap])*1.1, '注: 柱顶数字代表接入节点编号', 'FontSize', 10);