function results=compare_cfm_matching(des1,loc1,des2,loc2,change_form,save_path)
% Reuse the SAME extracted features in all three arms. No detector reruns.
% Saves all stages as [source_x source_y target_x target_y].
    if nargin<6, save_path='cfm_matching_comparison.mat'; end
    modes={'original','bypass','model_box'};
    results=struct();
    fprintf('Mode          Candidates Initial Rematch Gate Final FitRMSE\n');
    for k=1:numel(modes)
        mode=modes{k}; rng(0,'twister');
        [H,r,c1,c2,d]=match_ablation(des1,loc1,des2,loc2,change_form,mode);
        results.(mode)=struct('H',H,'fit_rmse',r,'cor1',c1,'cor2',c2,'diagnostic',d);
        fprintf('%-13s %8d %7d %7d %4d %5d %.4f\n',mode,...
            size(d.initial_candidates,1),size(d.initial_inliers,1),...
            size(d.stage.before_gate,1),size(d.stage.after_gate,1),size(c1,1),r);
        if k>1
            assert(isequaln(d.initial_candidates,results.original.diagnostic.initial_candidates), 'Initial candidates differ.');
            assert(isequaln(d.initial_solution,results.original.diagnostic.initial_solution), 'Initial models differ.');
            assert(isequaln(d.stage.before_gate,results.original.diagnostic.stage.before_gate), 'Pre-gate candidates differ.');
        end
    end
    save(save_path,'results');
    figure('Name','CFM matching ablation: source-coordinate coverage');
    for k=1:numel(modes)
        d=results.(modes{k}).diagnostic;
        sets={d.stage.before_gate,d.stage.after_gate,d.stage.final};
        labels={'Before gate','After gate','After FSC'};
        for j=1:3
            subplot(3,3,(k-1)*3+j);
            plot(loc1(:,1),loc1(:,2),'.','Color',[.85 .85 .85]); hold on;
            v=sets{j}; plot(v(:,1),v(:,2),'r.');
            axis equal; set(gca,'YDir','reverse');
            title(sprintf('%s | %s | n=%d',modes{k},labels{j},size(v,1)), 'Interpreter','none');
            xlabel('Source x'); ylabel('Source y');
        end
    end
end
