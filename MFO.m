function [Best_flame_score, Best_flame_pos, Convergence_curve] = MFO(N, Max_iteration, lb, ub, dim, fobj)
    
    disp('MFO 算法启动...');
       Moth_pos = initialization(N, dim, ub, lb);
    Convergence_curve = zeros(1, Max_iteration);
    Iteration = 1;
    
    while Iteration < Max_iteration + 1
        Flame_no = round(N - Iteration * ((N - 1) / Max_iteration));
        
        for i = 1:size(Moth_pos, 1)
            Flag4ub = Moth_pos(i, :) > ub;
            Flag4lb = Moth_pos(i, :) < lb;
            Moth_pos(i, :) = (Moth_pos(i, :) .* (~(Flag4ub + Flag4lb))) + ub .* Flag4ub + lb .* Flag4lb;
            
            [fitness_val, ~, ~] = fobj(Moth_pos(i, :));
            Moth_fitness(1, i) = fitness_val;
        end
        
        if Iteration == 1
            [fitness_sorted, I] = sort(Moth_fitness);
            sorted_population = Moth_pos(I, :);
            best_flames = sorted_population;
            best_flame_fitness = fitness_sorted;
        else
            double_population = [previous_population; best_flames];
            double_fitness = [previous_fitness best_flame_fitness];
            [double_fitness_sorted, I] = sort(double_fitness);
            double_sorted_population = double_population(I, :);
            fitness_sorted = double_fitness_sorted(1:N);
            sorted_population = double_sorted_population(1:N, :);
            best_flames = sorted_population;
            best_flame_fitness = fitness_sorted;
        end
        
        Best_flame_score = fitness_sorted(1);
        Best_flame_pos = sorted_population(1, :);
        previous_population = Moth_pos;
        previous_fitness = Moth_fitness;
        
        % 每10代打印进度
        if mod(Iteration, 10) == 0 || Iteration == 1
            [~, ~, metrics] = fobj(Best_flame_pos); 
            disp(['Iter: ' num2str(Iteration, '%03d') ...
                  ' | Fitness: ' num2str(Best_flame_score, '%.4f') ...
                  ' | f1: ' num2str(metrics(1), '%.4f') ...
                  ' | f2: ' num2str(metrics(2), '%.4f') ...
                  ' | f3: ' num2str(metrics(3), '%.4f')]);
        end
        
        a = -1 + Iteration * ((-1) / Max_iteration);
        for i = 1:size(Moth_pos, 1)
            for j = 1:size(Moth_pos, 2)
                if i <= Flame_no
                    dist = abs(sorted_population(i, j) - Moth_pos(i, j));
                    t = (a - 1) * rand + 1;
                    Moth_pos(i, j) = dist * exp(t) * cos(t * 2 * pi) + sorted_population(i, j);
                else
                    dist = abs(sorted_population(i, j) - Moth_pos(i, j));
                    t = (a - 1) * rand + 1;
                    Moth_pos(i, j) = dist * exp(t) * cos(t * 2 * pi) + sorted_population(Flame_no, j);
                end
            end
        end
        Convergence_curve(Iteration) = Best_flame_score;
        Iteration = Iteration + 1;
    end
end