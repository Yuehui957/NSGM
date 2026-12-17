clc;clear;close all; warning('off')


RES=[];

% 选择模式：单对图像处理 或 批量处理
fprintf('请选择处理模式:\n');
fprintf('1 - 单对图像处理（手动选择两张图像）\n');
fprintf('2 - 批量处理（自动处理文件夹中的所有图像对）\n');
mode = input('请输入选择 (1 或 2): ');

if mode == 1
    % ============ 单对图像处理模式 ============
    
    % 创建保存结果的文件夹
    current_folder = pwd;
    output_folder = fullfile(current_folder, '拼接结果');
    if ~exist(output_folder, 'dir')
        mkdir(output_folder);
        fprintf('已创建保存文件夹: %s\n', output_folder);
    else
        fprintf('保存文件夹已存在: %s\n', output_folder);
    end

    % 交互式选择图像及文件
    [file1, path1] = uigetfile({'*.jpg;*.png;*.bmp;*.tif','Image Files'}, '选择第一张图像');
    if isequal(file1,0)
        error('未选择图像');
    end
    str1 = fullfile(path1, file1);

    [file2, path2] = uigetfile({'*.jpg;*.png;*.bmp;*.tif','Image Files'}, '选择第二张图像');
    if isequal(file2,0)
        error('未选择图像');
    end
    str2 = fullfile(path2, file2);

    % 获取文件名（不含扩展名）用于保存
    [~, name1, ext1] = fileparts(file1);
    [~, name2, ext2] = fileparts(file2);
    
    % 处理单对图像
    processImagePair(str1, str2, name1, name2, output_folder);
    
elseif mode == 2
    % ============ 批量处理模式 ============
    
    % 选择包含图像对的文件夹
    folder_path = uigetdir(pwd, '选择包含图像对的文件夹');
    if isequal(folder_path, 0)
        error('未选择文件夹');
    end
    
    % 创建批量处理结果文件夹
    batch_output_folder = fullfile(folder_path, '批量拼接结果');
    if ~exist(batch_output_folder, 'dir')
        mkdir(batch_output_folder);
        fprintf('已创建批量处理结果文件夹: %s\n', batch_output_folder);
    end
    
    % 获取文件夹中所有图像文件
    image_files = dir(fullfile(folder_path, '*.jpg'));
    image_files = [image_files; dir(fullfile(folder_path, '*.png'))];
    image_files = [image_files; dir(fullfile(folder_path, '*.bmp'))];
    image_files = [image_files; dir(fullfile(folder_path, '*.tif'))];
    
    if isempty(image_files)
        error('文件夹中没有找到图像文件');
    end
    
    fprintf('找到 %d 个图像文件\n', length(image_files));
    
    % 识别图像对
    image_pairs = identifyImagePairs(image_files);
    
    if isempty(image_pairs)
        error('未找到匹配的图像对。请确保图像命名格式为: pairX-1.ext 和 pairX-2.ext');
    end
    
    fprintf('识别到 %d 对图像:\n', length(image_pairs));
    for i = 1:length(image_pairs)
        fprintf('  第 %d 对: %s 和 %s\n', i, image_pairs(i).file1, image_pairs(i).file2);
    end
    
    % 处理所有图像对
    batchResults = [];
    failedPairs = cell(0, 2);  % 使用cell数组而不是普通数组
    
    for i = 1:length(image_pairs)
        fprintf('\n=== 正在处理第 %d/%d 对图像 ===\n', i, length(image_pairs));
        
        pair = image_pairs(i);
        
        % 为每对图像创建单独的子文件夹
        pair_output_folder = fullfile(batch_output_folder, sprintf('pair%d', i));
        if ~exist(pair_output_folder, 'dir')
            mkdir(pair_output_folder);
        end
        
        try
            % 处理图像对
            [success, rmse, cmr, time, num_matches, error_msg] = processImagePair(...
                fullfile(folder_path, pair.file1), ...
                fullfile(folder_path, pair.file2), ...
                pair.name1, pair.name2, pair_output_folder);
            
            if success
                % 记录成功的处理结果
                batchResults = [batchResults; i, rmse, cmr, time, num_matches, 1]; % 最后1表示成功
                fprintf('✓ 第 %d 对图像处理成功\n', i);
            else
                % 记录失败的处理结果
                batchResults = [batchResults; i, NaN, 0, time, num_matches, 0]; % 最后0表示失败
                failedPairs = [failedPairs; {i, error_msg}];  % 使用cell数组
                fprintf('✗ 第 %d 对图像处理失败: %s\n', i, error_msg);
                
                % 保存失败信息
                saveFailureInfo(pair_output_folder, pair.file1, pair.file2, error_msg);
            end
            
        catch ME
            % 捕获任何未处理的异常
            error_msg = sprintf('未预期错误: %s', ME.message);
            batchResults = [batchResults; i, NaN, 0, 0, 0, 0];
            failedPairs = [failedPairs; {i, error_msg}];  % 使用cell数组
            fprintf('✗ 第 %d 对图像处理出错: %s\n', i, error_msg);
            
            % 保存错误信息
            saveFailureInfo(pair_output_folder, pair.file1, pair.file2, error_msg);
        end
    end
    
    % 保存批量处理汇总结果
    saveBatchResults(batchResults, failedPairs, batch_output_folder);
    
    % 显示处理总结
    fprintf('\n=== 批量处理完成 ===\n');
    success_count = sum(batchResults(:,6));
    total_count = length(image_pairs);
    fprintf('成功处理: %d/%d 对图像 (%.1f%%)\n', success_count, total_count, success_count/total_count*100);
    
    if ~isempty(failedPairs)
        fprintf('失败的对数: %d\n', size(failedPairs, 1));
        for i = 1:size(failedPairs, 1)
            fprintf('  第 %d 对: %s\n', failedPairs{i,1}, failedPairs{i,2});
        end
    end
    
    fprintf('所有结果保存在: %s\n', batch_output_folder);
    
    % 尝试打开保存文件夹（Windows系统）
    if ispc
        try
            winopen(batch_output_folder);
            fprintf('已自动打开保存文件夹\n');
        catch
            fprintf('请手动打开文件夹: %s\n', batch_output_folder);
        end
    else
        fprintf('请手动打开文件夹: %s\n', batch_output_folder);
    end
    
