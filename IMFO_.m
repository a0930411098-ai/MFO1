function [Best_flame_score, Best_flame_pos, Convergence_curve] = IMFO(N, Max_iteration, lb, ub, dim, fobj)
    
    disp('IMFO _算法修正版启动...');
    
    %% 1. Circle 混沌映射种群初始化 [cite: 160]
    Moth_pos = zeros(N, dim);
    for i = 1:N
        for j = 1:dim
            % 混沌序列初始化，增加多样性 [cite: 162]
            res = rand; 
            res = mod(res + 0.2 - (0.5 / (2 * pi)) * sin(2 * pi * res), 1);
            Moth_pos(i, j) = lb(j) + res * (ub(j) - lb(j));
        end
    end
    
    Convergence_curve = zeros(1, Max_iteration);
    Moth_fitness = zeros(1, N);
    
    Iteration = 1;
    while Iteration <= Max_iteration
        % 火焰数量自适应递减 [cite: 155]
        Flame_no = round(N - Iteration * ((N - 1) / Max_iteration));
        
        % 边界检查与适应度计算
        for i = 1:N
            % 严格边界处理
            Moth_pos(i, :) = max(Moth_pos(i, :), lb);
            Moth_pos(i, :) = min(Moth_pos(i, :), ub);
            
            [fitness_val, ~, ~] = fobj(Moth_pos(i, :));
            Moth_fitness(i) = fitness_val;
        end
        
        % 排序与火焰更新 (保持 MFO 的核心择优机制) 
        if Iteration == 1
            [fitness_sorted, I] = sort(Moth_fitness);
            best_flames = Moth_pos(I, :);
            best_flame_fitness = fitness_sorted;
        else
            double_population = [previous_population; best_flames];
            double_fitness = [previous_fitness, best_flame_fitness];
            [double_fitness_sorted, I] = sort(double_fitness);
            best_flames = double_population(I(1:N), :);
            best_flame_fitness = double_fitness_sorted(1:N);
        end
        
        Best_flame_score = best_flame_fitness(1);
        Best_flame_pos = best_flames(1, :);
        previous_population = Moth_pos;
        previous_fitness = Moth_fitness;

        %% 2. 动态非线性搜索策略 [cite: 163]
        % 自适应因子 alpha 随迭代线性减小，控制收敛步长 [cite: 164, 165]
        alpha = 1.0 - (Iteration / Max_iteration); 
        
        % 体力消耗参数 E_prime (式25) [cite: 173]
        gamma = 0.5; delta = 0.5;
        xi = 1 - (Iteration / Max_iteration);
        
        for i = 1:N
            for j = 1:dim
                E = rand;
                % 模拟体力消耗过程 [cite: 173]
                E_prime = 2 * E * (1 - xi * tanh(gamma * Iteration + delta * Moth_pos(i, j)));
                
                % 确定当前飞蛾对应的火焰 [cite: 154]
                if i <= Flame_no
                    target_flame = best_flames(i, j);
                else
                    target_flame = best_flames(Flame_no, j);
                end
                
                % 计算距离与螺旋系数 [cite: 151, 152]
                distance_to_flame = abs(target_flame - Moth_pos(i, j));
                t = ((-1 + Iteration * (-1 / Max_iteration)) - 1) * rand + 1;
                
                % 选择更新机制 (式26) 
                if E > E_prime
                    % 螺旋飞行更新：引入 alpha 增强后期收敛精度
                    Moth_pos(i, j) = alpha * distance_to_flame * exp(t) * cos(t * 2 * pi) + target_flame;
                else
                    % 逃离机制：在火焰附近进行小范围随机扰动
                     Moth_pos(i, j) = target_flame + (2 * rand - 1) * distance_to_flame * alpha;
                    % Moth_pos(i, j) = target_flame * (2 * rand - 1);
                end
            end
        end

        %% 3. 透镜反向学习策略 (仅针对当前最优个体，防止破坏种群) [cite: 188]
        % 修正点：原策略可能由于在大范围内生成差解并强制替换导致死锁
        % 我们仅对当前最优解进行“透镜成像”，若产生更优解则替换
        K_lens = 100; % 增加透镜缩放因子，使反向解更聚焦 [cite: 190, 193]
        X_best_reverse = (lb + ub)/2 + (lb + ub - 2 * Best_flame_pos) / (2 * K_lens);
        
        % 边界检查
        X_best_reverse = max(X_best_reverse, lb);
        X_best_reverse = min(X_best_reverse, ub);
        
        [fit_rev, ~, ~] = fobj(X_best_reverse);
        if fit_rev < Best_flame_score
            Best_flame_score = fit_rev;
            Best_flame_pos = X_best_reverse;
            % 同步更新火焰种群中的第一名
            best_flames(1, :) = X_best_reverse;
            best_flame_fitness(1) = fit_rev;
        end

        Convergence_curve(Iteration) = Best_flame_score;
        if mod(Iteration, 10) == 0 || Iteration == 1
            disp(['Iter: ' num2str(Iteration, '%03d') ' | Fitness: ' num2str(Best_flame_score, '%.4f')]);
        end
        Iteration = Iteration + 1;
    end
end