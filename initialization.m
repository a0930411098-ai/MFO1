% MFO 初始化函数
% 功能: 在给定的上下界范围内，随机生成初始种群位置
% 输入: SearchAgents_no(种群数量), dim(变量维度), ub(上界), lb(下界)
% 输出: X (初始化的种群位置矩阵)

function X=initialization(SearchAgents_no,dim,ub,lb)

Boundary_no= size(ub,2); % 获取边界的数量 (判断是单一数值还是向量，判断向量有多少列)

% 情况 1: 所有变量的上下界都相同
% 用户只输入了一个数字作为 lb 和 ub (例如 lb=-100, ub=100)
if Boundary_no==1
    % 生成公式: rand * (范围长度) + 下界
    % rand 生成 [0,1] 之间的随机数，映射到 [lb, ub] 区间
    X=rand(SearchAgents_no,dim).*(ub-lb)+lb;%rand(行数, 列数) 函数会生成一个由 0 到 1 之间的随机小数组成的矩阵。
end

% 情况 2: 每个变量有不同的上下界
% lb 和 ub 是向量 (例如 lb=[-10, -5], ub=[10, 5])
if Boundary_no>1
    for i=1:dim
        ub_i=ub(i);
        lb_i=lb(i);
        % 对每一维分别进行随机初始化
        X(:,i)=rand(SearchAgents_no,1).*(ub_i-lb_i)+lb_i;
    end
end