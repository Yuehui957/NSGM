function [MSC_R_function, gradient, angle] = Shi_tomasi_scale(CoOcurscale_space, sigma, ratio)
    [M, N, P] = size(CoOcurscale_space);
    MSC_R_function = zeros(M, N, P);
    gradient = zeros(M, N, P);
    angle = zeros(M, N, P);
    
    % 梯度计算核
    h1 = [-1,0,1;-2,0,2;-1,0,1];
    h2 = [-1,-2,-1;0,0,0;1,2,1];
    lp = lowpassfilter([3,3], .45, 20);
    
    for i = 1:P
        % 计算一阶梯度
        gradient_x_0 = imfilter(CoOcurscale_space(:,:,i), lp, 'replicate');
        gradient_y_0 = imfilter(CoOcurscale_space(:,:,i), lp, 'replicate');
        gradient_0 = sqrt(gradient_x_0.^2 + gradient_y_0.^2);
        
        % 计算二阶梯度（用于结构特征）
        gradient_x_1 = imfilter(gradient_0, h1, 'replicate');
        gradient_y_1 = imfilter(gradient_0, h2, 'replicate');
        gradient_1 = sqrt(gradient_x_1.^2 + gradient_y_1.^2);
        
        gradient_x_2 = imfilter(gradient_1, h1, 'replicate');
        gradient_y_2 = imfilter(gradient_1, h2, 'replicate');
        gradient_2 = sqrt(gradient_x_2.^2 + gradient_y_2.^2);
        angle_2 = atan2(gradient_y_2, gradient_x_2);
        angle_2 = angle_2 * 180 / pi;
        angle_2(angle_2 < 0) = angle_2(angle_2 < 0) + 360;
        
        gradient(:,:,i) = gradient_2;
        angle(:,:,i) = angle_2;
        
        % 计算局部方差（用于辐射一致性权重）
        local_variance = stdfilt(CoOcurscale_space(:,:,i), ones(3)).^2;

% %方案一
%        % 计算mi响应
%         tau = 600; % 可调节参数
%         Variance =  exp(((local_variance)-100)./(tau));


%方案二
        % 计算mi响应

        % 计算局部总和和平均值
        local_sum = conv2(CoOcurscale_space(:,:,i), ones(3), 'same');
        average = local_sum./9;

        % 计算与平均值的差异并平方
        Local_difference = abs(CoOcurscale_space(:,:,i)-average);
        Local_difference_2 = Local_difference.^2;

        % 计算最终响应
        Variance = exp((Local_difference_2./(local_variance))./9);

       

        % 应用高斯平滑
        cur_scale = sigma * ratio^(i-1);
        Csh_11=cur_scale^2*gradient_x_2.*gradient_x_2;
        Csh_12=cur_scale^2*gradient_x_2.*gradient_y_2;
        Csh_22=cur_scale^2*gradient_y_2.*gradient_y_2;

      
        gaussian_sigma = cur_scale * sqrt(2);
        temp = round(2 * gaussian_sigma);
        gaussian_width = 2 * temp + 1;
        W = fspecial('gaussian', [gaussian_width, gaussian_width], gaussian_sigma);
        
        [a,b]=meshgrid(1:gaussian_width,1:gaussian_width);
        index=((a-temp-1)^2+(b-temp-1)^2)>temp^2;
        W(index)=0;

        Csh_11=imfilter(Csh_11,W,'replicate');
        Csh_12=imfilter(Csh_12,W,'replicate');
        Csh_22=imfilter(Csh_22,W,'replicate');
        


        T=Csh_11+Csh_22;
        D=Csh_11.*Csh_22-Csh_12.^2;
        MSC_R_function(:,:,i) = (T/2-sqrt(T.^2/4-D)).*((Variance));
       % MSC_R_function(:,:,i) = (T/2-sqrt(T.^2/4-D)).*1;
    end
end