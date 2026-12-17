function [descriptors, locs] = MIGLOH_descriptors(gradient, angle, key_point_array, MI_space, STRUCT_THRESHOLD)

% =========================================================
% MI-Adaptive GLOH
%
% 核心思想：
%
% MI/结构一致性高：
%   小空间半径 + 多方向通道 + 少空间区域
%
% MI/结构一致性低：
%   大空间半径 + 少方向通道 + 多空间区域
%
% 两种情况最终均输出固定 144 维 descriptor
%
% =========================================================

% ---------------------------------------------------------
% 结构一致性阈值
% 后续可通过实验确定最优值
% ---------------------------------------------------------


% ---------------------------------------------------------
% 两种情况下的空间半径
% ---------------------------------------------------------

RADIUS_FACTOR_FLAT = 8;

RADIUS_FACTOR_EDGE = 16;

% ---------------------------------------------------------
% 两种情况下的方向通道
% ---------------------------------------------------------

ORI_BINS_FLAT = 12;

ORI_BINS_EDGE = 6;

% ---------------------------------------------------------
% 空间区域设计
%
% 第一维：中心区域
% 第二维：第一环
% 第三维：第二环
% 第四维：第三环
%
% Flat:
%   1 + 3 + 4 + 4 = 12
%
% Edge:
%   1 + 7 + 8 + 8 = 24
% ---------------------------------------------------------

SPATIAL_CONFIG_FLAT = [1, 3, 4, 4];

SPATIAL_CONFIG_EDGE = [1, 7, 8, 8];

% ---------------------------------------------------------
% 最终固定维数
% ---------------------------------------------------------

DESCRIPTOR_DIM = 144;

M = size(key_point_array, 1);

descriptors = zeros(M, DESCRIPTOR_DIM);

locs = key_point_array;

% =========================================================
% 并行计算
% =========================================================

parfor i = 1:M

    % -----------------------------------------------------
    % 当前特征点信息
    % -----------------------------------------------------

    x = key_point_array(i,1);

    y = key_point_array(i,2);

    scale = key_point_array(i,3);

    layer = key_point_array(i,4);

    main_angle = key_point_array(i,5);

    % 当前尺度
    current_gradient = gradient(:,:,layer);

    current_angle = angle(:,:,layer);

    current_MI = MI_space(:,:,layer);

    % -----------------------------------------------------
    % 1. 获取特征点结构一致性
    %
    % 使用 5×5 局部区域，而不是单像素
    % -----------------------------------------------------

    [H,W] = size(current_MI);

    x0 = round(x);

    y0 = round(y);

    x_left = max(1, x0-2);

    x_right = min(W, x0+2);

    y_up = max(1, y0-2);

    y_down = min(H, y0+2);

    local_MI = ...
        current_MI(y_up:y_down, x_left:x_right);

    structural_consistency = ...
        mean(local_MI(:));

    structural_consistency = ...
        max(0,min(1,structural_consistency));

    % -----------------------------------------------------
    % 2. 阈值分类
    % -----------------------------------------------------

    if structural_consistency >= STRUCT_THRESHOLD

        % =================================================
        % 结构一致 / 平坦区域
        % =================================================

        radius_factor = RADIUS_FACTOR_FLAT;

        ori_bins = ORI_BINS_FLAT;

        spatial_config = SPATIAL_CONFIG_FLAT;

    else

        % =================================================
        % 结构复杂 / 边缘区域
        % =================================================

        radius_factor = RADIUS_FACTOR_EDGE;

        ori_bins = ORI_BINS_EDGE;

        spatial_config = SPATIAL_CONFIG_EDGE;

    end

    % -----------------------------------------------------
    % 3. 构造自适应 GLOH
    % -----------------------------------------------------

    descriptor = ...
        calc_MI_adaptive_GLOH_equal(...
        current_gradient,...
        current_angle,...
        x,...
        y,...
        scale,...
        main_angle,...
        radius_factor,...
        ori_bins,...
        spatial_config);

    % -----------------------------------------------------
    % 4. 安全检查
    % -----------------------------------------------------

    if length(descriptor) ~= DESCRIPTOR_DIM

        error(['Descriptor dimension error: ', ...
               'expected %d, obtained %d'],...
               DESCRIPTOR_DIM,...
               length(descriptor));

    end

    descriptors(i,:) = descriptor;

end

end