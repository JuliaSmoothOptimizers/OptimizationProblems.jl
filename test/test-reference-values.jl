# Values that a problem must reproduce, taken from the problem's published source. They check
# the formulation itself, where the other tests check that this package's implementations of a
# problem agree with each other.
#
# A published solution is recorded in the problem's metadata as `:solution`, a point at which
# the objective equals the best known bound; "Published solutions" below checks it.
#
# Other values go in a file `reference-values/<problem>.jl`, which cites its source and
# evaluates to a vector of named tuples, one per point, with the fields
#
#   - `kwargs`: keyword arguments passed to the problem constructor (default: none)
#   - `x0`: expected starting point
#   - `x`: point at which the following are evaluated (default: the problem's `:solution`;
#     required with `kwargs`)
#   - `obj`: expected objective value at `x`
#   - `cons`: expected constraint values at `x`
#   - `residual_sum_of_squares`: expected sum of squared residuals at `x`, computed from the
#     model returned with `use_nls = true`
#   - `max_violation`: upper bound on the violation of the constraints and the variable bounds
#     at `x`
#   - `atol`, `rtol`: tolerances for `x0`, `obj`, `cons` and `residual_sum_of_squares`; at least
#     one is required
#
# All fields except the tolerances are optional. Every implementation of the problem is checked.
# Only the problems in `problems_to_test` are checked, but every file must name a problem.

const reference_values_dir = joinpath(@__DIR__, "reference-values")

const reference_value_fields =
  (:kwargs, :x0, :x, :obj, :cons, :residual_sum_of_squares, :max_violation, :atol, :rtol)

# Relative tolerance for published solutions. Solutions are often published to about 8
# significant digits; an error in the formulation gives a much larger discrepancy.
const solution_rtol = 1e-6

function violation(nlp::AbstractNLPModel, x)
  c = cons(nlp, x)
  vcon = maximum(max.(get_lcon(nlp) .- c, c .- get_ucon(nlp), 0); init = zero(eltype(c)))
  vvar = maximum(max.(get_lvar(nlp) .- x, x .- get_uvar(nlp), 0); init = zero(eltype(x)))
  return max(vcon, vvar)
end

function implementations(prob::Symbol; kwargs...)
  models = AbstractNLPModel[]
  isdefined(ADNLPProblems, prob) && push!(models, make_ad_nlp(prob; kwargs...))
  isdefined(PureJuMP, prob) && push!(models, make_jump_nlp(prob; kwargs...))
  return models
end

function published_solution(prob::Symbol)
  row = only(eachrow(OptimizationProblems.meta[OptimizationProblems.meta.name .== string(prob), :]))
  return row.solution
end

function test_reference_values(prob::Symbol, ref::NamedTuple)
  unknown = setdiff(keys(ref), reference_value_fields)
  isempty(unknown) || error("reference values for $prob: unknown fields $unknown")
  haskey(ref, :atol) ||
    haskey(ref, :rtol) ||
    error("reference values for $prob: give `atol` or `rtol`")
  tol = (atol = get(ref, :atol, 0), rtol = get(ref, :rtol, 0))
  kwargs = get(ref, :kwargs, NamedTuple())
  needs_x = any(in(keys(ref)), (:obj, :cons, :residual_sum_of_squares, :max_violation))
  x = if haskey(ref, :x)
    float.(ref.x)
  elseif needs_x
    isempty(kwargs) || error("reference values for $prob: give `x` with `kwargs`")
    x = published_solution(prob)
    ismissing(x) && error("reference values for $prob: give `x`, or `:solution` in the metadata")
    x
  end

  for nlp in implementations(prob; kwargs...)
    haskey(ref, :x0) && @test isapprox(get_x0(nlp), ref.x0; tol...)
    haskey(ref, :obj) && @test isapprox(obj(nlp, x), ref.obj; tol...)
    haskey(ref, :cons) && @test isapprox(cons(nlp, x), ref.cons; tol...)
    haskey(ref, :max_violation) && @test violation(nlp, x) <= ref.max_violation
  end
  if haskey(ref, :residual_sum_of_squares)
    nls = make_ad_nlp(prob; use_nls = true, kwargs...)
    @test isapprox(sum(abs2, residual(nls, x)), ref.residual_sum_of_squares; tol...)
  end
end

function test_published_solution(row)
  prob = Symbol(row.name)
  x = row.solution
  @test length(x) == row.nvar
  @test row.is_feasible === true
  best = row.minimize ? row.best_known_upper_bound : row.best_known_lower_bound
  @test isfinite(best)
  for nlp in implementations(prob)
    scale = max(1, maximum(abs, x), maximum(abs, cons(nlp, x); init = 0))
    @test violation(nlp, x) <= solution_rtol * scale
    @test isapprox(obj(nlp, x), best; rtol = solution_rtol, atol = solution_rtol)
  end
end

@testset "Published solutions" begin
  for row in eachrow(OptimizationProblems.meta)
    (ismissing(row.solution) || Symbol(row.name) ∉ problems_to_test) && continue
    @testset "$(row.name)" begin
      test_published_solution(row)
    end
  end
end

@testset "Reference values" begin
  for file in readdir(reference_values_dir)
    name, ext = splitext(file)
    ext == ".jl" || error("$(joinpath(reference_values_dir, file)) is not a Julia file")
    prob = Symbol(name)
    prob in list_problems || error("$file does not name a problem")
    prob in problems_to_test || continue
    @testset "$prob" begin
      for ref in include(joinpath(reference_values_dir, file))
        test_reference_values(prob, ref)
      end
    end
  end
end
