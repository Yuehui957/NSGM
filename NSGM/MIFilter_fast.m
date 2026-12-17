function [imgf, MI_map] = MIFilter_fast(img, params_sigma_s, params_sigma_oc)
    

img_min = min(img(:));

if img_min < 0
    img = img + img_min;
end

if ~isa(img,'double')
    img = double(img);
end

%% 1. 基本参数：完全保持原实现
num_scales   = 4;
scale_factors = [1.0, 0.5, 0.25, 0.125];

win_size = 3 * params_sigma_s;
win_halfsize = ceil(win_size / 2);
win_size = win_halfsize * 2 + 1;

% 原代码的空间权重
[xx,yy] = meshgrid(-win_halfsize:win_halfsize,-win_halfsize:win_halfsize);
                   
w_s = exp(-(xx.^2 + yy.^2) /  (2 * params_sigma_s * params_sigma_s));
         
% 原代码使用零填充
[M,N] = size(img);
imgf = zeros(M,N);
img_pad = padarray(img,[win_halfsize,win_halfsize],0,'both');

%% 2. 固定窗口统计参数
num_pixels = win_size * win_size;
box_kernel = ones(win_size,win_size);

% 与原 ComputeLocal 中 scale_params 完全一致
scale_params = [
    8, 1.00, 1.00;
    6, 1.25, 1.50;
    4, 1.50, 2.00;
    3, 1.75, 2.50
];

