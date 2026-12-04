module OptimizationProblems

using DataFrames

"""
    @adjust_nvar_warn(problem_name, n_orig, n)

Issue a warning if the number of variables was adjusted, showing both original and adjusted values.
"""
macro adjust_nvar_warn(problem_name, n_orig, n)
  return quote
    local _n_orig = $(esc(n_orig))
    local _n = $(esc(n))
    (_n == _n_orig) || @warn(
      string($(esc(problem_name)), ": number of variables adjusted from ", _n_orig, " to ", _n)
    )
  end
end

include("ADNLPProblems/ADNLPProblems.jl")
include("PureJuMP/PureJuMP.jl")

const default_nvar = ADNLPProblems.default_nvar

export PureJuMP, ADNLPProblems

# The problems of ADNLPProblems and PureJuMP are defined in package extensions.
# Calling a problem before the extension is loaded throws a MethodError, completed by this hint.
# A fallback method is not an option because the extensions would overwrite it.
const problem_extensions = Dict(
  ADNLPProblems => (:OptimizationProblemsADNLPModelsExt, "ADNLPModels"),
  PureJuMP => (:OptimizationProblemsJuMPExt, "JuMP"),
)

function __init__()
  Base.Experimental.register_error_hint(MethodError) do io, exc, argtypes, kwargs
    # With keyword arguments, the function is the second argument of Core.kwcall.
    f = exc.f === Core.kwcall ? exc.args[2] : exc.f
    f isa Function || return
    mod = parentmodule(f)
    haskey(problem_extensions, mod) || return
    ext, pkg = problem_extensions[mod]
    isnothing(Base.get_extension(@__MODULE__, ext)) || return
    print(io, "\nimport $pkg to access problem implementations in $mod")
  end
end

path = dirname(@__FILE__)
files = filter(x -> x[(end - 2):end] == ".jl", readdir(joinpath(path, "Meta")))
for file in files
  include(joinpath(path, "Meta", file))
end
number_of_problems = length(files)

const cols_names = [
  :nvar
  :variable_nvar
  :ncon
  :variable_ncon
  :minimize
  :name
  :has_equalities_only
  :has_inequalities_only
  :has_bounds
  :has_fixed_variables
  :objtype
  :contype
  :best_known_lower_bound
  :best_known_upper_bound
  :is_feasible
  :defined_everywhere
  :origin
  :implementation
  :url
  :notes
  :origin_notes
  :reference
  :lib
  :solution
]

const types = [
  Int
  Bool
  Int
  Bool
  Bool
  String
  Bool
  Bool
  Bool
  Bool
  Symbol
  Symbol
  Real
  Real
  Union{Bool, Missing}
  Union{Bool, Missing}
  Symbol
  Symbol
  String
  String
  String
  String
  String
  Union{Vector{Float64}, Missing}
]

# Columns that a problem's metadata may omit, with the value used when it does
const optional_cols = Dict(:solution => missing)

"""
OptimizationProblems.meta
A composite type that represents the main features of the optimization problem.
    optimize    obj(x)
    subject to  lvar ≤    x    ≤ uvar
                lcon ≤ cons(x) ≤ ucon
---
The following keys are valid:
  - `nvar::Int`: number of variables
  - `variable_nvar::Bool`: true if we can modify the number of variables
  - `ncon::Int`: number of general constraints
  - `variable_ncon::Bool`: true if we can modify the number of constraints
  - `minimize::Bool`: true if optimize == minimize
  - `name::String`: problem name
  - `has_equalities_only::Bool`: true if the problem has constraints, and all are equality constraints (doesn't include bounds)
  - `has_inequalities_only::Bool`: true if the problem has constraints, and all are inequality constraints (doesn't include bounds)
  - `has_bounds::Bool`: true if the problem has bound constraints
  - `has_fixed_variables::Bool`: true if it has fixed variables
  - `objtype::Symbol`: type of objective, in [:none, :constant, :linear, :least_squares, :quadratic, :sum_of_squares, :other]
  - `contype::Symbol`: type of constraint, in [:unconstrained, :linear, :quadratic, :general]
  - `best_known_lower_bound::Real`: lower bound on the global optimal value (default: -Inf for minimization problem, f(x0) for maximization problem if x0 is feasible, -Inf otherwise)
  - `best_known_upper_bound::Real`: upper bound on the global optimal value (default: Inf for maximization problem, f(x0) for minimization problem if x0 is feasible, Inf otherwise)
  - `is_feasible::Union{Bool, Missing}`: true if problem is feasible
  - `defined_everywhere::Union{Bool, Missing}`: true if the objective is define for all values of the variables
  - `origin::Symbol`: origin of the problem, in [:academic, :modelling, :real, :unknown]
  - `implementation::Symbol`: takes the value :jump, :adnlpmodels or :both whether the problem is defined in PureJuMP, ADNLPProblems, or both
  - `url::String`: URL where the problem can be found
  - `notes::String`: any additional notes about the problem
  - `origin_notes::String`: any additional notes about the origin of the problem
  - `reference::String`: reference to the problem in bibtex format
  - `lib::String`: comma-separated list of external test-set memberships in `"Collection:ID"` format (e.g. `"CUTEst:HS1, HS:1"`); empty string if none known
  - `solution::Union{Vector{Float64}, Missing}`: a published feasible point, for the default problem size, at which the objective equals the best known value (`best_known_upper_bound` when minimizing, `best_known_lower_bound` when maximizing); optional, `missing` if omitted
"""
const meta = DataFrame(cols_names .=> [Array{T}(undef, number_of_problems) for T in types])

for name in cols_names, i = 1:number_of_problems
  problem_meta = eval(Meta.parse("$(split(files[i], ".")[1])_meta"))
  meta[!, name][i] =
    haskey(optional_cols, name) ? get(problem_meta, name, optional_cols[name]) : problem_meta[name]
end

include("utils.jl")

export export_bibtex

end # module
