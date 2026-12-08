function [Y, W] = picardoProgress(X, m, maxiter, tol, lambda_min, ls_tries, iterFcn)
%picardoProgress  Picard-O (Picard's picardo.m) with a call at every iteration.
%   [Y, W] = picardoProgress(X, M, MAXITER, TOL, LAMBDA_MIN, LS_TRIES, ITERFCN)
%   is Picard's picardo(X, M, MAXITER, TOL, LAMBDA_MIN, LS_TRIES, false),
%   the same computation step for step, so the same Y and W, with
%   ITERFCN(N, GRADIENTNORM) called at each iteration N once its stopping
%   criterion (GRADIENTNORM, the largest |projected relative gradient|) is
%   known, before the test against TOL. ITERFCN may throw to stop the fit
%   (a canceled progress dialog); [] calls nothing. It replaces picardo's
%   VERBOSE printing.
%
%   X [N x T] must be centered and white; Y = W * X. icaFit calls it as
%   picard(X, 'mode', 'ortho', 'whiten', false, 'w_init', eye(N)) did:
%   with Picard's defaults M 7, LAMBDA_MIN 0.01, LS_TRIES 10.
%
%   X may be a gpuArray (icaFit's Device "gpu"): the work over the samples
%   (the score, its derivative, the gradient, the rotations of Y and the
%   loss) then runs on the GPU, and Y is a gpuArray. The small results (the
%   [N x N] gradient, the [N x 1] score derivative, the loss) are brought
%   back to the host as they are made (gather), so the rest of the
%   iteration (the signs, the L-BFGS memory, the line search's tests, expm,
%   W) is the CPU's, as it is for an X on the host.
%
%   Copied from picardo.m of Picard's MATLAB code
%   (https://github.com/pierreablin/picard, matlab_octave; the copy in
%   toolboxes/picard_matlab), which has no hook for progress. Changed: the
%   VERBOSE argument is ITERFCN, called where picardo printed, and earlier
%   in the iteration; the small results are brought to the host (above);
%   and the loss is summed over the whole of Y at once, in one working
%   array, instead of a row at a time: a row of Y is strided in memory, so
%   this is about 1.7 times faster on the CPU (the loss is most of an
%   iteration's time there: the line search evaluates it at every try). It
%   is the same loss up to rounding, and the loss only decides whether the
%   line search takes a step, so the result is picardo's; a step taken or
%   not on a difference at rounding level can make it differ in the last
%   digits. Nothing else.
%
%   Picard-O: Pierre Ablin, Jean-Francois Cardoso, Alexandre Gramfort,
%   "Faster ICA under orthogonal constraint", ICASSP 2018,
%   https://arxiv.org/abs/1711.10873.
%   Authors: Pierre Ablin <pierre.ablin@inria.fr>
%            Alexandre Gramfort <alexandre.gramfort@inria.fr>
%            Jean-Francois Cardoso <cardoso@iap.fr>
%
%   Copyright (c) 2016, Picard
%   All rights reserved.
%
%   Redistribution and use in source and binary forms, with or without
%   modification, are permitted provided that the following conditions are met:
%
%   * Redistributions of source code must retain the above copyright notice, this
%     list of conditions and the following disclaimer.
%
%   * Redistributions in binary form must reproduce the above copyright notice,
%     this list of conditions and the following disclaimer in the documentation
%     and/or other materials provided with the distribution.
%
%   * Neither the name of Picard nor the names of its
%     contributors may be used to endorse or promote products derived from
%     this software without specific prior written permission.
%
%   THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
%   AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
%   IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
%   DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
%   FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
%   DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
%   SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
%   CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
%   OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
%   OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
%
%   See also icaFit, picard.

% Init
[N, T] = size(X); %#ok<ASGLU> as in picardo

W = eye(N);
Y = X;

s_list = {};
y_list = {};
r_list = {};
current_loss = Inf;
sign_change = false;

for n=1:maxiter
    % Compute the score function
    psiY = score(Y);
    psidY_mean = score_der(psiY);
    % Compute the relative gradient
    g = gradient(Y, psiY);
    % Compute the signs of the kurtosis
    K = psidY_mean - diag(g);
    signs = sign(K);
    if n > 1
        sign_change = any(signs ~= old_signs);
    end
    old_signs = signs;
    % Update the gradient
    g = diag(signs) * g;
    psidY_mean = psidY_mean .* signs;
    % Project
    G = (g - g') / 2.;
    % Stopping criterion
    gradient_norm = max(max(abs(G)));
    if ~isempty(iterFcn)
        iterFcn(n, gradient_norm);
    end
    if gradient_norm < tol
        break
    end
    % Update the memory
    if n > 1
        s_list{end + 1} = direction; %#ok<AGROW>
        y = G - G_old;
        y_list{end + 1} = y; %#ok<AGROW>
        r_list{end + 1} = 1. / sum(sum(direction .* y)); %#ok<AGROW>
        if length(s_list) > m
            s_list = s_list(2:end);
            y_list = y_list(2:end);
            r_list = r_list(2:end);
        end
    end
    G_old = G;
    % Flush the memory if there is a sign change.
    if sign_change
        current_loss = Inf;
        s_list = {};
        y_list = {};
        r_list = {};
    end
    % Compute the Hessian approximation and regularize
    h = proj_hessian_approx(Y, psidY_mean, g);
    h = regularize_hessian(h, lambda_min);
    % Find the L-BFGS direction
    direction = l_bfgs_direction(G, h, s_list, y_list, r_list);
    % Do a line_search in that direction :
    [converged, new_Y, new_loss, alpha] = line_search(Y, signs, direction, current_loss, ls_tries);
    % If the line search fails, restart in the gradient direction
    if ~converged
        direction = -G;
        s_list = {};
        y_list = {};
        r_list = {};
        [~, new_Y, new_loss, alpha] = line_search(Y, signs, direction, current_loss, ls_tries);
    end
    direction = alpha * direction;
    Y = new_Y;
    W = expm(direction) * W;
    current_loss = new_loss;
end
end


function [score] = score(Y)
    score = tanh(Y);
end

function [dscore] = score_der(psiY)
    dscore = host(-mean(psiY.^2, 2) + 1.);
end

function [grad] = gradient(Y, psiY)
    % Compute the gradient for the current signals
    T = size(Y, 2);
    grad = host((psiY * Y') / T);
end

function x = host(x)
    % The array on the host: a gpuArray gathered, anything else as it is.
    if isa(x, 'gpuArray')
        x = gather(x);
    end
end

function [hess] = proj_hessian_approx(Y, psidY_mean, G)
    % Computes the projected Hessian approximation.
    N = size(Y, 1);
    diagonal = psidY_mean * ones(1, N);
    off_diag = diag(G);
    off_diag = repmat(off_diag, 1, N);
    hess = 0.5 * (diagonal + diagonal' - off_diag - off_diag');
end

function [h] = regularize_hessian(h, l)
    % Clips the eigenvalues of h to l
    h(h < l) = l;
end

function [direction] = solve_hessian(G, h)
    % Returns the inverse Hessian times G
    direction = G ./ h;
end

function [output] = loss(Y, signs)
    % Returns the loss function, evaluated for the current signals:
    % sum over the rows i of signs(i) * mean(abs(y) + log1p(exp(-2 * abs(y))))
    % (log cosh(y) + log 2, without overflow), as picardo.m's loop over the
    % rows, but over the whole of Y at once (its rows are strided in
    % memory). One working array, A, each step in place: it costs one copy
    % of Y, not one per operation.
    T = size(Y, 2);
    A = abs(Y);
    s = sum(A, 2);
    A = A .* -2.;
    A = exp(A);
    A = log1p(A);
    s = s + sum(A, 2);
    output = host(signs.' * s) / T;
end

function [direction] = l_bfgs_direction(G, h, s_list, y_list, r_list)
    q = G;
    a_list = {};
    for ii=1:length(s_list)
        s = s_list{end - ii + 1};
        y = y_list{end - ii + 1};
        r = r_list{end - ii + 1};
        alpha = r * sum(sum(s .* q));
        a_list{end + 1} = alpha; %#ok<AGROW>
        q = q - alpha * y;
    end
    z = solve_hessian(q, h);
    for ii=1:length(s_list)
        s = s_list{ii};
        y = y_list{ii};
        r = r_list{ii};
        alpha = a_list{end - ii + 1};
        beta = r * sum(sum(y .* z));
        z = z + (alpha - beta) * s;
    end
    direction = -z;
end

function [converged, Y_new, new_loss, alpha] = line_search(Y, signs, direction, current_loss, ls_tries)
    % Performs a backtracking line search, starting from Y and W, in the
    % direction direction.
    alpha = 1.;
    if current_loss == Inf
        current_loss = loss(Y, signs);
    end
    for ii=1:ls_tries
        Y_new = expm(alpha * direction) * Y;
        new_loss = loss(Y_new, signs);
        if new_loss < current_loss
            converged = true;
            return
        end
        alpha = alpha / 2.;
    end
    converged = false;
end
