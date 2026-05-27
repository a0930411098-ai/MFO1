%% ========================================================================
%  MFO vs IMFO vs MFO2 全场景性能对比测试主程序
%  对比维度：场景1 (重载欠压) vs 场景2 (光伏过压)
%% ========================================================================
clear; clc; close all;
rng(1); 

%% 1. 实验参数设定
ESS_num = 10;              % 储能数量
Max_iteration = 100;       % 迭代次数
SearchAgents_no = 50;      % 种群规模
lb = [2 * ones(1, ESS_num), 100 * ones(1, ESS_num)]; 
ub = [33 * ones(1, ESS_num), 1500 * ones(1, ESS_num)]; 
dim = ESS_num * 2;

scenarios = [1, 2];        % 场景1: 重载; 场景2: 光伏接入 [cite: 9, 204]
sc_names = {'重载欠压场景', '光伏过压场景'};

for sc = scenarios
    fprintf(['\n\n', repmat('*',1,30), ' 正在执行: %s ', repmat('*',1,30), '\n'], sc_names{sc});
    fobj = @(x) ESS_CostFunction(x, ESS_num, sc);

    %% 2. 算法运行
    % --- MFO ---
    rng(1);
    tic;
    [Score_MFO, Pos_MFO, Curve_MFO] = MFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
    Time_MFO = toc;

    % --- IMFO --- [cite: 6, 24]
    rng(1);
    tic;
    [Score_IMFO, Pos_IMFO, Curve_IMFO] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
    Time_IMFO = toc;

    % % --- IMFO_  ---
    % rng(1);
    % tic;
    % [Score_MFO2, Pos_MFO2, Curve_MFO2] = IMFO_(SearchAgents_no, Max_iteration, lb, ub, dim, fobj);
    % Time_MFO2 = toc;

    %% 3. 指标提取
    [~, ~, F_MFO, Det_M] = fobj(Pos_MFO);
    [~, ~, F_IMFO, Det_I] = fobj(Pos_IMFO);
    % [~, ~, F_MFO2, Det_M2] = fobj(Pos_MFO2);

%% 4. 打印当前场景报告 (高精度版)
fprintf(['\n', repmat('=',1,100), '\n']); % 增加宽度以适应高精度显示
fprintf('%-15s | %-16s | %-16s | %-16s | %-10s\n', '测试指标', '标准 MFO', '论文 IMFO', '强化 MFO2', '最佳算法');
fprintf([repmat('-',1,100), '\n']);

% 定义算法名称列表
alg_names = {'MFO', 'IMFO', 'MFO2'};

% 1. 计算最优适应度 (高精度展示)
[~, idx_fit] = min([Score_MFO, Score_IMFO, Score_MFO2]);
fprintf('%-15s | %-16.8f | %-16.8f | %-16.8f | %-10s\n', '最优适应度', Score_MFO, Score_IMFO, Score_MFO2, alg_names{idx_fit});

% 2. 计算电压偏差(f1) (高精度展示，用于识别 20 维下的精修能力)
[~, idx_f1] = min([F_MFO(1), F_IMFO(1), F_MFO2(1)]);
fprintf('%-15s | %-16.8f | %-16.8f | %-16.8f | %-10s\n', '电压偏差(f1)', F_MFO(1), F_IMFO(1), F_MFO2(1), alg_names{idx_f1});
% 2. 计算电压偏差(f1) (高精度展示，用于识别 20 维下的精修能力)
[~, idx_f2] = min([F_MFO(2), F_IMFO(2), F_MFO2(2)]);
fprintf('%-15s | %-16.8f | %-16.8f | %-16.8f | %-10s\n', '成本(f2)', F_MFO(2), F_IMFO(2), F_MFO2(2), alg_names{idx_f2});
% 3. 计算网损(f3) (高精度展示)
[~, idx_f3] = min([F_MFO(3), F_IMFO(3), F_MFO2(3)]);
fprintf('%-15s | %-16.8f | %-16.8f | %-16.8f | %-10s\n', '网损(f3/MW)', F_MFO(3), F_IMFO(3), F_MFO2(3), alg_names{idx_f3});

% 4. 计算耗时
[~, idx_time] = min([Time_MFO, Time_IMFO, Time_MFO2]);    
fprintf('%-15s | %-16.4fs | %-16.4fs | %-16.4fs | %-10s\n', '计算耗时', Time_MFO, Time_IMFO, Time_MFO2, alg_names{idx_time});

fprintf(['\n', repmat('=',1,100), '\n']);
    %% 5. 绘图对比 [cite: 300, 313]
    % 收敛曲线图
    figure('Color', 'w', 'Name', [sc_names{sc}, '-收敛对比']);
    plot(Curve_MFO, 'k--', 'LineWidth', 1.2); hold on;
    plot(Curve_IMFO, 'b-.', 'LineWidth', 1.2);
    plot(Curve_MFO2, 'r-', 'LineWidth', 2);
    xlabel('迭代次数'); ylabel('适应度值');
    title([sc_names{sc}, ': 算法收敛性能对比']);
    legend('标准 MFO', '论文 IMFO', '强化 MFO2'); grid on;

    % 电压分布图 [cite: 225]
    figure('Color', 'w', 'Name', [sc_names{sc}, '-电压对比']);
    plot(Det_M.V_base, 'k:', 'LineWidth', 1.5); hold on;
    plot(Det_M.V_ctrl, 'b-o', 'MarkerSize', 4);
    plot(Det_I.V_ctrl, 'g-^', 'MarkerSize', 4);
    plot(Det_M2.V_ctrl, 'r-s', 'LineWidth', 1.5, 'MarkerSize', 5);
    yline(0.95, 'k--', '下限 0.95'); yline(1.05, 'k--', '上限 1.05');
    xlabel('节点编号'); ylabel('电压幅值 (pu)');
    title([sc_names{sc}, ': 不同算法优化后的电压分布']);
    legend('原始状态', 'MFO', 'IMFO', 'MFO2'); grid on; ylim([0.9 1.1]);
    % --- 图 3: 储能出力分布 (动态适配 ESS 数量) ---
    % 提取选址信息用于 X 轴
    locs_M2 = round(Pos_MFO2(1:ESS_num)); 
    [locs_sorted, sort_idx] = sort(locs_M2); % 按节点顺序排序以便观察
    P_ESS_sorted = Det_M2.P_ESS(sort_idx);   % 强化版 MFO2 的有功出力数据

    figure('Color', 'w', 'Name', [sc_names{sc}, '-储能出力']);
    b = bar(P_ESS_sorted, 'FaceColor', 'flat');
    % 根据出力正负上色：正电(放电)为红色，负电(充电)为蓝色
    for k = 1:length(P_ESS_sorted)
        if P_ESS_sorted(k) >= 0
            b.CData(k,:) = [0.8 0.2 0.2]; % 浅红
        else
            b.CData(k,:) = [0.2 0.2 0.8]; % 浅蓝
        end
    end
    
    set(gca, 'XTick', 1:ESS_num, 'XTickLabel', string(locs_sorted));
    xlabel('储能安装节点编号'); ylabel('有功出力 (kW)');
    title([sc_names{sc}, ': ', num2str(ESS_num), ' 台储能系统出力分布 (MFO2 方案)']);
    subtitle('正值代表向电网放电(欠压补偿)，负值代表吸收功率(过压抑制)');
    grid on;
end     