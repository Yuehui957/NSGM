function [H,rmse,cor1,cor2,position_1,position_2] = MI(CoF1,CoF2,d_SH,sigma_1,ratio,first_layer,change_form,MI_space_1,MI_space_2, STRUCT_THRESHOLD)

    t1=clock;
    tic;
    

    [MSC_R_LRCM_1, gradient_1, angle_1] = Shi_tomasi_scale(CoF1, sigma_1, ratio);
    [MSC_R_LRCM_2, gradient_2, angle_2] = Shi_tomasi_scale(CoF2, sigma_1, ratio);
    disp(['The MSC-R_LRCM scale space spend time is：',num2str(toc),'S']);
    tic;

    
    % 特征点提取（使用MSC-R_LRCM响应）
    [position_1] = find_scale_extreme(MSC_R_LRCM_1, d_SH, sigma_1, ratio, gradient_1, angle_1, first_layer);
    [position_2] = find_scale_extreme(MSC_R_LRCM_2, d_SH, sigma_1, ratio, gradient_2, angle_2, first_layer);
    
    fprintf('The number of feature points from the reference image is: %d.\n', size(position_1,1));
    fprintf('The number of feature points from the image to be registered is: %d.\n', size(position_2,1));
    
    disp(['The time taken to extract feature points is：',num2str(toc),'S']);
    tic;
    
                                             
    [descriptors_1, locs_1] = MIGLOH_descriptors(gradient_1, angle_1, position_1, MI_space_1, STRUCT_THRESHOLD);
    [descriptors_2, locs_2] = MIGLOH_descriptors(gradient_2, angle_2, position_2, MI_space_2, STRUCT_THRESHOLD);
    
    disp(['The time taken to compute the descriptor is：',num2str(toc),'S']);
    tic;
    
   [solution, rmse, cor1, cor2] = match_ablation(descriptors_2, locs_2, descriptors_1, locs_1, change_form);
    H = inv(solution);
    
    t2 = clock;
    disp(['The feature points extraction and matching time spent are：',num2str(etime(t2,t1)),'S']);
end