function [fitness, Details] = ESS_CostFunction_Control(x, nESS)
% ESS_COSTFUNCTION_CONTROL 包含电压控制策略的适应度函数
% 模拟两个场景:
% 1. 重载场景 (Heavy Load) -> 验证低电压治理 (放电/发无功)
% 2. 高光伏场景 (High PV) -> 验证高电压治理 (充电/吸无功)

    %% 1. 解析变量
    locs = round(x(1:nESS));
    locs(locs < 2) = 2; locs(locs > 33) = 33;
    S_rated_kVA = x(nESS+1:end); % 额定视在功率

    %% 2. 场景 A: 重载欠压 (Heavy Load)
    % 构造重载数据: 负荷放大 1.2 倍, 此时末端电压会跌破 0.93
    [NodeM_Heavy, BranchM, NodeN, LayerM, NU] = Get_Network_Data(1.2, 0); 
    
    % --- 运行控制仿真 ---
    [V_A_base, V_A_ctrl, P_ESS_A, Q_ESS_A] = Run_Control_Strategy(NodeM_Heavy, BranchM, NodeN, LayerM, NU, locs, S_rated_kVA);

    %% 3. 场景 B: 光伏过压 (High PV)
    % 构造倒送数据: 轻载 (0.4倍负荷) + 末端大光伏注入 (造成过压 > 1.07)
    [NodeM_HighPV, ~, ~, ~, ~] = Get_Network_Data(0.4, 1); 
    
    % --- 运行控制仿真 ---
    [V_B_base, V_B_ctrl, P_ESS_B, Q_ESS_B] = Run_Control_Strategy(NodeM_HighPV, BranchM, NodeN, LayerM, NU, locs, S_rated_kVA);

    %% 4. 计算适应度
    % 目标: 1. 消除电压越限 (惩罚项)  2. 投资成本 (额定容量)  3. 网损 (辅助)
    
    % 统计越限 (0.93 - 1.07)
    V_min_limit = 0.93; V_max_limit = 1.07;
    
    viol_A = sum(max(0, V_min_limit - V_A_ctrl)); % 场景A欠压惩罚
    viol_B = sum(max(0, V_B_ctrl - V_max_limit)); % 场景B过压惩罚
    
    % 成本: 额定容量之和
    Cost_Inv = sum(S_rated_kVA) / 10000; % 归一化
    
    % 总适应度
    fitness = (viol_A + viol_B) * 100 + Cost_Inv; % 权重: 电压优先

    %% 5. 打包详细数据 (供绘图用)
    if nargout > 1
        Details.Scenario1.V_base = V_A_base;
        Details.Scenario1.V_ctrl = V_A_ctrl;
        Details.Scenario1.P_ESS = P_ESS_A;
        Details.Scenario1.Q_ESS = Q_ESS_A;
        
        Details.Scenario2.V_base = V_B_base;
        Details.Scenario2.V_ctrl = V_B_ctrl;
        Details.Scenario2.P_ESS = P_ESS_B;
        Details.Scenario2.Q_ESS = Q_ESS_B;
    end
end

