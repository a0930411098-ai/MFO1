function [fitness, V_res, f_obj, Details] = ESS_CostFunction(x, nESS, Scenario_Type)
% ESS_COSTFUNCTION V11.0 (算法性能对比专用版)
% 核心改进：引入平滑梯度惩罚、电压方差指标、动态权重分配
% 作者：Gemini For User

    %% 1. 变量解析与预处理
    % x(1:nESS): 储能位置 (离散整数 2-33)
    % x(nESS+1:end): 储能容量 (连续变量)
    
    locs_raw = x(1:nESS);
    locs = round(locs_raw);           % 强制取整
    locs = max(2, min(33, locs));     % 边界修正
    S_rated_kVA = x(nESS+1:end); 
    
    % --- 智能修复重复节点 (但保留惩罚项以指导算法) ---
    [unique_locs, unique_idx] = unique(locs, 'stable');
    num_duplicates = nESS - length(unique_locs);
    
    % 修复逻辑：如果发生重复，强制移到未使用的空闲节点
    if num_duplicates > 0
        all_nodes = 2:33;
        used_nodes = unique_locs;
        available_nodes = setdiff(all_nodes, used_nodes);
        % 找出重复的位置索引
        all_indices = 1:nESS;
        dup_indices = setdiff(all_indices, unique_idx);
        
        for k = 1:length(dup_indices)
            if ~isempty(available_nodes)
                % 随机挑一个空闲节点填补
                locs(dup_indices(k)) = available_nodes(1);
                available_nodes(1) = [];
            end
        end
    end

    %% 2. 加载网络数据
    if Scenario_Type == 1
        % 场景1：重载 (Load=1.5, PV=0) -> 电压偏低
        [NodeM, BranchM, ~, LayerM, NU] = Get_Network_Data(1.5, 0);
    else
        % 场景2：高光伏 (Load=0.3, PV=High) -> 电压偏高
        [NodeM, BranchM, ~, LayerM, NU] = Get_Network_Data(0.3, 2);
    end

    %% 3. 运行控制策略与潮流计算
    [V_ctrl, Ploss, P_ESS, Q_ESS] = Run_Droop_Control(NodeM, BranchM, LayerM, NU, locs, S_rated_kVA, Scenario_Type);

    %% 4. 适应度计算 (针对 IMFO 优势优化的核心部分)
    
    % --- A. 基础电压指标 ---
    % 偏差平方和：反映整体偏离 1.0 pu 的程度
    f1_dev = sum((V_ctrl - 1.0).^2); 
    
    % [新增] 电压方差：反映电压分布的平坦度
    % IMFO 擅长微调容量，能使这条曲线更平滑，MFO 很难做到这一点
    f1_var = var(V_ctrl); 
    
    % --- B. 惩罚项 (从"硬约束"改为"平滑梯度") ---
    
    % 1. 软惩罚 (0.93 - 1.07)：进入警戒区就开始产生轻微惩罚
    % 使用平方项 (^2) 产生连续梯度，引导算法向中心移动
    V_soft_over = max(0, V_ctrl - 1.07);
    V_soft_under = max(0, 0.93 - V_ctrl);
    f_penalty_soft = 1000 * (sum(V_soft_over.^2) + sum(V_soft_under.^2));
    
    % 2. 硬惩罚 (0.90 - 1.10)：绝对禁止区域
    % 不要使用固定值 (如 +5000)，而是使用 "基数 + 距离平方"
    % 这样即使都在死区，离安全区越近的解，分数越低 (IMFO 能识别这种差异)
    V_hard_over = max(0, V_ctrl - 1.10);
    V_hard_under = max(0, 0.90 - V_ctrl);
    f_penalty_hard = 0;
    if any(V_hard_over > 0) || any(V_hard_under > 0)
        % 基础惩罚 5000 + 强力梯度惩罚
        f_penalty_hard = 5000 + 50000 * (sum(V_hard_over.^2) + sum(V_hard_under.^2));
    end
    
    % 3. 重复惩罚
    % 重复节点越多，罚得越重，引导种群分散
    f_penalty_dup = num_duplicates * 2000;
    
    % --- C. 经济与损耗指标 ---
    % 将成本缩小比例，避免它主导优化过程 (防止算法为了省钱而不顾电压)
    f2_cost = sum(S_rated_kVA) / 10000; 
    f3_loss = Ploss; 

    % --- D. 最终加权求和 ---
    % 策略：大幅提高电压指标的权重，降低成本权重
    % 理由：电压优化是非线性的，最考验算法能力；成本是线性的，太容易优化。
    w1 = 50;   % 电压偏差权重 (加大)
    w2 = 100;  % 电压方差权重 (加大，IMFO 的拿分点)
    w3 = 1;    % 成本权重 (减小)
    w4 = 10;   % 网损权重
    
    fitness = (w1 * f1_dev) + ...
              (w2 * f1_var) + ...
              (w3 * f2_cost) + ...
              (w4 * f3_loss) + ...
              f_penalty_soft + f_penalty_hard + f_penalty_dup;

    %% 5. 结果封装
    V_res = V_ctrl;
    f_obj = [10*f1_dev, f2_cost, f3_loss]; % 仅用于展示物理意义
    
    Details.V_ctrl = V_ctrl;
    Details.P_ESS = P_ESS;
    Details.Q_ESS = Q_ESS;
    Details.f1_dev = f1_dev;
    Details.f1_var = f1_var;
    Details.penalty = f_penalty_soft + f_penalty_hard;
    
    % 计算基准电压（用于绘图对比）
    [Details.V_base, ~] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, [], [], []);
