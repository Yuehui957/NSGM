function [scale_space, MI_space] = Create_MI_space(im,sigma_1,layers,ratio,sigma_s)
    

ret = im2uint8(mat2gray(im));

[M,N] = size(ret);

scale_space = zeros(M,N,layers);
MI_space    = zeros(M,N,layers);

windows_size = 2*round(2*sigma_1)+1;

W = fspecial('gaussian',...
    [windows_size,windows_size],sigma_1);

ret = imfilter(ret,W,'replicate');

scale_space(:,:,1) = ret;

fprintf('第1次尺度空间构建中:');

% 第一尺度也生成 MI 响应
[~, MI_space(:,:,1)] = ...
    MIFilter_fast(ret,sigma_s,0);

sigma = zeros(1,layers);

for i = 1:layers
    sigma(i) = sigma_1*ratio^(i-1);
end

for i = 2:layers

    prev_image = scale_space(:,:,i-1);

    sigma_OC = sigma_s*round((1/2)*sigma(i-1)^2);

    fprintf('第%d 次尺度空间构建中：\n',i);

    [scale_space(:,:,i), MI_space(:,:,i)] = ...
        MIFilter_fast(prev_image,sigma_s,sigma_OC);

end

% =========================================================
% 将每个尺度的 MI 响应归一化到 [0,1]
% =========================================================

for i = 1:layers

    temp = MI_space(:,:,i);

    mi_min = min(temp(:));
    mi_max = max(temp(:));

    if mi_max > mi_min

        MI_space(:,:,i) = ...
            (temp-mi_min)/(mi_max-mi_min);

    else

        MI_space(:,:,i) = zeros(size(temp));

    end

end

end