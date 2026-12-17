function m=cfm_known_transform_error(cor1,cor2,H_est,H_true,check_xy,tolerance)
% Independent truth only. H_true maps image1 to image2 in pixel coordinates.
% check_xy: fixed Nx2 evaluation positions within the common valid region.
% Use the SAME positions/truth tolerance for all arms, not fitted inlier points.
    if nargin<6, tolerance=3; end
    assert(isequal(size(H_true),[3 3]) && size(check_xy,2)==2 && ~isempty(check_xy), 'Invalid truth or evaluation positions.');
    m=struct('n_matches',size(cor1,1),'n_correct',0,'precision',NaN,...
             'truth_match_rmse',NaN,'transform_rmse',NaN,'truth_errors',[],'correct_mask',false(size(cor1,1),1));
    if ~isempty(cor1)
        e=sqrt(sum((warp_points(H_true,cor1(:,1:2))-cor2(:,1:2)).^2,2));
        m.truth_errors=e; m.correct_mask=isfinite(e)&e<tolerance;
        m.n_correct=sum(m.correct_mask); m.precision=mean(m.correct_mask);
        m.truth_match_rmse=sqrt(mean(e.^2));
    end
    if isequal(size(H_est),[3 3]) && all(isfinite(H_est(:)))
        e=warp_points(H_est,check_xy)-warp_points(H_true,check_xy);
        m.transform_rmse=sqrt(mean(sum(e.^2,2)));
    end
end
function q=warp_points(H,p)
    z=H*[p';ones(1,size(p,1))];
    q=bsxfun(@rdivide,z(1:2,:),z(3,:))';
end