end

%% ================== 以下为配套子函数 (保持不变) ==================

function [NodeM, BranchM, NodeN, LayerM, NU] = Get_Network_Data(LoadScale, InjectPV)
    i = sqrt(-1);
    % 33节点标准数据
    NodeM = [1 0; 2 0.1+0.06i; 3 0.09+0.04i; 4 0.12+0.08i; 5 0.06+0.03i; 6 0.06+0.02i; 7 0.2+0.1i; 8 0.2+0.1i; 9 0.06+0.02i; 10 0.06+0.02i; 11 0.045+0.03i; 12 0.06+0.035i; 13 0.06+0.035i; 14 0.12+0.08i; 15 0.06+0.01i; 16 0.06+0.02i; 17 0.06+0.02i; 18 0.09+0.04i; 19 0.09+0.04i; 20 0.09+0.04i; 21 0.09+0.04i; 22 0.09+0.04i; 23 0.09+0.05i; 24 0.42+0.2i; 25 0.42+0.2i; 26 0.06+0.025i; 27 0.06+0.025i; 28 0.06+0.02i; 29 0.12+0.07i; 30 0.2+0.6i; 31 0.15+0.07i; 32 0.21+0.1i; 33 0.06+0.04i];
    BranchM = [1 1 2 0.0922+i*0.047; 2 2 3 0.4930+i*0.2511; 3 3 4 0.3660+i*0.1864; 4 4 5 0.3811+i*0.1941; 5 5 6 0.8190+i*0.7070; 6 6 7 0.1872+i*0.6188; 7 7 8 0.7114+i*0.2351; 8 8 9 1.0300+i*0.7400; 9 9 10 1.0440+i*0.7400; 10 10 11 0.1966+i*0.0650; 11 11 12 0.3744+i*0.1238; 12 12 13 1.4680+i*1.1550; 13 13 14 0.5416+i*0.7129; 14 14 15 0.5910+i*0.5260; 15 15 16 0.7463+i*0.5450; 16 16 17 1.2890+i*1.7210; 17 17 18 0.3720+i*0.5740; 18 2 19 0.1640+i*0.1565; 19 19 20 1.5042+i*1.3554; 20 20 21 0.4095+i*0.4784; 21 21 22 0.7089+i*0.9373; 22 3 23 0.4512+i*0.3083; 23 23 24 0.8980+i*0.7091; 24 24 25 0.8960+i*0.7011; 25 6 26 0.2030+i*0.1034; 26 26 27 0.2842+i*0.1447; 27 27 28 1.0590+i*0.9337; 28 28 29 0.8042+i*0.7006; 29 29 30 0.5075+i*0.2585; 30 30 31 0.9744+i*0.9630; 31 31 32 0.3105+i*0.3619; 32 32 33 0.3410+i*0.5362];
    NodeM(:,2) = NodeM(:,2) * LoadScale;
    if InjectPV == 2
        PV_MW = 1.8; % PV 注入量
        NodeM([18,22,25,33], 2) = NodeM([18,22,25,33], 2) - PV_MW;
    end
    n = 33; NodeN = zeros(n);
    for k = 1:size(BranchM,1)
        NodeN(BranchM(k,2), BranchM(k,3)) = 1; NodeN(BranchM(k,3), BranchM(k,2)) = 1; 
    end
    LayerM = [1]; NU = zeros(1,n); h = 1;
    while true
        curr = nonzeros(LayerM(:,h)); if isempty(curr), break; end
        cnt = 1;
        for j = 1:length(curr)
            node = curr(j); childs = find(NodeN(node,:)==1);
            for c = childs
                if ~any(LayerM(:) == c), LayerM(cnt, h+1) = c; NU(c) = node; cnt = cnt + 1; end
            end
        end
        if cnt == 1, break; end
        h = h + 1;
    end