%% ========================================================================
%%  核心：电压控制策略仿真函数
%% ========================================================================
function [V_base, V_final, P_out, Q_out] = Run_Control_Strategy(NodeM, BranchM, NodeN, LayerM, NU, locs, S_rated)
    n = 33;
    nESS = length(locs);
    
    % 1. 计算基准电压 (无储能)
    V_base = Run_PowerFlow(NodeM, BranchM, NodeN, LayerM, NU);
    
    % 初始化储能出力
    P_out = zeros(1, nESS);
    Q_out = zeros(1, nESS);
    
    % 2. 迭代控制循环 (模拟反馈调节过程)
    % 实际上储能控制器是闭环的，这里用有限次迭代模拟逼近
    max_ctrl_iter = 5; 
    NodeM_curr = NodeM;
    
    for iter = 1:max_ctrl_iter
        % 获取当前电压
        V_curr = Run_PowerFlow(NodeM_curr, BranchM, NodeN, LayerM, NU);
        
        is_converged = true;
        
        % 遍历每个储能装置，应用控制逻辑
        for k = 1:nESS
            idx = locs(k);
            Um = V_curr(idx); % 测量点电压 (标幺值)
            S_max = S_rated(k) / 1000; % kVA -> MVA (标幺化前)
            
            % --- 控制参数 ---
            V_lower = 0.93; V_upper = 1.07;
            Kp = 10; Kq = 10; % 下垂系数 (增益)
            
            % 读取上一轮的出力 (累量调节)
            P_k = P_out(k) / 1000; % MW
            Q_k = Q_out(k) / 1000; % MVar
            
            dq = 0; dp = 0;
            
            % === 逻辑核心: 判断死区与动作 ===
            if Um < V_lower      % [欠压] -> 需要 注入Q(+), 放电P(+)
                err = V_lower - Um;
                dq = Kq * err;   % Volt-Var 响应
                dp = Kp * err;   % Volt-Watt 响应 (辅助)
                
            elseif Um > V_upper  % [过压] -> 需要 吸收Q(-), 充电P(-)
                err = Um - V_upper;
                dq = -Kq * err;  % Volt-Var 响应
                dp = -Kp * err;  % Volt-Watt 响应
                
            else                 % [死区内] -> 保持或缓慢恢复(此处简化为保持)
                dq = 0; dp = 0;
            end
            
            % === 优先级策略: 先无功, 后有功 ===
            
            % 1. 更新无功 Q
            Q_target = Q_k + dq;
            % 限制 Q 在容量范围内 [-S_max, S_max]
            Q_k = max(-S_max, min(S_max, Q_target));
            
            % 2. 计算剩余容量给有功 P
            S_remain = sqrt(max(0, S_max^2 - Q_k^2));
            
            % 3. 更新有功 P (辅助)
            P_target = P_k + dp;
            % 限制 P 在剩余容量范围内 [-S_remain, S_remain]
            P_k = max(-S_remain, min(S_remain, P_target));
            
            % 记录新的出力 (用于下一次潮流计算)
            P_out(k) = P_k * 1000; % kW
            Q_out(k) = Q_k * 1000; % kVar
            
            % 更新节点负荷 (注意: 注入P是减少负荷, 注入Q是减少感性负荷)
            % NodeM_curr(idx, 2) 是复功率负荷 P_load + jQ_load
            % 储能注入 S_ess = P_k + jQ_k
            % 新负荷 S_new = S_old - S_ess
            % 但我们要基于原始负荷修改，避免累积误差
            S_orig = NodeM(idx, 2); 
            NodeM_curr(idx, 2) = S_orig - (P_k + 1i*Q_k);
            
            if abs(dq) > 1e-4 || abs(dp) > 1e-4
                is_converged = false;
            end
        end
        
        if is_converged
            break; 
        end
    end
    
    V_final = Run_PowerFlow(NodeM_curr, BranchM, NodeN, LayerM, NU);
end

