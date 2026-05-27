function X = initialization_Circle(SearchAgents_no, dim, ub, lb)
% INITIALIZATION_CIRCLE 使用 Circle 混沌映射初始化种群
% 对应文献公式 (23)

    Boundary_no = size(ub, 2); 
    X = zeros(SearchAgents_no, dim);
    
    % Circle 映射参数
    x_chaos = rand(1, dim); % 随机起始点
    
    for i = 1:SearchAgents_no
        for j = 1:dim
            % Circle 混沌映射公式 (23): 
            % x(t+1) = mod(x(t) + 0.2 - (0.5/2pi)*sin(2pi*x(t)), 1)
            x_chaos(j) = mod(x_chaos(j) + 0.2 - (0.5 / (2*pi)) * sin(2*pi * x_chaos(j)), 1);
            
            % 将混沌值映射到搜索空间 [lb, ub]
            if Boundary_no == 1
                X(i, j) = (ub - lb) * x_chaos(j) + lb;
            else
                X(i, j) = (ub(j) - lb(j)) * x_chaos(j) + lb(j);
            end
        end
    end
end