else
    error('无效的选择，请输入 1 或 2');
end

% ============ 函数定义 ============

function image_pairs = identifyImagePairs(image_files)
    % 识别图像对，支持多种命名格式:
    % pairX-1.jpg 和 pairX-2.jpg
    % imageX_left.jpg 和 imageX_right.jpg
    % 或其他包含相同前缀和不同后缀的命名
    
    filenames = {image_files.name};
    image_pairs = [];
    paired_indices = [];
    
    for i = 1:length(filenames)
        if ismember(i, paired_indices)
            continue;
        end
        
        filename1 = filenames{i};
        [~, name1, ext1] = fileparts(filename1);
        
        % 尝试不同的命名模式来匹配图像对
        found_pair = false;
        
        % 模式1: pairX-1 和 pairX-2
        if contains(name1, '-1')
            base_name = strrep(name1, '-1', '');
            potential_pair = [base_name '-2' ext1];
            pair_idx = find(strcmp(filenames, potential_pair));
            if ~isempty(pair_idx)
                image_pairs = [image_pairs, struct(...
                    'file1', filename1, ...
                    'file2', potential_pair, ...
                    'name1', name1, ...
                    'name2', strrep(name1, '-1', '-2'))];
                paired_indices = [paired_indices, i, pair_idx];
                found_pair = true;
            end
        end
        
        % 模式2: imageX_left 和 imageX_right
        if ~found_pair && contains(name1, '_left')
            base_name = strrep(name1, '_left', '');
            potential_pair = [base_name '_right' ext1];
            pair_idx = find(strcmp(filenames, potential_pair));
            if ~isempty(pair_idx)
                image_pairs = [image_pairs, struct(...
                    'file1', filename1, ...
                    'file2', potential_pair, ...
                    'name1', name1, ...
                    'name2', strrep(name1, '_left', '_right'))];
                paired_indices = [paired_indices, i, pair_idx];
                found_pair = true;
            end
        end
        
        % 模式3: 其他通用模式（可根据需要扩展）
        % 这里可以添加更多命名模式的识别逻辑
    end