%% 3. 多尺度处理
for scale_idx = 1:num_scales

    current_scale = scale_factors(scale_idx);

    % 原代码保留这个参数，虽然当前 ComputeLocal 实际未使用
    scale_sigma_oc = params_sigma_oc * current_scale; %#ok<NASGU>

    fprintf('处理尺度 %d: 因子=%.3f\n',scale_idx,current_scale);

    num_bins     = scale_params(scale_idx,1); %#ok<NASGU>
    std_factor   = scale_params(scale_idx,2);
    smooth_factor = scale_params(scale_idx,3);

    current = img;

    %% --------------------------------------------------------------------
    %  A. 整图一次性计算局部标准差
    %
    %  原：
    %       std(window_vec)
    %
    %  改成：
    %       Var = (sum(I^2) - sum(I)^2/N)/(N-1)
    %
    %  两者使用相同的无偏标准差定义。
    % ---------------------------------------------------------------------
    local_sum   = conv2(current,box_kernel,'same');
    local_sum2  = conv2(current.^2,box_kernel,'same');

    local_var = (local_sum2 - (local_sum.^2)/num_pixels) / (num_pixels - 1);
                

    % 消除浮点舍入导致的极小负数
    local_var(local_var < 0) = 0;

    local_std = sqrt(local_var);

    % base_similarity 中的分母
    similarity_den = 1 + std_factor * local_std.^2;

    %% --------------------------------------------------------------------
    %  B. 第一遍：计算每个中心像素在局部窗口中出现的次数
    %
    %  原 ComputeLocal：
    %       center_prob = sum(window_vec == center_val) / N
    %
    %  不再构建 window_vec，而是利用滑动偏移整图比较。
    % ---------------------------------------------------------------------
    center_count = zeros(M,N);

    for di = -win_halfsize:win_halfsize

        r0 = win_halfsize + 1 + di;
        r1 = r0 + M - 1;

        for dj = -win_halfsize:win_halfsize

            c0 = win_halfsize + 1 + dj;
            c1 = c0 + N - 1;

            neighbor = img_pad(r0:r1,c0:c1);

            center_count = center_count + (neighbor == current);
        end
    end

    center_prob = center_count / num_pixels;

    % 原实现中的 MI 项：
    % joint_prob = window_prob
    % 在 eps 仅用于数值稳定的条件下可化简为 -log(center_prob)。
    %
    % center_prob > 0，因为中心像素本身一定包含在窗口中。
    mi_val = -log(max(center_prob,eps));

    %% --------------------------------------------------------------------
    %  C. 第二遍：计算加权滤波响应
    %
    %  原：
    %       w_oc = mi_weights
    %       w_mi = mi_adjustment
    %       w    = w_s .* w_oc .* w_mi
    %
    %  注意：
    %       mi_weights = base_similarity / sum(base_similarity)
    %
    %  在最终：
    %       sum(I*w)/sum(w)
    %
    %  中，上面的 sum(base_similarity) 是对整个窗口公共的
    %  缩放因子，因此可以直接约掉，不影响最终响应。
    % ---------------------------------------------------------------------
    weighted_sum  = zeros(M,N);
    weight_sum    = zeros(M,N);

    % scale >= 3 时的 enhancement
    if scale_idx >= 3
        enhancement = 0.8 - 0.1 * (scale_idx - 3);
    else
        enhancement = 1.0;
    end

    mi_positive = (mi_val > 0.1);

    for di = -win_halfsize:win_halfsize

        r0 = win_halfsize + 1 + di;
        r1 = r0 + M - 1;

        for dj = -win_halfsize:win_halfsize

            c0 = win_halfsize + 1 + dj;
            c1 = c0 + N - 1;

            neighbor = img_pad(r0:r1,c0:c1);

            % -------------------------------------------------------------
            % 1) 强度差
            % -------------------------------------------------------------
            intensity_diff = abs(neighbor - current);

            normalized_diff = intensity_diff ./ (local_std + eps);

            % -------------------------------------------------------------
            % 2) MI adjustment
            %    与原 ComputeLocal 逐像素公式一致
            % -------------------------------------------------------------
            mi_adjustment = ones(M,N);

            reduction_mask = mi_positive & (normalized_diff > 1.0);

            mi_adjustment(reduction_mask) = 1./(1 + smooth_factor.*scale_idx.*mi_val(reduction_mask).*normalized_diff(reduction_mask));
                

            increase_mask = mi_positive & ~reduction_mask;

            mi_adjustment(increase_mask) =  1 + 0.1 .* mi_val(increase_mask);
               
            % -------------------------------------------------------------
            % 3) 强度相似度
            % -------------------------------------------------------------
            base_similarity = exp( -(intensity_diff.^2) ./ similarity_den );
                

            % 原代码 scale_idx >= 3:
            %     mi_weights = mi_weights .^ enhancement;
            if scale_idx >= 3
                base_similarity = base_similarity .^ enhancement;
            end

            % -------------------------------------------------------------
            % 4) 综合权重
            % -------------------------------------------------------------
            wk = w_s(di + win_halfsize + 1,dj + win_halfsize + 1).* base_similarity.* mi_adjustment;
                     
            weighted_sum = weighted_sum + neighbor .* wk;
            weight_sum   = weight_sum + wk;
        end
    end

    %% --------------------------------------------------------------------
    %  D. 归一化
    % ---------------------------------------------------------------------
    scale_response = current;

    valid = weight_sum > eps;

    scale_response(valid) = weighted_sum(valid) ./ weight_sum(valid);
        
    % 与原：
    %   imgf(i,j) = imgf(i,j) + scale_response * current_scale;
    % 一致
    imgf = imgf + scale_response * current_scale;
end

%% 4. 多尺度归一化：保持原实现
imgf = imgf / sum(scale_factors);



% =========================================================
% MI structural map
%
% 原始 mi_val：
%   小 -> 局部灰度重复性高
%   大 -> 局部结构复杂
%
% 因此转换为：
%   S = 1 - normalized MI
%
% S 越大 -> 结构越平坦/一致
% S 越小 -> 结构越复杂/边缘
% =========================================================

mi_min = min(mi_val(:));
mi_max = max(mi_val(:));

if mi_max > mi_min

    MI_map = ...
        (mi_val-mi_min)/(mi_max-mi_min);

else

    MI_map = zeros(size(mi_val));

end

% 转换成结构一致性得分
MI_map = 1 - MI_map;

% 再做轻微空间平滑，避免单像素分类跳变
MI_map = imgaussfilt(MI_map,1.0);

% 保持 [0,1]
MI_map = max(0,min(1,MI_map));



imgf = im2uint8(mat2gray(imgf));

if img_min < 0
    imgf = imgf - img_min;
end

end