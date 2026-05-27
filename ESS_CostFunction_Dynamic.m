function [fitness, V_res, f_obj, Details] = ESS_CostFunction_Dynamic(x, nESS)
% ESS_COSTFUNCTION (修复字段缺失版)
% 
% 核心修正:
%   在输出的 Details 结构体中明确加入了 .f1, .f2, .f3 字段
%   以配合主程序的读取需求。

    %% 1. 解析优化变量
    locs = round(x(1:nESS));
    locs(locs < 2) = 2; locs(locs > 33) = 33;
    S_rated_kVA = x(nESS+1:end); 

    %% 2. 互斥约束
    penalty_duplicate = 0;
    if length(unique(locs)) ~= nESS
        penalty_duplicate = 1e6; 
    end

    %% 3. 设定权重
    alpha = 0.5; beta = 0.3; chi = 0.2;

    %% 4. --- 场景 A: 重载欠压 ---
    [NodeM_A, BranchM, NodeN, LayerM, NU] = Get_Network_Data(1.2, 0);
    V_A_base = Run_PF_Simple(NodeM_A, BranchM, LayerM, NU, [], [], []);
    
    [V_A_ctrl, Ploss_A, P_A, Q_A] = Run_Droop_Control(NodeM_A, BranchM, LayerM, NU, locs, S_rated_kVA);
    
    % 计算场景 A 指标
    dev_low_A = max(0, 0.93 - V_A_ctrl);
    dev_high_A = max(0, V_A_ctrl - 1.07);
    f1_A = sum(dev_low_A) + sum(dev_high_A);
    f2_A = sum(S_rated_kVA) / 6000; 
    f3_A = Ploss_A;
    
    Obj_A = alpha * f1_A + beta * f2_A + chi * f3_A;

    %% 5. --- 场景 B: 光伏过压 ---
    [NodeM_B, ~, ~, ~, ~] = Get_Network_Data(0.4, 1);
    V_B_base = Run_PF_Simple(NodeM_B, BranchM, LayerM, NU, [], [], []);
    
    [V_B_ctrl, Ploss_B, P_B, Q_B] = Run_Droop_Control(NodeM_B, BranchM, LayerM, NU, locs, S_rated_kVA);
    
    % 计算场景 B 指标
    dev_low_B = max(0, 0.93 - V_B_ctrl);
    dev_high_B = max(0, V_B_ctrl - 1.07);
    f1_B = sum(dev_low_B) + sum(dev_high_B);
    f2_B = sum(S_rated_kVA) / 6000;
    f3_B = Ploss_B;
    
    Obj_B = alpha * f1_B + beta * f2_B + chi * f3_B;

    %% 6. 总适应度
    fitness = (Obj_A + Obj_B) / 2;
    
    V_all = [V_A_ctrl; V_B_ctrl];
    penalty_violation = 0;
    if max(V_all) > 1.15 || min(V_all) < 0.85
        penalty_violation = 10000;
    end
    
    fitness = fitness + penalty_duplicate + penalty_violation;
    
    %% 7. 输出整理
    V_res = V_A_ctrl; 
    f_obj = [(f1_A+f1_B)/2, (f2_A+f2_B)/2, (f3_A+f3_B)/2];
    
    % --- 【关键修复】确保所有字段都被赋值 ---
    if nargout > 3
        % 场景A详情
        Details.Scenario1.V_base = V_A_base;
        Details.Scenario1.V_ctrl = V_A_ctrl;
        Details.Scenario1.P_ESS  = P_A;
        Details.Scenario1.Q_ESS  = Q_A;
        Details.Scenario1.f1     = f1_A; % 必须包含此字段
        Details.Scenario1.f2     = f2_A;
        Details.Scenario1.f3     = f3_A;
        
        % 场景B详情
        Details.Scenario2.V_base = V_B_base;
        Details.Scenario2.V_ctrl = V_B_ctrl;
        Details.Scenario2.P_ESS  = P_B;
        Details.Scenario2.Q_ESS  = Q_B;
        Details.Scenario2.f1     = f1_B; % 必须包含此字段
        Details.Scenario2.f2     = f2_B;
        Details.Scenario2.f3     = f3_B;
    end

end

%% ========================================================================
%%  子函数集 (保持不变)
%% ========================================================================
function [V_final, Ploss_final, P_out, Q_out] = Run_Droop_Control(NodeM, BranchM, LayerM, NU, locs, S_rated)
    nESS = length(locs);
    P_out = zeros(1, nESS);
    Q_out = zeros(1, nESS);
    for iter = 1:5
        [V_curr, ~] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_out, Q_out);
        is_converged = true;
        for k = 1:nESS
            idx = locs(k);
            Um = V_curr(idx);
            S_max = S_rated(k)/1000; 
            Kp = 30; Kq = 30; 
            P_req = 0; Q_req = 0;
            if Um < 0.93      
                err = 0.93 - Um;
                Q_req = Kq * err; P_req = Kp * err;
            elseif Um > 1.07 
                err = Um - 1.07;
                Q_req = -Kq * err; P_req = -Kp * err;
            end
            Q_set = max(-S_max, min(S_max, Q_req));
            S_rem = sqrt(max(0, S_max^2 - Q_set^2));
            P_set = max(-S_rem, min(S_rem, P_req));
            if abs(P_set*1000 - P_out(k)) > 1 || abs(Q_set*1000 - Q_out(k)) > 1
                is_converged = false;
            end
            P_out(k) = P_set * 1000; Q_out(k) = Q_set * 1000;
        end
        if is_converged, break; end
    end
    [V_final, Ploss_final] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_out, Q_out);