end

function [success, rmse, cmr, time, num_matches, error_msg] = processImagePair(str1, str2, name1, name2, output_folder)
    % 初始化返回值
    success = false;
    rmse = NaN;
    cmr = 0;
    time = 0;
    num_matches = 0;
    error_msg = '';
    
    try
        % 读取图像
        im1 = uint8(imread(str1));
        im2 = uint8(imread(str2));

        [~,~,num1] = size(im1);
        [~,~,num2] = size(im2);
        if num1 == 3
            image_11 = rgb2gray(im1);
        else
            image_11 = im1;
        end
        if num2 == 3
            image_22 = rgb2gray(im2);
        else
            image_22 = im2;
        end
        TH=0.5;
        % 特征匹配
        t1 = clock;
        [H, rmse, cor2, cor1, position_1, position_2] = MI_Match(image_11, image_22,TH);
        t2 = clock;
        time = etime(t2, t1);

        % 检查是否有足够的匹配点
        if size(cor1, 1) < 3
            error_msg = sprintf('匹配点数量不足: %d < 3', size(cor1, 1));
            return;
        end

        matchedPoints1 = cor1(:,1:2);
        matchedPoints2 = cor2(:,1:2);

        % 计算重投影误差和内点
        Y_ = H * [matchedPoints1'; ones(1, size(matchedPoints1,1))];
        Y_(1,:) = Y_(1,:) ./ Y_(3,:);
        Y_(2,:) = Y_(2,:) ./ Y_(3,:);
        E = sqrt(sum((Y_(1:2,:) - matchedPoints2').^2));
        inliersIndex = E < 3;
        cleanedPoints1 = matchedPoints1(inliersIndex, :);
        cleanedPoints2 = matchedPoints2(inliersIndex, :);
        
        % 检查内点数量
        if sum(inliersIndex) < 3
            error_msg = sprintf('内点数量不足: %d < 3', sum(inliersIndex));
            return;
        end
        
        [cleanedPoints2, IA] = unique(cleanedPoints2, 'rows');
        cleanedPoints1 = cleanedPoints1(IA, :);
        cleanedPoints = [cleanedPoints1 cleanedPoints2];
        cleanedPoints = double(cleanedPoints);
        
        Y_ = H * [cleanedPoints(:,1:2)'; ones(1, size(cleanedPoints,1))];
        Y_(1,:) = Y_(1,:) ./ Y_(3,:);
        Y_(2,:) = Y_(2,:) ./ Y_(3,:);
        E = sqrt(sum((Y_(1:2,:) - cleanedPoints(:,3:4)').^2));
        if length(E) < 10
            rmse = 20;
        else
            rmse = sqrt(sum(E.^2) / size(E,2));
        end
        
        num_matches = size(cleanedPoints, 1);
        
        % 计算正确匹配率
        allpoints = size(matchedPoints1, 1);
        CM = size(cleanedPoints1, 1);
        cmr = (CM / allpoints) * 100;
        
        fprintf('初始匹配点数: %d\n', allpoints);
        fprintf('正确匹配点数 (CM): %d\n', CM);
        fprintf('正确匹配率 (CMR): %.2f%%\n', cmr);
        fprintf('RMSE: %.4f 像素\n', rmse);
        fprintf('处理时间: %.4f 秒\n', time);

        % ============ 保存特征点图像 ============
        fprintf('保存特征点图像...\n');
        
        % 第一张图片的特征点
        fig_features1 = figure('Name', '图像1特征点', 'NumberTitle', 'off', 'Visible', 'off');
        imshow(im1); hold on;
        plot(position_1(:,1), position_1(:,2), 'ro', 'MarkerSize', 3, 'LineWidth', 1);
        title(['图像1特征点 (' num2str(size(position_1,1)) ' 个)']);
        hold off;
        features1_filename = fullfile(output_folder, [name1 '_features.png']);
        saveas(fig_features1, features1_filename);
        close(fig_features1);

        % 第二张图片的特征点
        fig_features2 = figure('Name', '图像2特征点', 'NumberTitle', 'off', 'Visible', 'off');
        imshow(im2); hold on;
        plot(position_2(:,1), position_2(:,2), 'ro', 'MarkerSize', 3, 'LineWidth', 1);
        title(['图像2特征点 (' num2str(size(position_2,1)) ' 个)']);
        hold off;
        features2_filename = fullfile(output_folder, [name2 '_features.png']);
        saveas(fig_features2, features2_filename);
        close(fig_features2);

        % ============ 保存特征点匹配图像 ============
        fig_matched = figure('Name', '特征点匹配连线', 'NumberTitle', 'off', 'Visible', 'off');
        showMatchedFeatures(im1, im2, cleanedPoints1, cleanedPoints2, 'montage');
        title('匹配点连线');
        matched_points_filename = fullfile(output_folder, [name1 '_' name2 '_matched_points.png']);
        saveas(fig_matched, matched_points_filename);
        close(fig_matched);

        % ============ 图像变换和拼接 ============
        fprintf('进行图像变换和拼接...\n');
        trans_form = 'similarity';
        out_form = 'union';
        chg_scale = 1;
        show_flag = 0;  % 批量处理时不显示
        overlap_flag = 1;
        mosaic_flag = 1;

        try
            [I1_r, I2_r, I1_rs, I2_rs, I3, I4, t_form, ~] = Transformation(im1, im2, cleanedPoints1, cleanedPoints2, ...
                trans_form, out_form, chg_scale, show_flag, overlap_flag, mosaic_flag);

            % 保存重叠图像
            if overlap_flag && ~isempty(I3)
                overlap_filename = fullfile(output_folder, [name1 '_' name2 '_overlap.png']);
                imwrite(I3, overlap_filename);
            end

            % 保存拼接图像
            if mosaic_flag && ~isempty(I4)
                mosaic_filename = fullfile(output_folder, [name1 '_' name2 '_mosaic.png']);
                imwrite(I4, mosaic_filename);
            end

            % 保存变换后的图像
            if ~isempty(I1_rs)
                transformed1_filename = fullfile(output_folder, [name1 '_transformed.png']);
                imwrite(I1_rs, transformed1_filename);
            end

            if ~isempty(I2_rs)
                transformed2_filename = fullfile(output_folder, [name2 '_transformed.png']);
                imwrite(I2_rs, transformed2_filename);
            end
            
        catch transform_error
            error_msg = sprintf('图像变换失败: %s', transform_error.message);
            % 即使变换失败，我们仍然认为特征匹配是成功的
            fprintf('警告: %s\n', error_msg);
        end

        % ============ 保存匹配结果信息 ============
        info_filename = fullfile(output_folder, [name1 '_' name2 '_matching_info.txt']);
        fid = fopen(info_filename, 'w');
        if fid ~= -1
            fprintf(fid, '图像拼接匹配结果信息\n');
            fprintf(fid, '=====================\n\n');
            [~, file1_only, ext1] = fileparts(str1);
            [~, file2_only, ext2] = fileparts(str2);
            fprintf(fid, '输入图像1: %s\n', [file1_only ext1]);
            fprintf(fid, '输入图像2: %s\n\n', [file2_only ext2]);
            fprintf(fid, '特征点数量:\n');
            fprintf(fid, '  图像1: %d\n', size(position_1,1));
            fprintf(fid, '  图像2: %d\n\n', size(position_2,1));
            fprintf(fid, '匹配统计:\n');
            fprintf(fid, '  初始匹配点数: %d\n', allpoints);
            fprintf(fid, '  正确匹配点数 (CM): %d\n', CM);
            fprintf(fid, '  正确匹配率 (CMR): %.2f%%\n', cmr);
            fprintf(fid, '  RMSE: %.4f 像素\n\n', rmse);
            fprintf(fid, '时间统计:\n');
            fprintf(fid, '  特征匹配时间: %.4f 秒\n', time);
            fprintf(fid, '  总处理时间: %.4f 秒\n\n', time);
            fprintf(fid, '变换矩阵 H:\n');
            for i = 1:size(H,1)
                fprintf(fid, '  [');
                fprintf(fid, '%.6f ', H(i,:));
                fprintf(fid, ']\n');
            end
            if ~isempty(error_msg)
                fprintf(fid, '\n警告: %s\n', error_msg);
            end
            fclose(fid);
        end
        
        success = true;
        fprintf('✓ 图像对处理完成: %s 和 %s\n', name1, name2);
        
    catch ME
        % 捕获处理过程中的任何错误
        success = false;
        error_msg = ME.message;
        fprintf('✗ 图像对处理失败: %s\n', error_msg);
    end
end

function saveFailureInfo(output_folder, file1, file2, error_msg)
    % 保存失败信息
    info_filename = fullfile(output_folder, '处理失败信息.txt');
    fid = fopen(info_filename, 'w');
    if fid ~= -1
        fprintf(fid, '图像处理失败信息\n');
        fprintf(fid, '================\n\n');
        fprintf(fid, '输入图像1: %s\n', file1);
        fprintf(fid, '输入图像2: %s\n\n', file2);
        fprintf(fid, '失败原因: %s\n', error_msg);
        fprintf(fid, '\n可能的原因:\n');
        fprintf(fid, '1. 图像特征点太少\n');
        fprintf(fid, '2. 图像质量较差\n');
        fprintf(fid, '3. 图像之间重叠区域太小\n');
        fprintf(fid, '4. 图像内容差异太大\n');
        fclose(fid);
    end
end

function saveBatchResults(batchResults, failedPairs, output_folder)
    % 保存批量处理汇总结果
    summary_filename = fullfile(output_folder, '批量处理汇总结果.txt');
    fid = fopen(summary_filename, 'w');
    if fid ~= -1
        fprintf(fid, '批量图像拼接处理汇总结果\n');
        fprintf(fid, '========================\n\n');
        fprintf(fid, '图像对编号\t状态\t\tRMSE(像素)\t正确匹配率(%%)\t处理时间(秒)\t匹配点数\n');
        for i = 1:size(batchResults, 1)
            status = '成功';
            if batchResults(i,6) == 0
                status = '失败';
            end
            fprintf(fid, '%d\t\t%s\t\t', batchResults(i,1), status);
            if batchResults(i,6) == 1
                fprintf(fid, '%.4f\t\t%.2f\t\t%.4f\t\t%d\n', ...
                    batchResults(i,2), batchResults(i,3), batchResults(i,4), batchResults(i,5));
            else
                fprintf(fid, 'N/A\t\tN/A\t\t%.4f\t\t%d\n', ...
                    batchResults(i,4), batchResults(i,5));
            end
        end
        
        % 计算统计信息（仅针对成功的处理）
        success_indices = batchResults(:,6) == 1;
        if sum(success_indices) > 0
            successful_results = batchResults(success_indices, :);
            fprintf(fid, '\n成功处理的统计信息:\n');
            fprintf(fid, '平均 RMSE: %.4f 像素\n', mean(successful_results(:,2)));
            fprintf(fid, '平均正确匹配率: %.2f%%\n', mean(successful_results(:,3)));
            fprintf(fid, '平均处理时间: %.4f 秒\n', mean(successful_results(:,4)));
        end
        
        fprintf(fid, '\n总体统计:\n');
        fprintf(fid, '总处理图像对数: %d\n', size(batchResults, 1));
        fprintf(fid, '成功处理: %d\n', sum(batchResults(:,6)));
        fprintf(fid, '失败: %d\n', sum(batchResults(:,6) == 0));
        fprintf(fid, '成功率: %.2f%%\n', sum(batchResults(:,6))/size(batchResults, 1)*100);
        
        if ~isempty(failedPairs)
            fprintf(fid, '\n失败详情:\n');
            for i = 1:size(failedPairs, 1)
                % 使用cell数组的访问方式
                fprintf(fid, '  第 %d 对: %s\n', failedPairs{i,1}, failedPairs{i,2});
            end
        end
        
        fclose(fid);
        fprintf('✓ 已保存批量处理汇总结果: %s\n', summary_filename);
    end
    
    % 同时保存为CSV格式便于分析
    csv_filename = fullfile(output_folder, '批量处理汇总结果.csv');
    csv_table = array2table(batchResults, ...
        'VariableNames', {'图像对编号', 'RMSE', '正确匹配率', '处理时间', '匹配点数', '成功标志'});
    writetable(csv_table, csv_filename);
    fprintf('✓ 已保存CSV格式汇总结果: %s\n', csv_filename);
end