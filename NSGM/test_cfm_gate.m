function test_cfm_gate()
% Small deterministic gate checks; not an image-registration benchmark.
    p=[0 0;100 0;0 100;300 200];
    a=25*pi/180; H=[1.4*cos(a) -1.4*sin(a) 20;1.4*sin(a) 1.4*cos(a) -10;0 0 1];
    z=H*[p';ones(1,4)]; q=z(1:2,:)';
    assert(all(cfm_model_box_mask(p,q,H,7.5,7.5)));
    q(4,1)=q(4,1)+8;
    assert(isequal(cfm_model_box_mask(p,q,H,7.5,7.5),[true;true;true;false]));
    H=[1.2 .15 10;-.08 .9 20;0 0 1]; z=H*[p';ones(1,4)]; q=z(1:2,:)';
    assert(all(cfm_model_box_mask(p,q,H,7.5,7.5)));
    assert(isempty(cfm_model_box_mask(zeros(0,2),zeros(0,2),H,7.5,7.5)));
    m=cfm_known_transform_error(p,q,H,H,p,3);
    assert(m.n_correct==4 && m.transform_rmse==0 && m.truth_match_rmse==0);
    disp('Gate/truth-metric checks passed.');
end
