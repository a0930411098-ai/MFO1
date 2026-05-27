function [Best_flame_score, Best_flame_pos, Convergence_curve] = IMFO(N, Max_iteration, lb, ub, dim, fobj)
    
    disp('IMFO _性能强化版（Cauchy-Lens-Cosine）启动...');
    
    %% 1. Circle 混沌映射种群初始化
    Moth_pos = zeros(N, dim);
    for i = 1:N
        for j = 1:dim
            res = rand; 
            res = mod(res + 0.2 - (0.5 / (2 * pi)) * sin(2 * pi * res), 1);
            Moth_pos(i, j) = lb(j) + res * (ub(j) - lb(j));
        end
    end
    
    Convergence_curve = zeros(1, Max_iteration);
    Moth_fitness = zeros(1, N);
    
    Iteration = 1;
    while Iteration <= Max_iteration
        % 火焰数量自适应递减
        Flame_no = round(N - Iteration * ((N - 1) / Max_iteration));
        
        % 边界检查与适应度计算
        for i = 1:N
            Moth_pos(i, :) = max(Moth_pos(i, :), lb);
            Moth_pos(i, :) = min(Moth_pos(i, :), ub);
            [fitness_val, ~, ~] = fobj(Moth_pos(i, :));
            Moth_fitness(i) = fitness_val;
        end
        
        % 排序与火焰更新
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

        %% 2. 策略改进 A: 非线性余弦惯性权重
        % 替代原有的线性 alpha，提供更好的全局-局部平衡
        alpha = 0.5 + 0.5 * cos(pi * Iteration / Max_iteration); 
        
        % 体力消耗参数 E_prime 逻辑保持
        gamma = 0.5; delta = 0.5;
        xi = 1 - (Iteration / Max_iteration);
        
        for i = 1:N
            for j = 1:dim
                E = rand;
                E_prime = 2 * E * (1 - xi * tanh(gamma * Iteration + delta * Moth_pos(i, j)));
                
                if i <= Flame_no
                    target_flame = best_flames(i, j);
                else
                    target_flame = best_flames(Flame_no, j);
                end
                
                distance_to_flame = abs(target_flame - Moth_pos(i, j));
                t = ((-1 + Iteration * (-1 / Max_iteration)) - 1) * rand + 1;
                
                if E > E_prime
                    % 螺旋飞行更新
                    Moth_pos(i, j) = alpha * distance_to_flame * exp(t) * cos(t * 2 * pi) + target_flame;
                else
                    %% 策略改进 B: 引入柯西变异 (Cauchy Mutation)
                    % 相比原有的 rand 扰动，柯西变异具有更大的跳出局部最优概率
                    cauchy_step = tan(pi * (rand - 0.5));
                    Moth_pos(i, j) = target_flame + cauchy_step * distance_to_flame * alpha;
                end
            end
            
            %% 策略改进 C: 针对储能选点(离散变量)的差分变异
            % 解决 round 函数导致的梯度消失问题，随机改变 10% 个体的选点位置
            if rand < 0.1
                nESS = dim / 2; % 假设 x 前半部分为位置
                Moth_pos(i, 1:nESS) = Moth_pos(i, 1:nESS) + sign(randn(1, nESS));
            end
        end

        %% 3. 策略改进 D: 动态透镜反向学习 (Probabilistic OLBL)
        % 仅以 20% 的概率执行，并采用随迭代增加的 K 值，提高后期收敛精度
        if rand < 0.2
            K_lens = 10 + (Iteration/Max_iteration) * 90; 
            X_best_reverse = (lb + ub)/2 + (lb + ub - 2 * Best_flame_pos) / (2 * K_lens);
            
            % 边界检查
            X_best_reverse = max(X_best_reverse, lb);
            X_best_reverse = min(X_best_reverse, ub);
            
            [fit_rev, ~, ~] = fobj(X_best_reverse);
            if fit_rev < Best_flame_score
                Best_flame_score = fit_rev;
                Best_flame_pos = X_best_reverse;
                best_flames(1, :) = X_best_reverse;
                best_flame_fitness(1) = fit_rev;
            end
        end

        Convergence_curve(Iteration) = Best_flame_score;
        if mod(Iteration, 10) == 0 || Iteration == 1
            disp(['Iter: ' num2str(Iteration, '%03d') ' | Fitness: ' num2str(Best_flame_score, '%.4f')]);
        end
        Iteration = Iteration + 1;
    end
end