end

function [V_abs, Ploss_MW] = Run_PF_Simple(NodeM, BranchM, LayerM, NU, locs, P_kW, Q_kVar)
    if ~isempty(locs)
        for k = 1:length(locs)
            idx = locs(k);
            S_inj_MW = (P_kW(k) + 1i * Q_kVar(k)) / 1000;
            NodeM(idx, 2) = NodeM(idx, 2) - S_inj_MW;
        end
    end
    Sb=10; Vb=12.66; Zb=Vb^2/Sb;
    BranchM(:,4) = BranchM(:,4)/Zb; NodeM(:,2) = NodeM(:,2)/Sb;
    n = 33; V = ones(n,1); J = zeros(n,1);
    for iter = 1:20
        I_inj = conj(NodeM(:,2) ./ V);
        for L = size(LayerM,2):-1:2
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k);
                childs = find(NU == node);
                J_sum = 0; if ~isempty(childs), J_sum = sum(J(childs)); end
                J(node) = I_inj(node) + J_sum;
            end
        end
        V_prev = V;
        for L = 2:size(LayerM,2)
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k);
                parent = NU(node);
                idx = find((BranchM(:,2)==parent & BranchM(:,3)==node) | ...
                           (BranchM(:,2)==node & BranchM(:,3)==parent), 1);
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

function [NodeM, BranchM, NodeN, LayerM, NU] = Get_Network_Data(LoadScale, InjectPV)
    i = sqrt(-1);
    NodeM = [1 0; 2 0.1+0.06i; 3 0.09+0.04i; 4 0.12+0.08i; 5 0.06+0.03i; 6 0.06+0.02i; 7 0.2+0.1i; 8 0.2+0.1i; 9 0.06+0.02i; 10 0.06+0.02i; 11 0.045+0.03i; 12 0.06+0.035i; 13 0.06+0.035i; 14 0.12+0.08i; 15 0.06+0.01i; 16 0.06+0.02i; 17 0.06+0.02i; 18 0.09+0.04i; 19 0.09+0.04i; 20 0.09+0.04i; 21 0.09+0.04i; 22 0.09+0.04i; 23 0.09+0.05i; 24 0.42+0.2i; 25 0.42+0.2i; 26 0.06+0.025i; 27 0.06+0.025i; 28 0.06+0.02i; 29 0.12+0.07i; 30 0.2+0.6i; 31 0.15+0.07i; 32 0.21+0.1i; 33 0.06+0.04i];
    BranchM = [1 1 2 0.0922+i*0.047; 2 2 3 0.4930+i*0.2511; 3 3 4 0.3660+i*0.1864; 4 4 5 0.3811+i*0.1941; 5 5 6 0.8190+i*0.7070; 6 6 7 0.1872+i*0.6188; 7 7 8 0.7114+i*0.2351; 8 8 9 1.0300+i*0.7400; 9 9 10 1.0440+i*0.7400; 10 10 11 0.1966+i*0.0650; 11 11 12 0.3744+i*0.1238; 12 12 13 1.4680+i*1.1550; 13 13 14 0.5416+i*0.7129; 14 14 15 0.5910+i*0.5260; 15 15 16 0.7463+i*0.5450; 16 16 17 1.2890+i*1.7210; 17 17 18 0.3720+i*0.5740; 18 2 19 0.1640+i*0.1565; 19 19 20 1.5042+i*1.3554; 20 20 21 0.4095+i*0.4784; 21 21 22 0.7089+i*0.9373; 22 3 23 0.4512+i*0.3083; 23 23 24 0.8980+i*0.7091; 24 24 25 0.8960+i*0.7011; 25 6 26 0.2030+i*0.1034; 26 26 27 0.2842+i*0.1447; 27 27 28 1.0590+i*0.9337; 28 28 29 0.8042+i*0.7006; 29 29 30 0.5075+i*0.2585; 30 30 31 0.9744+i*0.9630; 31 31 32 0.3105+i*0.3619; 32 32 33 0.3410+i*0.5362];
    NodeM(:,2) = NodeM(:,2) * LoadScale;
    if InjectPV > 0
        PV_MW = 1.5; 
        NodeM(18,2) = NodeM(18,2) - PV_MW;
        NodeM(33,2) = NodeM(33,2) - PV_MW;
    end
    b = size(BranchM,1); n = 33; NodeN = zeros(n);
    for k = 1:b, NodeN(BranchM(k,2), BranchM(k,3)) = 1; NodeN(BranchM(k,3), BranchM(k,2)) = 1; end
    LayerM = [1]; NU = zeros(1,n); h = 1;
    while true
        curr = nonzeros(LayerM(:,h)); if isempty(curr), break; end
        cnt = 1;
        for j = 1:length(curr)
            node = curr(j); childs = find(NodeN(node,:)==1);
            for c = childs
                if ~any(LayerM == c), LayerM(cnt, h+1) = c; NU(c) = node; cnt = cnt + 1; end
            end
        end
        if cnt == 1, break; end
        h = h + 1;
    end
end