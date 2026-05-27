clear all; clc; close all;

%% 1. 参数设置
ESS_num = 4; SearchAgents_no = 30; Max_iteration = 200;
ESS_Max_S = 1500;
lb = [2*ones(1,ESS_num), 100*ones(1,ESS_num)]; 
ub = [33*ones(1,ESS_num), ESS_Max_S*ones(1,ESS_num)]; 
dim = ESS_num * 2;

%% 2. 场景 A 优化
disp('>>> [1/2] 正在运行任务 A: 重载欠压场景...');
fobj_A = @(x) ESS_CostFunction(x, ESS_num, 1);
[Best_score_A, Best_pos_A, curve_A] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj_A);
[~, ~, ~, Details_A] = ESS_CostFunction(Best_pos_A, ESS_num, 1);

%% 3. 场景 B 优化
disp('>>> [2/2] 正在运行任务 B: 光伏过压场景...');
fobj_B = @(x) ESS_CostFunction(x, ESS_num, 2);
[Best_score_B, Best_pos_B, curve_B] = IMFO(SearchAgents_no, Max_iteration, lb, ub, dim, fobj_B);
[~, ~, ~, Details_B] = ESS_CostFunction(Best_pos_B, ESS_num, 2);

%% 4. 结果展示
disp(' ');
disp('=============== 任务 A (重载) ===============');
disp(['最优适应度: ' num2str(Best_score_A)]);
disp(['  电压偏差平方和: ' num2str(Details_A.f1_dev)]);
disp(['  电压方差:      ' num2str(Details_A.f1_var)]);
disp(['  网损 (MW):     ' num2str(Details_A.f3_loss)]);
disp('推荐节点与容量:');
locs_A = round(Best_pos_A(1:ESS_num)); caps_A = Best_pos_A(ESS_num+1:end);
for i=1:ESS_num, fprintf('  ESS#%d: 节点%d, %.1fkVA\n', i, locs_A(i), caps_A(i)); end

disp(' ');
disp('=============== 任务 B (过压) ===============');
disp(['最优适应度: ' num2str(Best_score_B)]);
disp(['  电压偏差平方和: ' num2str(Details_B.f1_dev)]);
disp(['  电压方差:      ' num2str(Details_B.f1_var)]);
disp(['  网损 (MW):     ' num2str(Details_B.f3_loss)]);
disp('推荐节点与容量:');
locs_B = round(Best_pos_B(1:ESS_num)); caps_B = Best_pos_B(ESS_num+1:end);
for i=1:ESS_num, fprintf('  ESS#%d: 节点%d, %.1fkVA\n', i, locs_B(i), caps_B(i)); end

%% 5. 绘图部分
% --- 新增：算法迭代收敛曲线 ---
figure('Color','w','Name','算法收敛特性');
plot(curve_A, 'r-', 'LineWidth', 1.5); hold on;
plot(curve_B, 'b--', 'LineWidth', 1.5);
xlabel('迭代次数'); ylabel('适应度值');
title('IMFO 算法收敛过程对比');
legend('场景 A (重载欠压)', '场景 B (光伏过压)');
grid on;

% --- 电压对比图 ---
figure('Color','w','Name','电压治理效果对比');
subplot(2,1,1);
plot(Details_A.V_base,'--bo','LineWidth',1); hold on; plot(Details_A.V_ctrl,'-r*','LineWidth',1.5);
yline(0.93,'k--','下限'); grid on; title('场景 A (重载欠压)'); ylabel('p.u.');
legend('治理前','治理后');
subplot(2,1,2);
plot(Details_B.V_base,'--bo','LineWidth',1); hold on; plot(Details_B.V_ctrl,'-r*','LineWidth',1.5);
yline(1.07,'k--','上限'); grid on; title('场景 B (光伏过压)'); ylabel('p.u.');
legend('治理前','治理后');

% --- 出力对比图 (动态适配节点编号) ---
figure('Color','w','Name','储能出力 P-Q');
subplot(2,1,1); 
bar(1:ESS_num, [Details_A.P_ESS; Details_A.Q_ESS]'); 
set(gca, 'XTickLabel', string(locs_A)); % 横坐标显示安装节点
title('场景 A 出力 (正值注入)'); xlabel('安装节点'); legend('P (kW)','Q (kVar)'); grid on;

subplot(2,1,2); 
bar(1:ESS_num, [Details_B.P_ESS; Details_B.Q_ESS]'); 
set(gca, 'XTickLabel', string(locs_B)); % 横坐标显示安装节点
title('场景 B 出力 (负值吸收)'); xlabel('安装节点'); legend('P (kW)','Q (kVar)'); grid on;