using Distributed

np = max(1, Sys.CPU_THREADS ÷ 2)
addprocs(np - 1)

@everywhere using NLPModels, NLPModelsJuMP, OptimizationProblems, Test

# The names of the problems to test may be passed as arguments, e.g.,
#   Pkg.test("OptimizationProblems", test_args = ["arglina", "hs6"])
# In that case, only the tests of those problems run, together with cheap checks that all
# problems are defined and exported consistently with their Meta files.
# With no arguments, all problems and all global consistency checks are tested.
const test_all = isempty(ARGS)

# The problems of ADNLPProblems are only defined once ADNLPModels is loaded.
test_all && @test all(
  isempty(methods(getfield(ADNLPProblems, name))) for
  name in setdiff(names(ADNLPProblems), [:ADNLPProblems])
)

@everywhere import ADNLPModels

@everywhere function defined_names(mod::Module)
  # Exported only (default) + actually defined. Adjust all=true if you prefer.
  [n for n in names(mod) if isdefined(mod, n)]
end

@everywhere const list_problems =
  setdiff(union(defined_names(ADNLPProblems), defined_names(PureJuMP)), [:PureJuMP, :ADNLPProblems])

@testset "Test that all problems have a meta" begin
  @test sort(list_problems) == sort(Symbol.(OptimizationProblems.meta[!, :name]))
end

selected_problems = let
  if test_all
    list_problems
  else
    unknown = setdiff(Symbol.(ARGS), list_problems)
    isempty(unknown) || @warn "ignoring arguments that are not problems: $(join(unknown, ", "))"
    selected = intersect(list_problems, Symbol.(ARGS))
    # Do not report a successful run if no problem is tested, e.g., because of a typo.
    isempty(selected) && error("none of the arguments is a problem: $(join(ARGS, ", "))")
    selected
  end
end
@info "Testing $(length(selected_problems)) problems"
@everywhere const problems_to_test = $selected_problems

@everywhere const list_problems_not_ADNLPProblems =
  Symbol.(OptimizationProblems.meta[OptimizationProblems.meta.implementation .== :jump, :name])
@everywhere const list_problems_ADNLPProblems =
  setdiff(list_problems, list_problems_not_ADNLPProblems)
@everywhere const list_problems_not_PureJuMP = Symbol.(
  OptimizationProblems.meta[OptimizationProblems.meta.implementation .== :adnlpmodels, :name],
)
@everywhere const list_problems_PureJuMP = setdiff(list_problems, list_problems_not_PureJuMP)

include("test-defined-problems.jl")
include("test-utils.jl")
:hs87 in problems_to_test && include("test-hs87.jl")

@everywhere function make_nlp(prob::Symbol; kwargs...)
  if isdefined(ADNLPProblems, prob)
    return make_ad_nlp(prob; kwargs...)
  elseif isdefined(PureJuMP, prob)
    return make_jump_nlp(prob; kwargs...)
  else
    error("Problem $(prob) is not defined in ADNLPProblems or PureJuMP on pid $(myid()).")
  end
end

@everywhere function make_jump_nlp(prob::Symbol; kwargs...)
  mod = PureJuMP
  if !isdefined(mod, prob)
    error("Problem $(prob) is not defined in $mod on pid $(myid()).")
  end
  ctor = getfield(mod, prob)
  return MathOptNLPModel(ctor(; kwargs...); name = "$prob")
end

@everywhere function make_ad_nlp(prob::Symbol; kwargs...)
  mod = ADNLPProblems
  if !isdefined(mod, prob)
    error("Problem $(prob) is not defined in $mod on pid $(myid()).")
  end
  ctor = getfield(mod, prob)
  return ctor(matrix_free = true; kwargs...)
end

include("test-in-place-residual.jl")

@everywhere function test_one_problem(prob::Symbol)
  pb = string(prob)

  function timed_info(label, f, args...; kwargs...)
    stats = @timed f(args...; kwargs...)
    msg =
      "$(label) took $(round(stats.time, digits=2)) s " *
      "($(Base.format_bytes(stats.bytes)) allocated, " *
      "GC $(round(100*stats.gctime/stats.time, digits=1)) %)"
    @info msg
    return stats.value
  end

  nlp_ad = timed_info("Instantiating $(pb)", make_nlp, prob)

  @testset "$pb" begin
    @test nlp_ad.meta.name == pb
    @test !isnothing(obj(nlp_ad, nlp_ad.meta.x0))

    if (typeof(nlp_ad) <: ADNLPModels.AbstractADNLPModel) &&
       (pb in meta[(meta.contype .== :quadratic) .| (meta.contype .== :general), :name])
      test_in_place_constraints(prob, nlp_ad)
    end

    if typeof(nlp_ad) <: ADNLPModels.AbstractADNLPModel
      test_multi_precision(prob, nlp_ad)
    end

    if prob in intersect(list_problems_PureJuMP, list_problems_ADNLPProblems)
      nlp_jump = make_jump_nlp(prob; n = ndef)
      test_compatibility(prob, nlp_jump, nlp_ad, ndef)
    end

    if prob in nls_name_list
      nls_model = make_ad_nlp(prob; use_nls = true)
      test_in_place_residual(prob, nlp_ad, nls_model)
    end
  end
end

pmap(test_one_problem, problems_to_test)

include("test-scalable.jl")
include("test-meta-fields.jl")
test_all && include("test-export-bibtex.jl")

rmprocs()