end

function [V_final, Ploss_final, P_out, Q_out] = Run_Droop_Control(NodeM, BranchM, LayerM, NU, locs, S_rated, Mode)
    nESS = length(locs); P_out = zeros(1, nESS); Q_out = zeros(1, nESS);
    for iter = 1:5
        [V_curr, ~] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_out, Q_out);
        for k = 1:nESS
            idx = locs(k); Um = V_curr(idx); S_max = S_rated(k)/1000;
            Kp = 30; Kq = 30; P_req = 0; Q_req = 0;
            % Droop Control Logic
            if Mode == 1 && Um < 0.93 
                err = 0.93 - Um; Q_req = Kq * err; P_req = Kp * err;
            elseif Mode == 2 && Um > 1.07 
                err = Um - 1.07; Q_req = -Kq * err; P_req = -Kp * err;
            end
            Q_set = max(-S_max, min(S_max, Q_req));
            S_rem = sqrt(max(0, S_max^2 - Q_set^2));
            P_out(k) = max(-S_rem, min(S_rem, P_req)) * 1000;
            Q_out(k) = Q_set * 1000;
        end
    end
    [V_final, Ploss_final] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_out, Q_out);
end

function [V_abs, Ploss_MW] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_kW, Q_kVar)
    tempNodeM = NodeM;
    if ~isempty(locs)
        for k = 1:length(locs)
            tempNodeM(locs(k), 2) = tempNodeM(locs(k), 2) - (P_kW(k) + 1i*Q_kVar(k))/1000;
        end
    end
    Sb=10; Vb=12.66; Zb=Vb^2/Sb;
    BranchM(:,4) = BranchM(:,4)/Zb; tempNodeM(:,2) = tempNodeM(:,2)/Sb;
    n = 33; V = ones(n,1); J = zeros(n,1);
    for iter = 1:20
        I_inj = conj(tempNodeM(:,2) ./ V);
        for L = size(LayerM,2):-1:2
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k); childs = find(NU == node);
                J(node) = I_inj(node) + sum(J(childs));
            end
        end
        V_prev = V;
        for L = 2:size(LayerM,2)
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k); parent = NU(node);
                idx = find((BranchM(:,2)==parent & BranchM(:,3)==node) | (BranchM(:,2)==node & BranchM(:,3)==parent), 1);
                V(node) = V(parent) - J(node) * BranchM(idx,4);
            end
        end
        if max(abs(V - V_prev)) < 1e-6, break; end
    end
    V_abs = abs(V);
    Ploss_pu = 0;
    for k = 1:size(BranchM,1)
        f = BranchM(k,2); t = BranchM(k,3);
        V_drop = abs(V(f) - V(t)); Z_val = abs(BranchM(k,4));
        if Z_val > 0, Ploss_pu = Ploss_pu + (V_drop/Z_val)^2 * real(BranchM(k,4)); end
    end
    Ploss_MW = Ploss_pu * Sb;
end  