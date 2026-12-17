function keep=cfm_model_box_mask(p,q,H,tx,ty)
% H maps source [x;y;1] to target coordinates; tolerances are target pixels.
    z=H*[p';ones(1,size(p,1))];
    predicted=bsxfun(@rdivide,z(1:2,:),z(3,:))';
    e=q-predicted;
    keep=all(isfinite(e),2) & abs(e(:,1))<tx & abs(e(:,2))<ty;
end