%% ========================================================================
%%  辅助函数: 生成场景数据 (Get_Network_Data)
%% ========================================================================
function [NodeM, BranchM, NodeN, LayerM, NU] = Get_Network_Data(LoadScale, InjectPV)
    % LoadScale: 负荷放大倍数 (1.2=重载, 0.4=轻载)
    % InjectPV: 是否注入大光伏 (1=是)
    
    i = sqrt(-1);
    % 标准 IEEE 33 数据
    NodeM = [
        1 0; 2 0.1+0.06i; 3 0.09+0.04i; 4 0.12+0.08i; 5 0.06+0.03i;
        6 0.06+0.02i; 7 0.2+0.1i; 8 0.2+0.1i; 9 0.06+0.02i; 10 0.06+0.02i;
        11 0.045+0.03i; 12 0.06+0.035i; 13 0.06+0.035i; 14 0.12+0.08i; 15 0.06+0.01i;
        16 0.06+0.02i; 17 0.06+0.02i; 18 0.09+0.04i; 19 0.09+0.04i; 20 0.09+0.04i;
        21 0.09+0.04i; 22 0.09+0.04i; 23 0.09+0.05i; 24 0.42+0.2i; 25 0.42+0.2i;
        26 0.06+0.025i; 27 0.06+0.025i; 28 0.06+0.02i; 29 0.12+0.07i; 30 0.2+0.6i;
        31 0.15+0.07i; 32 0.21+0.1i; 33 0.06+0.04i
    ];

    % 1. 应用负荷缩放
    NodeM(:,2) = NodeM(:,2) * LoadScale;
    
    % 2. 注入大光伏 (制造过压场景)
    if InjectPV > 0
        % 在末端 18号 和 33号 节点注入有功功率 (负荷变成负数)
        PV_Gen = 1.5; % 1.5 MW 光伏
        NodeM(18,2) = NodeM(18,2) - PV_Gen; 
        NodeM(33,2) = NodeM(33,2) - PV_Gen;
    end
    
    % 支路数据
    BranchM = [
        1 1 2 0.0922+i*0.047; 2 2 3 0.4930+i*0.2511; 3 3 4 0.3660+i*0.1864;
        4 4 5 0.3811+i*0.1941; 5 5 6 0.8190+i*0.7070; 6 6 7 0.1872+i*0.6188;
        7 7 8 0.7114+i*0.2351; 8 8 9 1.0300+i*0.7400; 9 9 10 1.0440+i*0.7400;
        10 10 11 0.1966+i*0.0650; 11 11 12 0.3744+i*0.1238; 12 12 13 1.4680+i*1.1550;
        13 13 14 0.5416+i*0.7129; 14 14 15 0.5910+i*0.5260; 15 15 16 0.7463+i*0.5450;
        16 16 17 1.2890+i*1.7210; 17 17 18 0.3720+i*0.5740; 18 2 19 0.1640+i*0.1565;
        19 19 20 1.5042+i*1.3554; 20 20 21 0.4095+i*0.4784; 21 21 22 0.7089+i*0.9373;
        22 3 23 0.4512+i*0.3083; 23 23 24 0.8980+i*0.7091; 24 24 25 0.8960+i*0.7011;
        25 6 26 0.2030+i*0.1034; 26 26 27 0.2842+i*0.1447; 27 27 28 1.0590+i*0.9337;
        28 28 29 0.8042+i*0.7006; 29 29 30 0.5075+i*0.2585; 30 30 31 0.9744+i*0.9630;
        31 31 32 0.3105+i*0.3619; 32 32 33 0.3410+i*0.5362;
    ];
    
    % 生成拓扑 (简化版，假设不切联络线或已切好)
    Sb=10; Vb=12.66; Zb=Vb^2/Sb;
    BranchM(:,4) = BranchM(:,4)/Zb; 
    NodeM(:,2) = NodeM(:,2)/Sb;
    
    b = size(BranchM,1); n = 33;
    NodeN = zeros(n);
    for k = 1:b
        NodeN(BranchM(k,2), BranchM(k,3)) = 1;
        NodeN(BranchM(k,3), BranchM(k,2)) = 1;
    end
    LayerM = [1]; NU = zeros(1,n); h = 1;
    while true
        curr = nonzeros(LayerM(:,h));
        if isempty(curr), break; end
        cnt = 1;
        for j = 1:length(curr)
            node = curr(j);
            childs = find(NodeN(node,:)==1);
            for c = childs
                if ~any(LayerM == c)
                    LayerM(cnt, h+1) = c;
                    NU(c) = node;
                    cnt = cnt + 1;
                end
            end
        end
        if cnt == 1, break; end
        h = h + 1;
    end
end

%% ========================================================================
%%  基础函数: 前推回代潮流计算
%% ========================================================================
function V_abs = Run_PowerFlow(NodeM, BranchM, ~, LayerM, NU)
    n = 33; V = ones(n,1); J = zeros(n,1);
    
    for iter = 1:10
        I_inj = conj(NodeM(:,2)./V);
        % 回代
        for L = size(LayerM,2):-1:2
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k);
                childs = find(NU==node);
                J_sum = 0; if ~isempty(childs), J_sum = sum(J(childs)); end
                J(node) = I_inj(node) + J_sum;
            end
        end
        % 前推
        V_prev = V;
        for L = 2:size(LayerM,2)
            nodes = nonzeros(LayerM(:,L));
            for k = 1:length(nodes)
                node = nodes(k);
                parent = NU(node);
                idx = find((BranchM(:,2)==parent & BranchM(:,3)==node) | ...
                           (BranchM(:,2)==node & BranchM(:,3)==parent), 1);
                V(node) = V(parent) - J(node)*BranchM(idx,4);
            end
        end
        if max(abs(V-V_prev)) < 1e-6, break; end
    end
    V_abs = abs(V);
end